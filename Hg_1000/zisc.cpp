#include <algorithm>
#include <cstdint>
#include <fstream>
#include <iomanip>
#include <iostream>
#include <limits>
#include <map>
#include <sstream>
#include <stdexcept>
#include <string>
#include <utility>
#include <vector>

namespace {
constexpr int kProgramStart = 0x0400;
constexpr int kDataStart = 0x5000;
constexpr int kDataEnd = 0x5FFF;
constexpr int kOutputAddress = 0x5FFF;
constexpr int kAluAddA = 0x6000;
constexpr int kAluAddB = 0x6001;
constexpr int kAluAddOut = 0x6002;
constexpr int kAluSubA = 0x6003;
constexpr int kAluSubB = 0x6004;
constexpr int kAluSubOut = 0x6005;
constexpr int kCmpA = 0x6020;
constexpr int kCmpB = 0x6021;
constexpr int kCmpOut = 0x6022;
constexpr int kSysZero = 0x610D;
constexpr int kMaxProgramAddress = 0x4FFF;

struct Edge {
    int from;
    int to;
    uint32_t weight;
    int weightAddress;
};

struct Sample {
    int vertices = 0;
    int mishaps = 0;
    std::vector<Edge> edges;
    uint32_t expected = 0;
};

class Emitter {
public:
    void mov(int source, int destination) {
        checkAddress(source);
        checkAddress(destination);
        code_.push_back((static_cast<uint32_t>(source) << 15) |
                        static_cast<uint32_t>(destination));
    }

    void jump(int condition, const std::string& label) {
        checkAddress(condition);
        fixups_.push_back({code_.size(), label});
        code_.push_back((1u << 30) | (static_cast<uint32_t>(condition) << 15));
    }

    void label(const std::string& name) {
        if (!labels_.emplace(name, kProgramStart + static_cast<int>(code_.size())).second) {
            throw std::runtime_error("duplicate label: " + name);
        }
    }

    std::vector<uint32_t> finish() {
        for (const auto& fixup : fixups_) {
            const auto target = labels_.find(fixup.second);
            if (target == labels_.end()) {
                throw std::runtime_error("undefined label: " + fixup.second);
            }
            code_[fixup.first] |= static_cast<uint32_t>(target->second);
        }
        if (kProgramStart + static_cast<int>(code_.size()) - 1 > kMaxProgramAddress) {
            throw std::runtime_error("generated program exceeds the program RAM region");
        }
        return code_;
    }

    int nextAddress() const {
        return kProgramStart + static_cast<int>(code_.size());
    }

private:
    static void checkAddress(int address) {
        if (address < 0 || address > 0x7FFF) {
            throw std::runtime_error("address is outside the 15-bit ZIS address space");
        }
    }

