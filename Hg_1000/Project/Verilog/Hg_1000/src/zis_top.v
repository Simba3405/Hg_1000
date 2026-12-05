// ZIS CPU Top Level
// Unified memory-mapped architecture
// All devices share 15-bit address space

`include "zis_defines.v"

module zis_top (
    input                   clk,
    input                   rst_n,

    // General-purpose GPIO pins
    inout  [15:0]           GPIO,
    output [15:0]           GPIO_DIR,

    // External hard-disk interface
    inout  [31:0]            HD_DATA,
    output [31:0]            HD_ADDR,
    output                  HD_RD,
    output                  HD_WR,
    input                   HD_READY,
    output                  HD_CS,

    // BIOS initialization interface
    input                   bios_we,
    input  [`ADDR_WIDTH-1:0] bios_addr,
    input  [`DATA_WIDTH-1:0] bios_data,

    // Debug outputs
    output [`DATA_WIDTH-1:0] pc_debug,
    output [`DATA_WIDTH-1:0] ir_debug,
    output [2:0]             state_debug
);

    //=========================================================================
    // Internal buses between CPU, Memory, ALU, IO
    //=========================================================================

    // CPU -> Memory
    wire [`ADDR_WIDTH-1:0] cpu_mem_addr;
    wire                   cpu_mem_we;
    wire [`DATA_WIDTH-1:0] cpu_mem_wr_data;
    wire [`DATA_WIDTH-1:0] cpu_mem_rd_data;

    // CPU -> MMIO (shared address/data for ALU and IO)
    wire [`ADDR_WIDTH-1:0] cpu_mmio_addr;
    wire                   cpu_mmio_we;
    wire [`DATA_WIDTH-1:0] cpu_mmio_wr_data;
    wire [`DATA_WIDTH-1:0] cpu_mmio_rd_data;
    wire                   cpu_mmio_rd_valid;

    // ALU -> Top
    wire [`DATA_WIDTH-1:0] alu_rd_data;
    wire                   alu_rd_valid;

    // IO -> Top
    wire [`DATA_WIDTH-1:0] io_rd_data;
    wire                   io_rd_valid;
    wire [15:0]            gpio_out_data;
    wire [`DATA_WIDTH-1:0] hd_rd_data;
    wire                   hd_rd_valid;

    //=========================================================================
    // Address decode for MMIO (ALU vs IO)
    //=========================================================================

    wire is_alu_mmio = (cpu_mmio_addr >= `ADDR_ALU_ADD_A) && (cpu_mmio_addr <= `ADDR_CMP_ZERO_OUT) ||
                       (cpu_mmio_addr >= `ADDR_REG_AX) && (cpu_mmio_addr <= `ADDR_REG_BX);
    wire is_hd_mmio  = (cpu_mmio_addr >= `ADDR_HD_LBA) && (cpu_mmio_addr <= `ADDR_HD_STATUS);
    wire is_io_mmio  = ((cpu_mmio_addr >= `ADDR_SYS_START) && (cpu_mmio_addr < `ADDR_HD_LBA)) ||
                       (cpu_mmio_addr >= `ADDR_OUT_BUF_START) && (cpu_mmio_addr <= `ADDR_OUT_BUF_END);

    //=========================================================================
    // CPU Core
    //=========================================================================

    zis_core cpu_core (
        .clk            (clk),
        .rst_n          (rst_n),
        .mem_addr       (cpu_mem_addr),
        .mem_we         (cpu_mem_we),
        .mem_wr_data    (cpu_mem_wr_data),
        .mem_rd_data    (cpu_mem_rd_data),
        .mmio_addr      (cpu_mmio_addr),
        .mmio_we        (cpu_mmio_we),
        .mmio_wr_data   (cpu_mmio_wr_data),
        .mmio_rd_data   (cpu_mmio_rd_data),
        .mmio_rd_valid  (cpu_mmio_rd_valid),
        .pc_debug       (pc_debug),
        .ir_debug       (ir_debug),
        .state_debug    (state_debug)
    );

    //=========================================================================
    // Memory Module (RAM + BIOS ROM)
    //=========================================================================

    zis_memory memory (
        .clk            (clk),
        .rst_n          (rst_n),
        .we             (cpu_mem_we),
        .addr           (cpu_mem_addr),
        .wr_data        (cpu_mem_wr_data),
        .rd_data        (cpu_mem_rd_data),
        .bios_we        (bios_we),
        .bios_addr      (bios_addr),
        .bios_data      (bios_data)
    );

    //=========================================================================
    // ALU Module
    //=========================================================================

    zis_alu alu (
        .clk            (clk),
        .rst_n          (rst_n),
        .we             (cpu_mmio_we && is_alu_mmio),
        .wr_addr        (cpu_mmio_addr),
        .wr_data        (cpu_mmio_wr_data),
        .rd_addr        (cpu_mmio_addr),
        .rd_data        (alu_rd_data),
        .rd_valid       (alu_rd_valid)
    );

    //=========================================================================
    // IO Module
    //=========================================================================

    zis_io io_module (
        .clk            (clk),
        .rst_n          (rst_n),
        .we             (cpu_mmio_we && is_io_mmio),
        .wr_addr        (cpu_mmio_addr),
        .wr_data        (cpu_mmio_wr_data),
        .rd_addr        (cpu_mmio_addr),
        .rd_data        (io_rd_data),
        .rd_valid       (io_rd_valid),
        .gpio_out       (gpio_out_data),
        .gpio_in        (GPIO),
        .gpio_dir       (GPIO_DIR)
    );

    zis_hard_disk_controller hard_disk (
        .clk            (clk),
        .rst_n          (rst_n),
        .we             (cpu_mmio_we && is_hd_mmio),
        .wr_addr        (cpu_mmio_addr),
        .wr_data        (cpu_mmio_wr_data),
        .rd_addr        (cpu_mmio_addr),
        .rd_data        (hd_rd_data),
        .rd_valid       (hd_rd_valid),
        .hd_data        (HD_DATA),
        .hd_addr        (HD_ADDR),
        .hd_rd          (HD_RD),
        .hd_wr          (HD_WR),
        .hd_ready       (HD_READY),
        .hd_cs          (HD_CS)
    );

    // The disk is physically external but is controlled through the HD MMIO
    // window and the dedicated pins above.
    genvar gpio_bit;
    generate
        for (gpio_bit = 0; gpio_bit < 16; gpio_bit = gpio_bit + 1) begin : gpio_tristate
            assign GPIO[gpio_bit] = GPIO_DIR[gpio_bit] ? gpio_out_data[gpio_bit] : 1'bz;
        end
    endgenerate
    //=========================================================================
    // MMIO read data MUX: Select between ALU and IO
    //=========================================================================

    assign cpu_mmio_rd_data  = alu_rd_valid ? alu_rd_data :
                               io_rd_valid  ? io_rd_data  :
                               hd_rd_valid  ? hd_rd_data  : 32'd0;

    assign cpu_mmio_rd_valid = alu_rd_valid || io_rd_valid || hd_rd_valid;

endmodule
