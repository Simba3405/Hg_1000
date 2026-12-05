// Memory-mapped external hard-disk controller.
// Commands are issued by writing HD_CMD: 1 = read, 2 = write.

`include "zis_defines.v"

module zis_hard_disk_controller (
    input                   clk,
    input                   rst_n,
    input                   we,
    input  [`ADDR_WIDTH-1:0] wr_addr,
    input  [`DATA_WIDTH-1:0] wr_data,
    input  [`ADDR_WIDTH-1:0] rd_addr,
    output reg [`DATA_WIDTH-1:0] rd_data,
    output reg                  rd_valid,
    inout  [`DATA_WIDTH-1:0] hd_data,
    output [`DATA_WIDTH-1:0] hd_addr,
    output                  hd_rd,
    output                  hd_wr,
    input                   hd_ready,
    output                  hd_cs
);

    localparam IDLE = 2'd0;
    localparam READ = 2'd1;
    localparam WRITE = 2'd2;

    reg [1:0] state;
    reg [`DATA_WIDTH-1:0] lba_reg;
    reg [`DATA_WIDTH-1:0] data_reg;
    reg [`DATA_WIDTH-1:0] status_reg;
    reg data_oe;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= IDLE;
            lba_reg <= 32'd0;
            data_reg <= 32'd0;
            status_reg <= 32'd0;
            data_oe <= 1'b0;
        end else begin
            if (we) begin
                case (wr_addr)
                    `ADDR_HD_LBA: lba_reg <= wr_data;
                    `ADDR_HD_DATA: data_reg <= wr_data;
                    `ADDR_HD_CMD: begin
                        if (wr_data == 32'd1 && state == IDLE) begin
                            state <= READ;
                            status_reg <= 32'd1;
                        end else if (wr_data == 32'd2 && state == IDLE) begin
                            state <= WRITE;
                            status_reg <= 32'd1;
                            data_oe <= 1'b1;
                        end
                    end
                    default: begin end
                endcase
            end

            if (state != IDLE && hd_ready) begin
                if (state == READ)
                    data_reg <= hd_data;
                state <= IDLE;
                status_reg <= 32'd2;
                data_oe <= 1'b0;
            end
        end
    end

    assign hd_addr = lba_reg;
    assign hd_data = data_oe ? data_reg : 32'bz;
    assign hd_rd = (state == READ);
    assign hd_wr = (state == WRITE);
    assign hd_cs = (state != IDLE);

    always @(*) begin
        rd_valid = 1'b1;
        case (rd_addr)
            `ADDR_HD_LBA:    rd_data = lba_reg;
            `ADDR_HD_DATA:   rd_data = data_reg;
            `ADDR_HD_STATUS: rd_data = status_reg;
            default: begin
                rd_data = 32'd0;
                rd_valid = 1'b0;
            end
        endcase
    end

endmodule