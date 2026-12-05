// ZIS IO Module
// 256-byte buffer and 16-bit GPIO interface
// All inputs latched by D flip-flops

`include "zis_defines.v"

module zis_io (
    input                   clk,
    input                   rst_n,

    // CPU interface
    input                   we,
    input  [`ADDR_WIDTH-1:0] wr_addr,
    input  [`DATA_WIDTH-1:0] wr_data,
    input  [`ADDR_WIDTH-1:0] rd_addr,
    output [`DATA_WIDTH-1:0] rd_data,
    output                  rd_valid,

    output [15:0]           gpio_out,
    input  [15:0]           gpio_in,
    output [15:0]           gpio_dir
);

    //=========================================================================
    // Single-bit memory: D flip-flops for ALL inputs
    //=========================================================================

    reg [`DATA_WIDTH-1:0] buffer [0:255];
    reg [15:0] gpio_dir_reg;
    reg [15:0] gpio_out_reg;

    //=========================================================================
    // Address decode
    //=========================================================================

    wire is_buffer = (wr_addr >= `ADDR_OUT_BUF_START) && (wr_addr <= `ADDR_OUT_BUF_END);
    wire [7:0] buffer_addr_wr = wr_addr[7:0];
    wire [7:0] buffer_addr_rd = rd_addr[7:0];

    //=========================================================================
    // Write logic: Update D flip-flops on clock edge
    //=========================================================================

    integer i;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            gpio_dir_reg <= 16'd0;
            gpio_out_reg <= 16'd0;
            for (i = 0; i < 256; i = i + 1) begin
                buffer[i] = 32'd0;
            end
        end else begin
            if (we) begin
                case (wr_addr)
                    `ADDR_GPIO_DIR: gpio_dir_reg <= wr_data[15:0];
                    `ADDR_GPIO_OUT: gpio_out_reg <= wr_data[15:0];
                    `ADDR_GPIO_SET: gpio_out_reg <= gpio_out_reg | wr_data[15:0];
                    `ADDR_GPIO_CLR: gpio_out_reg <= gpio_out_reg & ~wr_data[15:0];
                    default: if (is_buffer) buffer[buffer_addr_wr] <= wr_data;
                endcase
            end
        end
    end
    assign gpio_out = gpio_out_reg;
    assign gpio_dir = gpio_dir_reg;

    //=========================================================================
    // Read logic: Pure combinational
    //=========================================================================

    reg [`DATA_WIDTH-1:0] rd_data_reg;
    reg                   rd_valid_reg;

    always @(*) begin
        rd_valid_reg = 1'b1;
        case (rd_addr)
            `ADDR_GPIO_DIR:     rd_data_reg = {16'd0, gpio_dir_reg};
            `ADDR_GPIO_OUT:     rd_data_reg = {16'd0, gpio_out_reg};
            `ADDR_GPIO_IN:      rd_data_reg = {16'd0, gpio_in};
            `ADDR_GPIO_SET:     rd_data_reg = {16'd0, gpio_out_reg};
            `ADDR_GPIO_CLR:     rd_data_reg = {16'd0, gpio_out_reg};
            default: begin
                if ((rd_addr >= `ADDR_OUT_BUF_START) && (rd_addr <= `ADDR_OUT_BUF_END)) begin
                    rd_data_reg = buffer[buffer_addr_rd];
                end else begin
                    rd_data_reg = 32'd0;
                    rd_valid_reg = 1'b0;
                end
            end
        endcase
    end

    assign rd_data = rd_data_reg;
    assign rd_valid = rd_valid_reg;

endmodule
