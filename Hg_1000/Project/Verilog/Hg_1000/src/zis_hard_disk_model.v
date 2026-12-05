// Simulation-only block storage model for the external hard-disk bus.
// One 32-bit word is addressed by each HD_ADDR value.

`include "zis_defines.v"

module zis_hard_disk_model #(
    parameter DEPTH = 1024
) (
    input                   clk,
    input                   rst_n,
    inout  [`DATA_WIDTH-1:0] hd_data,
    input  [`DATA_WIDTH-1:0] hd_addr,
    input                   hd_rd,
    input                   hd_wr,
    input                   hd_cs,
    output                  hd_ready
);

    reg [`DATA_WIDTH-1:0] storage [0:DEPTH-1];
    integer index;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            for (index = 0; index < DEPTH; index = index + 1)
                storage[index] <= 32'd0;
        end else if (hd_cs && hd_wr && (hd_addr < DEPTH)) begin
            storage[hd_addr] <= hd_data;
        end
    end

    assign hd_data = (hd_cs && hd_rd && (hd_addr < DEPTH)) ? storage[hd_addr] : 32'bz;
    assign hd_ready = hd_cs && (hd_rd || hd_wr) && (hd_addr < DEPTH);

endmodule