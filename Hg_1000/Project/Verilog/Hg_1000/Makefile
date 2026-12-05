# ZIS CPU Makefile
# Simulation with Icarus Verilog

IVERILOG = iverilog
VVP = vvp
GTKWAVE = gtkwave
CXX ?= g++
CXXFLAGS ?= -O2 -std=c++17 -static-libgcc -static-libstdc++
ROOT_DIR = ../../..
COMPILER = zisc
PROGRAM_IMAGE = program.hex
EXPECTED_IMAGE = expected.hex

RTL_SRC = src/zis_defines.v src/zis_alu.v src/zis_memory.v src/zis_io.v src/zis_hard_disk.v src/zis_core.v src/zis_top.v
SIM_SRC = $(RTL_SRC) src/zis_hard_disk_model.v src/zis_tb.v
TOP = zis_tb

.PHONY: all sim wave clean synth openlane demo wave_demo full_test wave_full compile run_compiler wave_compiler

all: sim

sim: $(TOP).vcd

$(TOP).vcd: $(SIM_SRC)
	$(IVERILOG) -g2012 -I src -s $(TOP) -o $(TOP).vvp $(SIM_SRC)
	$(VVP) $(TOP).vvp

wave: $(TOP).vcd
	$(GTKWAVE) $(TOP).vcd &

clean:
	rm -f *.vvp *.vcd $(COMPILER) $(COMPILER).exe $(PROGRAM_IMAGE) $(EXPECTED_IMAGE)

# Synthesis with Yosys (optional)
synth:
	yosys -p 'read_verilog -I src $(RTL_SRC)' \
	      -p 'synth_ice40 -top zis_top -json zis_top.json'

# OpenLane classic flow. Run from this directory with OpenLane installed.
openlane:
	flow.tcl -design .
# ==========================================
# 专属展示目标：彩色终端打印 + 自动验证
# ==========================================
demo:
	$(IVERILOG) -g2012 -I src -s zis_demo_tb -o zis_demo.vvp \
	src/zis_defines.v \
	src/zis_alu.v \
	src/zis_memory.v \
	src/zis_io.v \
	src/zis_hard_disk.v \
	src/zis_hard_disk_model.v \
	src/zis_core.v \
	src/zis_top.v \
	src/zis_demo_tb.v
	$(VVP) zis_demo.vvp

# 用于打开刚才演示生成的波形
wave_demo:
	$(GTKWAVE) zis_demo.vcd &

# 终极融合测试

full_test:
	$(IVERILOG) -g2012 -I src -s zis_full_test -o zis_full_test.vvp \
	src/zis_defines.v \
	src/zis_alu.v \
	src/zis_memory.v \
	src/zis_io.v \
	src/zis_hard_disk.v \
	src/zis_hard_disk_model.v \
	src/zis_core.v \
	src/zis_top.v \
	src/zis_full_test.v
	$(VVP) zis_full_test.vvp

# 查看波形（配合上面的测试）
wave_full:
	$(GTKWAVE) zis_full_test.vcd &

# Compile the root-level compiler and the root-level NOI problem sample.
compile:
	@echo
	@echo "========== [1/4] 构建 ZIS 编译器 =========="
	$(CXX) $(CXXFLAGS) $(ROOT_DIR)/zisc.cpp -o $(COMPILER)
	@echo "========== [2/4] 编译 NOI 样例 =========="
	./$(COMPILER) $(ROOT_DIR)/test.txt $(PROGRAM_IMAGE) $(EXPECTED_IMAGE)

run_compiler: compile
	@echo "========== [3/4] 构建 CPU 仿真器 =========="
	$(IVERILOG) -g2012 -I src -s zis_compiler_tb -o zis_compiler_tb.vvp \
	src/zis_defines.v \
	src/zis_alu.v \
	src/zis_memory.v \
	src/zis_io.v \
	src/zis_hard_disk.v \
	src/zis_hard_disk_model.v \
	src/zis_core.v \
	src/zis_top.v \
	src/zis_compiler_tb.v
	@echo "========== [4/4] 运行样例并核对结果 =========="
	$(VVP) zis_compiler_tb.vvp

wave_compiler:
	$(GTKWAVE) zis_compiler_tb.vcd &