    std::vector<uint32_t> code_;
    std::map<std::string, int> labels_;
    std::vector<std::pair<size_t, std::string>> fixups_;
};

std::string readFile(const std::string& filename) {
    std::ifstream input(filename);
    if (!input) {
        throw std::runtime_error("cannot open input file: " + filename);
    }
    std::ostringstream contents;
    contents << input.rdbuf();
    return contents.str();
}

Sample parseSample(const std::string& markdown) {
    std::vector<std::string> blocks;
    size_t position = 0;
    while ((position = markdown.find("```", position)) != std::string::npos) {
        const size_t contentStart = markdown.find('\n', position + 3);
        if (contentStart == std::string::npos) {
            throw std::runtime_error("unterminated Markdown code fence");
        }
        const size_t contentEnd = markdown.find("```", contentStart + 1);
        if (contentEnd == std::string::npos) {
            throw std::runtime_error("unterminated Markdown code fence");
        }
        blocks.push_back(markdown.substr(contentStart + 1, contentEnd - contentStart - 1));
        position = contentEnd + 3;
    }
    if (blocks.size() < 2) {
        throw std::runtime_error("problem file must contain fenced sample input and output blocks");
    }

    Sample sample;
    std::istringstream input(blocks[0]);
    int edgeCount = 0;
    if (!(input >> sample.vertices >> edgeCount >> sample.mishaps)) {
        throw std::runtime_error("cannot parse sample header (V E K)");
    }
    if (sample.vertices < 2 || sample.vertices > 200 || edgeCount < 1 || edgeCount > 200 ||
        sample.mishaps < 0 || sample.mishaps > 10) {
        throw std::runtime_error("sample exceeds the compressed test limits (V,E <= 200; K <= 10)");
    }

    for (int i = 0; i < edgeCount; ++i) {
        int from = 0;
        int to = 0;
        long long weight = 0;
        if (!(input >> from >> to >> weight)) {
            throw std::runtime_error("sample input ended before all edges were read");
        }
        if (from < 1 || from > sample.vertices || to < 1 || to > sample.vertices ||
            from == to || weight < 0 || weight > 2000000000LL) {
            throw std::runtime_error("sample contains an invalid edge");
        }
        sample.edges.push_back({from, to, static_cast<uint32_t>(weight), 0});
    }

    std::istringstream output(blocks[1]);
    unsigned long long expected = 0;
    if (!(output >> expected) || expected > std::numeric_limits<uint32_t>::max()) {
        throw std::runtime_error("cannot parse sample expected output");
    }
    sample.expected = static_cast<uint32_t>(expected);
    return sample;
}

std::vector<int> topologicalOrder(const Sample& sample) {
    std::vector<std::vector<int>> outgoing(sample.vertices + 1);
    std::vector<int> indegree(sample.vertices + 1, 0);
    std::vector<bool> reachesFinish(sample.vertices + 1, false);
    for (size_t i = 0; i < sample.edges.size(); ++i) {
        const Edge& edge = sample.edges[i];
        outgoing[edge.from].push_back(static_cast<int>(i));
        ++indegree[edge.to];
    }

    std::vector<int> order;
    for (int vertex = 1; vertex <= sample.vertices; ++vertex) {
        if (indegree[vertex] == 0) {
            order.push_back(vertex);
        }
    }
    for (size_t i = 0; i < order.size(); ++i) {
        for (int edgeIndex : outgoing[order[i]]) {
            if (--indegree[sample.edges[edgeIndex].to] == 0) {
                order.push_back(sample.edges[edgeIndex].to);
            }
        }
    }
    if (order.size() != static_cast<size_t>(sample.vertices)) {
        throw std::runtime_error("sample graph is not a DAG");
    }

    for (int vertex : order) {
        if (outgoing[vertex].empty() && vertex != sample.vertices) {
            throw std::runtime_error("a non-finish vertex has no outgoing slide");
        }
    }
    reachesFinish[sample.vertices] = true;
    for (auto it = order.rbegin(); it != order.rend(); ++it) {
        for (int edgeIndex : outgoing[*it]) {
            if (reachesFinish[sample.edges[edgeIndex].to]) {
                reachesFinish[*it] = true;
            }
        }
    }
    if (!reachesFinish[1]) {
        throw std::runtime_error("finish vertex is unreachable from vertex 1");
    }
    return order;
}

class WaterSlidesCompiler {
public:
    explicit WaterSlidesCompiler(Sample sample) : sample_(std::move(sample)) {}

