`timescale 1ns / 1ps
`include "zis_defines.v"

module zis_compiler_tb;
    reg clk;
    reg rst_n;
    wire [15:0] GPIO;
    wire [15:0] GPIO_DIR;
    assign GPIO = 16'bz; 
    wire [31:0] HD_DATA;
    wire [31:0] HD_ADDR;
    wire        HD_RD, HD_WR, HD_READY, HD_CS;
    reg         bios_we = 1'b0;
    reg  [14:0] bios_addr = 15'd0;
    reg  [31:0] bios_data = 32'd0;
    wire [31:0] pc_debug, ir_debug;
    wire [2:0]  state_debug;

    zis_top dut (
        .clk(clk), .rst_n(rst_n), .GPIO(GPIO), .GPIO_DIR(GPIO_DIR),
        .HD_DATA(HD_DATA), .HD_ADDR(HD_ADDR), .HD_RD(HD_RD), .HD_WR(HD_WR), .HD_READY(HD_READY), .HD_CS(HD_CS),
        .bios_we(bios_we), .bios_addr(bios_addr), .bios_data(bios_data),
        .pc_debug(pc_debug), .ir_debug(ir_debug), .state_debug(state_debug)
    );
    zis_hard_disk_model u_hd_model (.clk(clk), .rst_n(rst_n), .hd_data(HD_DATA), .hd_addr(HD_ADDR), .hd_rd(HD_RD), .hd_wr(HD_WR), .hd_ready(HD_READY), .hd_cs(HD_CS));

    initial begin clk = 0; forever #5 clk = ~clk; end

    reg [31:0] program_mem [0:24575];
    reg [31:0] expected_mem [0:0];
    integer i;

    initial begin
        $readmemh("program.hex", program_mem);
        $readmemh("expected.hex", expected_mem);
        $display("\n================================================================");
        $display("       ZIS Water Slides 样例：编译、装载、执行      ");
        $display("================================================================");
        $display("[样例输入] V=%0d, E=%0d, K=%0d",
             program_mem[15'h5000 - `ADDR_PROG_START],
             program_mem[15'h5001 - `ADDR_PROG_START],
             program_mem[15'h5002 - `ADDR_PROG_START]);

        rst_n = 0;
        @(posedge clk);
        @(negedge clk);

        // The sparse image contains code, fixed-address input data, and constants.
        for (i = 0; i < 24576; i = i + 1) begin
            if ((^program_mem[i]) !== 1'bx)
                dut.memory.ram[i] = program_mem[i];
        end

        $dumpfile("zis_compiler_tb.vcd");
        $dumpvars(0, clk, rst_n, pc_debug, ir_debug, state_debug);
        $display("[运行] 编译映像已装入 RAM，CPU 从 0x0400 开始执行。");
        rst_n = 1;
        repeat(2000) @(posedge clk);

        $display("\n[运行结果] Water Slides 样例:");
        $display("  实际输出 RAM[0x5FFF] = %0d", dut.memory.ram[15'h5FFF - `ADDR_PROG_START]);
        $display("  题面期望值            = %0d", expected_mem[0]);

        if (dut.memory.ram[15'h5FFF - `ADDR_PROG_START] === expected_mem[0]) begin
            $display("\n[通过] ZIS 执行结果与 NOI 样例输出一致。");
            $finish;
        end else begin
            $fatal(1, "Water Slides sample failed: actual=%0d expected=%0d",
                   dut.memory.ram[15'h5FFF - `ADDR_PROG_START], expected_mem[0]);
        end
    end
endmodule