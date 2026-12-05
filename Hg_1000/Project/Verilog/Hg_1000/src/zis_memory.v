// ZIS Memory Module

`include "zis_defines.v"

module zis_memory (
    input                   clk,
    input                   rst_n,

    input                   we,
    input  [`ADDR_WIDTH-1:0] addr,
    input  [`DATA_WIDTH-1:0] wr_data,
    output [`DATA_WIDTH-1:0] rd_data,

    input                   bios_we,
    input  [`ADDR_WIDTH-1:0] bios_addr,
    input  [`DATA_WIDTH-1:0] bios_data
);

    // Memory arrays
    reg [`DATA_WIDTH-1:0] ram [0:24575];
    reg [`DATA_WIDTH-1:0] bios_rom [0:255];

    // CPU address decode. RAM contains only the program and data regions.
    wire is_bios;
    wire is_ram;
    wire [14:0] ram_addr;
    wire [7:0]  bios_addr_internal;

    assign is_bios = (addr >= `ADDR_BIOS_START) && (addr <= `ADDR_BIOS_END);
    assign is_ram  = ((addr >= `ADDR_PROG_START) && (addr <= `ADDR_PROG_END)) ||
                     ((addr >= `ADDR_DATA_START) && (addr <= `ADDR_DATA_END));
    assign ram_addr = addr - `ADDR_PROG_START;
    assign bios_addr_internal = addr[7:0];

    // BIOS programming address decode.
    reg bios_in_prog;
    reg bios_in_data;
    reg bios_is_ram;
    reg bios_is_bios;
    reg [14:0] bios_ram_addr;

    always @(*) begin
        bios_in_prog = (bios_addr >= `ADDR_PROG_START) &&
                       (bios_addr <= `ADDR_PROG_END);
        bios_in_data = (bios_addr >= `ADDR_DATA_START) &&
                       (bios_addr <= `ADDR_DATA_END);
        bios_is_ram = bios_in_prog || bios_in_data;
        bios_is_bios = (bios_addr >= `ADDR_BIOS_START) &&
                       (bios_addr <= `ADDR_BIOS_END);

        bios_ram_addr = bios_addr - `ADDR_PROG_START;
    end

    // Single always block for writes
    integer i;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            for (i = 0; i < 24576; i = i + 1) begin
                ram[i] = 32'd0;
            end
            for (i = 0; i < 256; i = i + 1) begin
                bios_rom[i] = 32'd0;
            end
        end else begin
            if (bios_we) begin
                $display("[MEM] CLK=%0t addr=%h data=%h", $time, bios_addr, bios_data);
                $display("[MEM]   prog=%b data=%b ram=%b bios=%b", bios_in_prog, bios_in_data, bios_is_ram, bios_is_bios);

                if (bios_is_ram) begin
                    ram[bios_ram_addr] <= bios_data;
                    $display("[MEM]   -> RAM WRITE: ram[%h] = %h", bios_ram_addr, bios_data);
                end else if (bios_is_bios) begin
                    bios_rom[bios_addr[7:0]] <= bios_data;
                    $display("[MEM]   -> ROM WRITE: rom[%h] = %h", bios_addr[7:0], bios_data);
                end else begin
                    $display("[MEM]   -> REJECTED");
                end
            end
            else if (we && is_ram) begin
                ram[ram_addr] <= wr_data;
            end
        end
    end

    // Read logic
    reg [`DATA_WIDTH-1:0] rd_data_reg;
    always @(*) begin
        if (is_bios) begin
            rd_data_reg = bios_rom[bios_addr_internal];
        end else if (is_ram) begin
            rd_data_reg = ram[ram_addr];
        end else begin
            rd_data_reg = 32'd0;
        end
    end
    assign rd_data = rd_data_reg;

endmodule