    void compile() {
        const std::vector<int> order = topologicalOrder(sample_);
        int nextDataAddress = kDataStart + 3 + 3 * static_cast<int>(sample_.edges.size());
        const int oneAddress = allocateData(nextDataAddress);
        const int twoAddress = allocateData(nextDataAddress);
        image_[oneAddress - kProgramStart] = 1;
        image_[twoAddress - kProgramStart] = 2;

        for (size_t i = 0; i < sample_.edges.size(); ++i) {
            sample_.edges[i].weightAddress = kDataStart + 3 + 3 * static_cast<int>(i) + 2;
        }

        std::vector<std::vector<int>> dp(sample_.mishaps + 1,
                                         std::vector<int>(sample_.vertices + 1, kSysZero));
        for (int k = 0; k <= sample_.mishaps; ++k) {
            for (int vertex = 1; vertex < sample_.vertices; ++vertex) {
                dp[k][vertex] = allocateData(nextDataAddress);
            }
        }

        const int candidate = allocateData(nextDataAddress);
        const int best = allocateData(nextDataAddress);
        const int adverse = allocateData(nextDataAddress);
        const int comparison = allocateData(nextDataAddress);
        const int difference = allocateData(nextDataAddress);
        int labelId = 0;

        for (auto it = order.rbegin(); it != order.rend(); ++it) {
            const int vertex = *it;
            if (vertex == sample_.vertices) {
                continue;
            }
            std::vector<const Edge*> outgoing;
            for (const Edge& edge : sample_.edges) {
                if (edge.from == vertex) {
                    outgoing.push_back(&edge);
                }
            }

            for (int k = 0; k <= sample_.mishaps; ++k) {
                emitBestOfEdges(outgoing, dp[k], candidate, best, comparison, difference,
                                oneAddress, twoAddress, true, labelId);
                if (k == 0) {
                    emitter_.mov(best, dp[k][vertex]);
                } else {
                    emitBestOfEdges(outgoing, dp[k - 1], candidate, adverse, comparison,
                                    difference, oneAddress, twoAddress, false, labelId);
                    emitSelect(best, adverse, dp[k][vertex], comparison, difference,
                               oneAddress, twoAddress, false, labelId);
                }
            }
        }

        emitter_.mov(dp[sample_.mishaps][1], kOutputAddress);
        const std::string halt = "halt";
        emitter_.label(halt);
        emitter_.jump(kSysZero, halt);
        code_ = emitter_.finish();

        if (nextDataAddress > kOutputAddress) {
            throw std::runtime_error("input and scratch data exceed the available RAM region");
        }
        validateScoreRange(order);
        addInputsToImage();
    }

    void writeImage(const std::string& filename) const {
        std::ofstream output(filename);
        if (!output) {
            throw std::runtime_error("cannot create output image: " + filename);
        }
        std::map<uint32_t, uint32_t> image = image_;
        for (size_t i = 0; i < code_.size(); ++i) {
            image[static_cast<uint32_t>(i)] = code_[i];
        }

        bool first = true;
        uint32_t previous = 0;
        for (const auto& word : image) {
            if (first || word.first != previous + 1) {
                output << '@' << std::hex << std::uppercase << word.first << '\n';
            }
            output << std::hex << std::uppercase << std::setfill('0') << std::setw(8)
                   << word.second << '\n';
            previous = word.first;
            first = false;
        }
    }

    void writeExpected(const std::string& filename) const {
        std::ofstream output(filename);
        if (!output) {
            throw std::runtime_error("cannot create expected-output file: " + filename);
        }
        output << std::hex << std::uppercase << std::setfill('0') << std::setw(8)
               << sample_.expected << '\n';
    }

    size_t instructionCount() const { return code_.size(); }

    void printCodePreview(size_t limit = 8) const {
        const size_t previewCount = std::min(limit, code_.size());
        std::ostringstream preview;
        preview << "\n生成机器码预览（前 " << previewCount << " 条）：\n";
        for (size_t i = 0; i < previewCount; ++i) {
            preview << "  0x" << std::hex << std::uppercase << std::setfill('0')
                      << std::setw(4) << kProgramStart + i << " : 0x"
                      << std::setw(8) << code_[i] << std::dec << '\n';
        }
        if (previewCount < code_.size()) {
            preview << "  ... 其余 " << code_.size() - previewCount << " 条指令已写入映像\n";
        }
        std::cout << preview.str() << std::flush;
    }

private:
    static int allocateData(int& nextAddress) {
        if (nextAddress >= kOutputAddress) {
            throw std::runtime_error("sample and scratch data exceed available RAM");
        }
        return nextAddress++;
    }

    void emitAdd(int left, int right, int destination) {
        emitter_.mov(left, kAluAddA);
        emitter_.mov(right, kAluAddB);
        emitter_.mov(kAluAddOut, destination);
    }

    void emitSubtract(int left, int right, int destination) {
        emitter_.mov(left, kAluSubA);
        emitter_.mov(right, kAluSubB);
        emitter_.mov(kAluSubOut, destination);
    }

    void emitCompare(int left, int right, int destination) {
        emitter_.mov(left, kCmpA);
        emitter_.mov(right, kCmpB);
        emitter_.mov(kCmpOut, destination);
    }

