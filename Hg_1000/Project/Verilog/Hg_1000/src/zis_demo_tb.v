`timescale 1ns / 1ps

`include "zis_defines.v"

// ==========================================
// ANSI 颜色宏定义 - 用于终端彩色输出
// ==========================================
`define RED     "\033[1;31m"
`define GREEN   "\033[1;32m"
`define YELLOW  "\033[1;33m"
`define BLUE    "\033[1;34m"
`define MAGENTA "\033[1;35m"
`define CYAN    "\033[1;36m"
`define RESET   "\033[0m"
`define BOLD    "\033[1m"

module zis_demo_tb;

    // ==========================================
    // 1. 信号定义
    // ==========================================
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

    // ==========================================
    // 2. 实例化顶层 CPU (zis_top)
    // ==========================================
    zis_top dut (
        .clk        (clk),
        .rst_n      (rst_n),
        .GPIO       (GPIO),
        .GPIO_DIR   (GPIO_DIR),
        .HD_DATA    (HD_DATA),
        .HD_ADDR    (HD_ADDR),
        .HD_RD      (HD_RD),
        .HD_WR      (HD_WR),
        .HD_READY   (HD_READY),
        .HD_CS      (HD_CS),
        .bios_we    (bios_we),
        .bios_addr  (bios_addr),
        .bios_data  (bios_data),
        .pc_debug   (pc_debug),
        .ir_debug   (ir_debug),
        .state_debug(state_debug)
    );

    // ==========================================
    // 3. 实例化硬盘仿真模型
    // ==========================================
    zis_hard_disk_model u_hd_model (
        .clk        (clk),
        .rst_n      (rst_n),
        .hd_data    (HD_DATA),
        .hd_addr    (HD_ADDR),
        .hd_rd      (HD_RD),
        .hd_wr      (HD_WR),
        .hd_ready   (HD_READY),
        .hd_cs      (HD_CS)
    );

    // ==========================================
    // 4. 时钟生成 (100MHz, 周期 10ns)
    // ==========================================
    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    // ==========================================
    // 5. 核心演示流程 (含 1+2+...+10 循环累加)
    // ==========================================
    initial begin
        // 先复位并等待 RAM 清零完成，再装载程序和数据。
        rst_n = 0;
        repeat(2) @(posedge clk);
        @(negedge clk);

        // 保留从复位到测试结束的完整波形。
        $dumpfile("zis_demo.vcd");
        $dumpvars(0, zis_demo_tb);

        // ========================================================
        // 第一步：装载程序和数据
        // ⚠️ 注意：必须先装载，再解除复位（这是你之前修复的关键点）
        // ========================================================
        
        // --- 累加器初始化 ---
        // 0x5004 存放累加和 (初始为 0)
        dut.memory.ram[15'h5004 - `ADDR_PROG_START] = 32'd0;
        // 0x5005 存放当前计数器 (初始为 1)
        dut.memory.ram[15'h5005 - `ADDR_PROG_START] = 32'd1;
        // 0x5006 存放循环结束计数 (11)
        dut.memory.ram[15'h5006 - `ADDR_PROG_START] = 32'd11;
        // 0x5007 存放常量 1 (用于递增)
        dut.memory.ram[15'h5007 - `ADDR_PROG_START] = 32'd1;

        // --- 循环累加程序 ---
        // 计算逻辑: sum(0x5004) = sum + i (0x5005)，直到 i > 10
        // 0x0400: MOV 0x5004 -> 0x6000 (把累加和写给 ALU A)
        dut.memory.ram[15'h0400 - `ADDR_PROG_START] = {`OPCODE_MOV, 15'h5004, 15'h6000};
        // 0x0401: MOV 0x5005 -> 0x6001 (把当前 i 写给 ALU B)
        dut.memory.ram[15'h0401 - `ADDR_PROG_START] = {`OPCODE_MOV, 15'h5005, 15'h6001};
        // 0x0402: MOV 0x6002 -> 0x5004 (把 ALU 结果写回累加和)
        dut.memory.ram[15'h0402 - `ADDR_PROG_START] = {`OPCODE_MOV, 15'h6002, 15'h5004};
        
        // 0x0403: MOV 0x5005 -> 0x6000 (把当前 i 写给 ALU A)
        dut.memory.ram[15'h0403 - `ADDR_PROG_START] = {`OPCODE_MOV, 15'h5005, 15'h6000};
        // 0x0404: MOV 0x5007 -> 0x6001 (把常量 1 写给 ALU B)
        dut.memory.ram[15'h0404 - `ADDR_PROG_START] = {`OPCODE_MOV, 15'h5007, 15'h6001};
        // 0x0405: MOV 0x6002 -> 0x5005 (把 i+1 写回 i)
        dut.memory.ram[15'h0405 - `ADDR_PROG_START] = {`OPCODE_MOV, 15'h6002, 15'h5005};

        // 0x0406: MOV 0x5005 -> SUB_A (当前计数器)
        dut.memory.ram[15'h0406 - `ADDR_PROG_START] = {`OPCODE_MOV, 15'h5005, 15'h6003};
        // 0x0407: MOV 0x5006 -> SUB_B (结束计数 11)
        dut.memory.ram[15'h0407 - `ADDR_PROG_START] = {`OPCODE_MOV, 15'h5006, 15'h6004};
        // 0x0408: MOV SUB_OUT -> 0x5000 (计数器等于 11 时差值为 0)
        dut.memory.ram[15'h0408 - `ADDR_PROG_START] = {`OPCODE_MOV, 15'h6005, 15'h5000};

        // 0x0409: 计数器到 11 时跳到结束自循环
        dut.memory.ram[15'h0409 - `ADDR_PROG_START] = {`OPCODE_JMP, 15'h5000, 15'h040B};
        // 0x040A: JMP SYS_ZERO, 0x0400 (无条件回到循环开头)
        dut.memory.ram[15'h040A - `ADDR_PROG_START] = {`OPCODE_JMP, `ADDR_SYS_ZERO, 15'h0400};
        // 0x040B: 结束自循环，避免继续执行未初始化指令
        dut.memory.ram[15'h040B - `ADDR_PROG_START] = {`OPCODE_JMP, `ADDR_SYS_ZERO, 15'h040B};

        // --- 延迟一段时间让程序运行完毕 ---
        // 由于累加需要 10 次循环，每次循环指令较多，需要足够的时钟周期
        // 大约 10 * 10 = 100 个周期，保险起见给 400 个周期
        $display("\n%s========================================================%s", `CYAN, `RESET);
        $display("%s%s           ZIS 极简指令集 CPU 演示程序           %s", `BOLD, `BLUE, `RESET);
        $display("%s========================================================%s\n", `CYAN, `RESET);

        $display("%s[状态] 程序与数据已加载，启动 1+2+...+10 循环累加...%s", `YELLOW, `RESET);

        // --- 解除复位 ---
        rst_n = 1;
        
        // --- 等待循环结束 ---
        repeat(400) @(posedge clk);

        // ==========================================
        // 6. 结果自动验证与彩色输出
        // ==========================================
        $display("\n%s========================================================%s", `GREEN, `RESET);
        $display("%s%s              测试结果验证报告               %s", `BOLD, `GREEN, `RESET);
        $display("%s========================================================%s", `GREEN, `RESET);

        // 读取累加和结果
        if (dut.memory.ram[15'h5004 - `ADDR_PROG_START] == 32'd55) 
            $display("  %s[结果 1]%s 0x5004 累加和: %s%d%s  (期望: 55)  -> %s✅ 通过%s", 
                `CYAN, `RESET, `BOLD, dut.memory.ram[15'h5004 - `ADDR_PROG_START], `RESET, `GREEN, `RESET);
        else
            $display("  %s[结果 1]%s 0x5004 累加和: %s%d%s  (期望: 55)  -> %s❌ 失败%s", 
                `CYAN, `RESET, `BOLD, dut.memory.ram[15'h5004 - `ADDR_PROG_START], `RESET, `RED, `RESET);

        // 读取计数器结果 (i 最终应为 11)
        if (dut.memory.ram[15'h5005 - `ADDR_PROG_START] == 32'd11) 
            $display("  %s[结果 2]%s 0x5005 计数器: %s%d%s  (期望: 11)  -> %s✅ 通过%s", 
                `CYAN, `RESET, `BOLD, dut.memory.ram[15'h5005 - `ADDR_PROG_START], `RESET, `GREEN, `RESET);
        else
            $display("  %s[结果 2]%s 0x5005 计数器: %s%d%s  (期望: 11)  -> %s❌ 失败%s", 
                `CYAN, `RESET, `BOLD, dut.memory.ram[15'h5005 - `ADDR_PROG_START], `RESET, `RED, `RESET);

        $display("\n%s========================================================%s", `MAGENTA, `RESET);
        if ((dut.memory.ram[15'h5004 - `ADDR_PROG_START] == 32'd55) &&
            (dut.memory.ram[15'h5005 - `ADDR_PROG_START] == 32'd11))
            $display("%s%s   演示验证通过：循环累加结果符合预期。              %s", `BOLD, `MAGENTA, `RESET);
        else
            $display("%s%s   演示验证失败：请检查上方各项测试结果。            %s", `BOLD, `RED, `RESET);
        $display("%s========================================================%s\n", `MAGENTA, `RESET);
        
        $display("Simulation finished. Press Ctrl+C to exit.\n");
        $finish;
    end

endmodule