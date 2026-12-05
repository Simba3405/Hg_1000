// ZIS CPU Testbench
// MOV and conditional JMP pipeline tests

`include "zis_defines.v"

module zis_tb;

    reg clk;
    reg rst_n;

    tri  [15:0] GPIO;
    wire [15:0] GPIO_DIR;

    tri  [31:0] HD_DATA;
    wire [31:0] HD_ADDR;
    wire HD_RD;
    wire HD_WR;
    wire HD_READY;
    wire HD_CS;

    zis_hard_disk_model #(.DEPTH(1024)) disk_model (
        .clk       (clk),
        .rst_n     (rst_n),
        .hd_data   (HD_DATA),
        .hd_addr   (HD_ADDR),
        .hd_rd     (HD_RD),
        .hd_wr     (HD_WR),
        .hd_cs     (HD_CS),
        .hd_ready  (HD_READY)
    );

    reg                    disk_we;
    reg [`ADDR_WIDTH-1:0]  disk_wr_addr;
    reg [`DATA_WIDTH-1:0]  disk_wr_data;
    reg [`ADDR_WIDTH-1:0]  disk_rd_addr;
    wire [`DATA_WIDTH-1:0] disk_rd_data;
    wire                   disk_rd_valid;
    tri  [`DATA_WIDTH-1:0] disk_bus;
    wire [`DATA_WIDTH-1:0] disk_addr;
    wire                   disk_rd;
    wire                   disk_wr;
    wire                   disk_cs;
    wire                   disk_ready;

    zis_hard_disk_controller disk_controller (
        .clk       (clk),
        .rst_n     (rst_n),
        .we        (disk_we),
        .wr_addr   (disk_wr_addr),
        .wr_data   (disk_wr_data),
        .rd_addr   (disk_rd_addr),
        .rd_data   (disk_rd_data),
        .rd_valid  (disk_rd_valid),
        .hd_data   (disk_bus),
        .hd_addr   (disk_addr),
        .hd_rd     (disk_rd),
        .hd_wr     (disk_wr),
        .hd_ready  (disk_ready),
        .hd_cs     (disk_cs)
    );

    zis_hard_disk_model #(.DEPTH(1024)) standalone_disk_model (
        .clk       (clk),
        .rst_n     (rst_n),
        .hd_data   (disk_bus),
        .hd_addr   (disk_addr),
        .hd_rd     (disk_rd),
        .hd_wr     (disk_wr),
        .hd_cs     (disk_cs),
        .hd_ready  (disk_ready)
    );

    reg bios_we;
    reg [`ADDR_WIDTH-1:0] bios_addr;
    reg [`DATA_WIDTH-1:0] bios_data;

    wire [`DATA_WIDTH-1:0] pc_debug;
    wire [`DATA_WIDTH-1:0] ir_debug;
    wire [2:0] state_debug;

    zis_top dut (
        .clk            (clk),
        .rst_n          (rst_n),
        .GPIO           (GPIO),
        .GPIO_DIR       (GPIO_DIR),
        .HD_DATA        (HD_DATA),
        .HD_ADDR        (HD_ADDR),
        .HD_RD          (HD_RD),
        .HD_WR          (HD_WR),
        .HD_READY       (HD_READY),
        .HD_CS          (HD_CS),
        .bios_we        (bios_we),
        .bios_addr      (bios_addr),
        .bios_data      (bios_data),
        .pc_debug       (pc_debug),
        .ir_debug       (ir_debug),
        .state_debug    (state_debug)
    );

    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    initial begin
        // Initialize
        rst_n = 0;
        bios_we = 0;
        bios_addr = 15'd0;
        bios_data = 32'd0;
        disk_we = 1'b0;
        disk_wr_addr = 15'd0;
        disk_wr_data = 32'd0;
        disk_rd_addr = 15'd0;

        // Keep reset asserted while loading the program and data RAM.
        repeat(2) @(posedge clk);
        // Release reset so the memory reset branch no longer clears the preload.
        @(negedge clk);
        rst_n = 1;

        // Preload RAM before the first instruction fetch.
        dut.memory.ram[15'h5000 - `ADDR_PROG_START] = 32'd100;
        dut.memory.ram[15'h0400 - `ADDR_PROG_START] = {`OPCODE_MOV, 15'h5000, 15'h5001};
        dut.memory.ram[15'h0401 - `ADDR_PROG_START] = {`OPCODE_JMP, `ADDR_SYS_ZERO, 15'h0403};
        dut.memory.ram[15'h0402 - `ADDR_PROG_START] = {`OPCODE_MOV, `ADDR_SYS_ONE, 15'h5002};
        dut.memory.ram[15'h0403 - `ADDR_PROG_START] = {`OPCODE_MOV, 15'h5001, 15'h5003};
        dut.memory.ram[15'h0404 - `ADDR_PROG_START] = {`OPCODE_JMP, 15'h5003, 15'h0406};
        dut.memory.ram[15'h0405 - `ADDR_PROG_START] = {`OPCODE_MOV, `ADDR_SYS_ONE, 15'h5004};
        dut.memory.ram[15'h0406 - `ADDR_PROG_START] = {`OPCODE_MOV, `ADDR_SYS_ZERO, 15'h5005};
        dut.memory.ram[15'h5006 - `ADDR_PROG_START] = 32'd9;
        dut.memory.ram[15'h5007 - `ADDR_PROG_START] = 32'h2468_ACE0;
        dut.memory.ram[15'h5008 - `ADDR_PROG_START] = 32'd2;
        dut.memory.ram[15'h0407 - `ADDR_PROG_START] = {`OPCODE_MOV, 15'h5006, `ADDR_HD_LBA};
        dut.memory.ram[15'h0408 - `ADDR_PROG_START] = {`OPCODE_MOV, 15'h5007, `ADDR_HD_DATA};
        dut.memory.ram[15'h0409 - `ADDR_PROG_START] = {`OPCODE_MOV, 15'h5008, `ADDR_HD_CMD};
        dut.memory.ram[15'h040A - `ADDR_PROG_START] = {`OPCODE_MOV, `ADDR_HD_LBA, 15'h5009};
        dut.memory.ram[15'h040B - `ADDR_PROG_START] = {`OPCODE_MOV, `ADDR_HD_DATA, 15'h500A};
        // Allow the CPU to execute the program and settle after the jump.
        repeat(70) @(posedge clk);

        if (dut.memory.ram[15'h5001 - `ADDR_PROG_START] !== 32'd100)
            $fatal(1, "MOV failed: RAM[5001] is %h", dut.memory.ram[15'h5001 - `ADDR_PROG_START]);
        if (dut.memory.ram[15'h5002 - `ADDR_PROG_START] !== 32'd0)
            $fatal(1, "Taken JMP failed: skipped MOV changed RAM[5002]");
        if (dut.memory.ram[15'h5003 - `ADDR_PROG_START] !== 32'd100)
            $fatal(1, "JMP target MOV failed: RAM[5003] is %h", dut.memory.ram[15'h5003 - `ADDR_PROG_START]);
        if (dut.memory.ram[15'h5004 - `ADDR_PROG_START] !== 32'd1)
            $fatal(1, "Not-taken JMP failed: fall-through MOV did not execute");
        if (dut.memory.ram[15'h5005 - `ADDR_PROG_START] !== 32'd0)
            $fatal(1, "Target MOV from system zero failed");
        if (dut.memory.ram[15'h5009 - `ADDR_PROG_START] !== 32'd9)
            $fatal(1, "CPU HD LBA MMIO read failed: %h", dut.memory.ram[15'h5009 - `ADDR_PROG_START]);
        if (dut.memory.ram[15'h500A - `ADDR_PROG_START] !== 32'h2468_ACE0)
            $fatal(1, "CPU HD data MMIO read failed: %h", dut.memory.ram[15'h500A - `ADDR_PROG_START]);

        // Exercise the controller against the simulation disk model.
        @(negedge clk);
        disk_wr_addr = `ADDR_HD_LBA;
        disk_wr_data = 32'd7;
        disk_we = 1'b1;
        @(negedge clk);
        disk_rd_addr = `ADDR_HD_LBA;
        #1;
        if (disk_rd_data !== 32'd7 || disk_rd_valid !== 1'b1)
            $fatal(1, "Disk LBA register readback failed: %h", disk_rd_data);
        disk_wr_addr = `ADDR_HD_DATA;
        disk_wr_data = 32'hCAFE_BABE;
        @(negedge clk);
        disk_wr_addr = `ADDR_HD_CMD;
        disk_wr_data = 32'd2;
        @(negedge clk);
        if (disk_cs !== 1'b1 || disk_wr !== 1'b1 || disk_rd !== 1'b0)
            $fatal(1, "Disk write handshake was not asserted");
        disk_rd_addr = `ADDR_HD_STATUS;
        #1;
        if (disk_rd_data !== 32'd1)
            $fatal(1, "Disk busy status missing: %h", disk_rd_data);
        disk_we = 1'b0;
        repeat (2) @(posedge clk);
        disk_rd_addr = `ADDR_HD_STATUS;
        #1;
        if (disk_rd_data !== 32'd2)
            $fatal(1, "Disk complete status missing: %h", disk_rd_data);

        @(negedge clk);
        disk_wr_addr = `ADDR_HD_LBA;
        disk_wr_data = 32'd7;
        disk_we = 1'b1;
        @(negedge clk);
        disk_wr_addr = `ADDR_HD_CMD;
        disk_wr_data = 32'd1;
        @(negedge clk);
        disk_we = 1'b0;
        repeat (2) @(posedge clk);
        disk_rd_addr = `ADDR_HD_DATA;
        #1;
        if (disk_rd_data !== 32'hCAFE_BABE)
            $fatal(1, "Disk model read failed: %h", disk_rd_data);

        // A second write verifies that the controller can accept a new
        // command after completion and that the model stores distinct words.
        @(negedge clk);
        disk_wr_addr = `ADDR_HD_LBA;
        disk_wr_data = 32'd8;
        disk_we = 1'b1;
        @(negedge clk);
        disk_wr_addr = `ADDR_HD_DATA;
        disk_wr_data = 32'h1357_9BDF;
        @(negedge clk);
        disk_wr_addr = `ADDR_HD_CMD;
        disk_wr_data = 32'd2;
        @(negedge clk);
        disk_we = 1'b0;
        repeat (2) @(posedge clk);
        disk_wr_addr = 15'd0;
        disk_rd_addr = 15'd0;
        #1;
        if (disk_rd_valid !== 1'b0)
            $fatal(1, "Unmapped disk register reported valid");

        @(negedge clk);
        disk_wr_addr = `ADDR_HD_LBA;
        disk_wr_data = 32'd8;
        disk_we = 1'b1;
        @(negedge clk);
        disk_wr_addr = `ADDR_HD_CMD;
        disk_wr_data = 32'd1;
        @(negedge clk);
        disk_we = 1'b0;
        repeat (2) @(posedge clk);
        disk_rd_addr = `ADDR_HD_DATA;
        #1;
        if (disk_rd_data !== 32'h1357_9BDF)
            $fatal(1, "Second disk word read failed: %h", disk_rd_data);

        $display("MOV/JMP pipeline tests passed");
        $display("Hard-disk model read/write tests passed");
        $finish;
    end

    initial begin
        $dumpfile("zis_tb.vcd");
        $dumpvars(0, zis_tb);
    end

endmodule
