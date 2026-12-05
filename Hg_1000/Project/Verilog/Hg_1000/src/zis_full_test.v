`timescale 1ns / 1ps
`include "zis_defines.v"

`define RED     "\033[1;31m"
`define GREEN   "\033[1;32m"
`define YELLOW  "\033[1;33m"
`define BLUE    "\033[1;34m"
`define MAGENTA "\033[1;35m"
`define CYAN    "\033[1;36m"
`define RESET   "\033[0m"
`define BOLD    "\033[1m"

// ⚠️ 模块名必须叫 zis_full_test
module zis_full_test;

    reg clk;
    reg rst_n;

    wire [15:0] GPIO;
    wire [15:0] GPIO_DIR;
    assign GPIO = 16'bz; 

    wire [31:0] HD_DATA;
    wire [31:0] HD_ADDR;
    wire        HD_RD;
    wire        HD_WR;
    wire        HD_READY;
    wire        HD_CS;

    reg         bios_we   = 1'b0;
    reg  [14:0] bios_addr = 15'd0;
    reg  [31:0] bios_data = 32'd0;

    wire [31:0] pc_debug;
    wire [31:0] ir_debug;
    wire [2:0]  state_debug;
    integer test_failures = 0;

    zis_top dut (
        .clk(clk), .rst_n(rst_n),
        .GPIO(GPIO), .GPIO_DIR(GPIO_DIR),
        .HD_DATA(HD_DATA), .HD_ADDR(HD_ADDR), .HD_RD(HD_RD), .HD_WR(HD_WR), .HD_READY(HD_READY), .HD_CS(HD_CS),
        .bios_we(bios_we), .bios_addr(bios_addr), .bios_data(bios_data),
        .pc_debug(pc_debug), .ir_debug(ir_debug), .state_debug(state_debug)
    );

    zis_hard_disk_model u_hd_model (
        .clk(clk), .rst_n(rst_n),
        .hd_data(HD_DATA), .hd_addr(HD_ADDR), .hd_rd(HD_RD), .hd_wr(HD_WR), .hd_ready(HD_READY), .hd_cs(HD_CS)
    );

    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    // 自动验证辅助任务
    task check_result;
        input [255:0] test_name;
        input [31:0] actual;
        input [31:0] expected;
        begin
            if (actual === expected) begin
                $display("    %s[✅ 通过]%s %-25s | 实际值: %s%3d%s | 期望值: %3d", 
                         `GREEN, `RESET, test_name, `BOLD, actual, `RESET, expected);
            end else begin
                test_failures = test_failures + 1;
                $display("    %s[❌ 失败]%s %-25s | 实际值: %s%3d%s | 期望值: %3d", 
                         `RED, `RESET, test_name, `BOLD, actual, `RESET, expected);
            end
        end
    endtask

    initial begin
        $display("\n%s======================================================================%s", `CYAN, `RESET);
        $display("%s%s             ZIS 极简指令集 CPU 终极融合测试 v2.0             %s", `BOLD, `BLUE, `RESET);
        $display("%s%s          仅用 MOV + JMP，验证从基础搬运到复杂循环的完整能力          %s", `BOLD, `BLUE, `RESET);
        $display("%s======================================================================%s\n", `CYAN, `RESET);

        // ========================================================
        // 先复位并等待 RAM 清零完成，再装载测试数据和程序。
        // ========================================================
        rst_n = 0;
        repeat(5) @(posedge clk);
        @(negedge clk);

        // ========================================================
        // 阶段一：加载所有测试程序与数据
        // ========================================================
        $display("%s[阶段 1] 正在加载测试程序与初始化数据到 RAM...%s", `YELLOW, `RESET);
        
        // --- 数据段准备 ---
        dut.memory.ram[15'h5000 - `ADDR_PROG_START] = 32'd100; // 100
        dut.memory.ram[15'h5001 - `ADDR_PROG_START] = 32'd20;  // 20
        dut.memory.ram[15'h5002 - `ADDR_PROG_START] = 32'd1;   // 1
        dut.memory.ram[15'h5003 - `ADDR_PROG_START] = 32'd0;   // 0 (触发JMP)
        dut.memory.ram[15'h5004 - `ADDR_PROG_START] = 32'd0;   // sum = 0
        dut.memory.ram[15'h5005 - `ADDR_PROG_START] = 32'd1;   // i = 1
        dut.memory.ram[15'h5006 - `ADDR_PROG_START] = 32'd11;  // stop after summing 1 through 10

        // --- 程序段准备 ---
        // 1. 基础搬运测试: 0x5000 -> 0x5010
        dut.memory.ram[15'h0400 - `ADDR_PROG_START] = {`OPCODE_MOV, 15'h5000, 15'h5010};
        
        // 2. ALU 加法测试: 100 + 20 -> 0x5011
        dut.memory.ram[15'h0401 - `ADDR_PROG_START] = {`OPCODE_MOV, 15'h5000, 15'h6000};
        dut.memory.ram[15'h0402 - `ADDR_PROG_START] = {`OPCODE_MOV, 15'h5001, 15'h6001};
        dut.memory.ram[15'h0403 - `ADDR_PROG_START] = {`OPCODE_MOV, 15'h6002, 15'h5011};

        // 3. ALU 减法测试: 100 - 20 -> 0x5012
        dut.memory.ram[15'h0404 - `ADDR_PROG_START] = {`OPCODE_MOV, 15'h5000, 15'h6003};
        dut.memory.ram[15'h0405 - `ADDR_PROG_START] = {`OPCODE_MOV, 15'h5001, 15'h6004};
        dut.memory.ram[15'h0406 - `ADDR_PROG_START] = {`OPCODE_MOV, 15'h6005, 15'h5012};

        // 4. JMP 条件跳转测试: 如果 0x5003 为 0，跳过 0x0408
        dut.memory.ram[15'h0407 - `ADDR_PROG_START] = {`OPCODE_JMP, 15'h5003, 15'h0409};
        dut.memory.ram[15'h0408 - `ADDR_PROG_START] = {`OPCODE_MOV, 15'h5000, 15'h5013}; // 被跳过的指令

        // 5. 循环累加测试 (1+2+...+10)
        // 0x0409: sum = sum + i
        dut.memory.ram[15'h0409 - `ADDR_PROG_START] = {`OPCODE_MOV, 15'h5004, 15'h6000};
        dut.memory.ram[15'h040A - `ADDR_PROG_START] = {`OPCODE_MOV, 15'h5005, 15'h6001};
        dut.memory.ram[15'h040B - `ADDR_PROG_START] = {`OPCODE_MOV, 15'h6002, 15'h5004};
        
        // 0x040C: i = i + 1
        dut.memory.ram[15'h040C - `ADDR_PROG_START] = {`OPCODE_MOV, 15'h5005, 15'h6000};
        dut.memory.ram[15'h040D - `ADDR_PROG_START] = {`OPCODE_MOV, 15'h5002, 15'h6001};
        dut.memory.ram[15'h040E - `ADDR_PROG_START] = {`OPCODE_MOV, 15'h6002, 15'h5005};

        // 0x040F: temp = i - 11
        dut.memory.ram[15'h040F - `ADDR_PROG_START] = {`OPCODE_MOV, 15'h5005, 15'h6003};
        dut.memory.ram[15'h0410 - `ADDR_PROG_START] = {`OPCODE_MOV, 15'h5006, 15'h6004};
        dut.memory.ram[15'h0411 - `ADDR_PROG_START] = {`OPCODE_MOV, 15'h6005, 15'h5007};

        // 0x0412: 如果 temp == 0 (即 i == limit)，跳出循环
        dut.memory.ram[15'h0412 - `ADDR_PROG_START] = {`OPCODE_JMP, 15'h5007, 15'h0414};
        
        // 0x0413: 否则，跳回 0x0409 继续循环
        dut.memory.ram[15'h0413 - `ADDR_PROG_START] = {`OPCODE_JMP, `ADDR_SYS_ZERO, 15'h0409};
        
        // 0x0414: 结束 (跳过循环后到这里)
        dut.memory.ram[15'h0414 - `ADDR_PROG_START] = {`OPCODE_JMP, `ADDR_SYS_ZERO, 15'h0414}; // 死循环停住

        // 从复位到程序结束都记录波形。
        $dumpfile("zis_full_test.vcd");
        $dumpvars(0, zis_full_test);
        rst_n = 1;

        $display("%s[阶段 2] 开始执行程序...%s\n", `YELLOW, `RESET);
        
        // ========================================================
        // 阶段二：运行等待
        // ========================================================
        repeat(800) @(posedge clk);

        // ========================================================
        // 阶段三：结果自动验证
        // ========================================================
        $display("%s======================================================================%s", `GREEN, `RESET);
        $display("%s%s                        最终测试报告                        %s", `BOLD, `GREEN, `RESET);
        $display("%s======================================================================%s", `GREEN, `RESET);
        
        $display("%s%s【1. 基础数据搬运测试】%s", `BOLD, `CYAN, `RESET);
        check_result("MOV 搬运测试", dut.memory.ram[15'h5010 - `ADDR_PROG_START], 32'd100);

        $display("\n%s%s【2. ALU MMIO 算术运算测试】%s", `BOLD, `CYAN, `RESET);
        check_result("ALU 加法 (100+20)", dut.memory.ram[15'h5011 - `ADDR_PROG_START], 32'd120);
        check_result("ALU 减法 (100-20)", dut.memory.ram[15'h5012 - `ADDR_PROG_START], 32'd80);

        $display("\n%s%s【3. 条件跳转 (JMP) 控制流测试】%s", `BOLD, `CYAN, `RESET);
        check_result("JMP 条件跳过", dut.memory.ram[15'h5013 - `ADDR_PROG_START], 32'd0);

        $display("\n%s%s【4. 复杂循环程序测试 (1+2+...+10)】%s", `BOLD, `CYAN, `RESET);
        check_result("循环累加和 (sum)", dut.memory.ram[15'h5004 - `ADDR_PROG_START], 32'd55);
        check_result("循环计数器 (i)", dut.memory.ram[15'h5005 - `ADDR_PROG_START], 32'd11);

        $display("\n%s======================================================================%s", `MAGENTA, `RESET);
        if (test_failures == 0) begin
            $display("%s%s   融合测试通过：MOV、JMP、ALU 运算和循环结果均正确。              %s", `BOLD, `MAGENTA, `RESET);
        end else begin
            $display("%s%s   融合测试失败：共 %0d 项断言失败。                              %s", `BOLD, `RED, test_failures, `RESET);
        end
        $display("%s======================================================================%s\n", `MAGENTA, `RESET);

        $display("Simulation finished. Press Ctrl+C to exit.\n");
        if (test_failures != 0)
            $fatal(1, "zis_full_test failed with %0d assertion(s)", test_failures);
        $finish;
    end

endmodule