    void emitSelect(int left, int right, int destination, int comparison, int difference,
                    int oneAddress, int twoAddress, bool chooseMaximum, int& labelId) {
        emitCompare(left, right, comparison);
        emitSubtract(chooseMaximum ? twoAddress : oneAddress, comparison, difference);

        const std::string chooseRight = "choose_right_" + std::to_string(labelId);
        const std::string done = "select_done_" + std::to_string(labelId++);
        emitter_.jump(difference, chooseRight);
        emitter_.mov(left, destination);
        emitter_.jump(kSysZero, done);
        emitter_.label(chooseRight);
        emitter_.mov(right, destination);
        emitter_.label(done);
    }

    void emitBestOfEdges(const std::vector<const Edge*>& edges,
                         const std::vector<int>& downstream, int candidate, int best,
                         int comparison, int difference, int oneAddress, int twoAddress,
                         bool chooseMaximum, int& labelId) {
        bool first = true;
        for (const Edge* edge : edges) {
            emitAdd(edge->weightAddress, downstream[edge->to], candidate);
            if (first) {
                emitter_.mov(candidate, best);
                first = false;
            } else {
                emitSelect(best, candidate, best, comparison, difference, oneAddress,
                           twoAddress, chooseMaximum, labelId);
            }
        }
    }

    void validateScoreRange(const std::vector<int>& order) const {
        std::vector<int64_t> maximumPath(sample_.vertices + 1, 0);
        for (auto it = order.rbegin(); it != order.rend(); ++it) {
            for (const Edge& edge : sample_.edges) {
                if (edge.from == *it) {
                    maximumPath[*it] = std::max(maximumPath[*it],
                        static_cast<int64_t>(edge.weight) + maximumPath[edge.to]);
                }
            }
        }
        for (int64_t score : maximumPath) {
            if (score > std::numeric_limits<int32_t>::max()) {
                throw std::runtime_error("score exceeds the signed 32-bit range supported by the ALU comparator");
            }
        }
    }

    void addInputsToImage() {
        std::vector<uint32_t> inputWords = {
            static_cast<uint32_t>(sample_.vertices),
            static_cast<uint32_t>(sample_.edges.size()),
            static_cast<uint32_t>(sample_.mishaps)
        };
        for (const Edge& edge : sample_.edges) {
            inputWords.push_back(static_cast<uint32_t>(edge.from));
            inputWords.push_back(static_cast<uint32_t>(edge.to));
            inputWords.push_back(edge.weight);
        }
        for (size_t i = 0; i < inputWords.size(); ++i) {
            const int address = kDataStart + static_cast<int>(i);
            image_[address - kProgramStart] = inputWords[i];
        }
    }

    Sample sample_;
    Emitter emitter_;
    std::map<uint32_t, uint32_t> image_;
    std::vector<uint32_t> code_;
};
}

int main(int argc, char** argv) {
    try {
        if (argc < 2 || argc > 4) {
            std::cerr << "usage: zisc <problem.md> [program.hex] [expected.hex]\n";
            return 2;
        }
        const std::string imagePath = argc >= 3 ? argv[2] : "program.hex";
        const std::string expectedPath = argc >= 4 ? argv[3] : "expected.hex";
        std::cout << "\n========== ZIS 编译过程 ==========\n"
              << "[1/3] 读取题面样例: " << argv[1] << '\n';
        Sample sample = parseSample(readFile(argv[1]));
        std::cout << "[2/3] 解析成功: V=" << sample.vertices
              << ", E=" << sample.edges.size() << ", K=" << sample.mishaps
              << ", 样例期望输出=" << sample.expected << '\n'
              << "[3/3] 校验 DAG 并生成 ZIS 指令...\n";
        WaterSlidesCompiler compiler(std::move(sample));
        compiler.compile();
        compiler.printCodePreview();
        compiler.writeImage(imagePath);
        compiler.writeExpected(expectedPath);
        std::cout << "编译完成: " << compiler.instructionCount() << " 条指令\n"
              << "机器码映像: " << imagePath << '\n'
              << "期望值文件: " << expectedPath << '\n' << std::flush;
        return 0;
    } catch (const std::exception& error) {
        std::cerr << "zisc: " << error.what() << '\n';
        return 1;
    }
}