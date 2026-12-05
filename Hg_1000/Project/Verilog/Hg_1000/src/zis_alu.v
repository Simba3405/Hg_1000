// ZIS ALU Module
// All inputs latched by D flip-flops (single-bit memory)
// Operations are pure combinational logic

`include "zis_defines.v"

module zis_alu (
    input                   clk,
    input                   rst_n,

    // Write interface (from CPU data bus)
    input                   we,
    input  [`ADDR_WIDTH-1:0] wr_addr,
    input  [`DATA_WIDTH-1:0] wr_data,

    // Read interface (to CPU data bus)
    input  [`ADDR_WIDTH-1:0] rd_addr,
    output [`DATA_WIDTH-1:0] rd_data,
    output                  rd_valid
);

    //=========================================================================
    // Single-bit memory: D flip-flops for ALL inputs
    // Each input register is 32 D flip-flops, updated on clock edge when written
    //=========================================================================

    // ALU ADD inputs (latched)
    reg [`DATA_WIDTH-1:0] alu_add_a_reg;
    reg [`DATA_WIDTH-1:0] alu_add_b_reg;

    // ALU SUB inputs (latched)
    reg [`DATA_WIDTH-1:0] alu_sub_a_reg;
    reg [`DATA_WIDTH-1:0] alu_sub_b_reg;

    // Logic operation inputs (latched)
    reg [`DATA_WIDTH-1:0] log_and_a_reg;
    reg [`DATA_WIDTH-1:0] log_and_b_reg;
    reg [`DATA_WIDTH-1:0] log_or_a_reg;
    reg [`DATA_WIDTH-1:0] log_or_b_reg;
    reg [`DATA_WIDTH-1:0] log_not_a_reg;
    reg [`DATA_WIDTH-1:0] log_xor_a_reg;
    reg [`DATA_WIDTH-1:0] log_xor_b_reg;
    reg [`DATA_WIDTH-1:0] log_shl_a_reg;
    reg [`DATA_WIDTH-1:0] log_shl_amt_reg;
    reg [`DATA_WIDTH-1:0] log_shr_a_reg;

    // Comparator inputs (latched)
    reg [`DATA_WIDTH-1:0] cmp_a_reg;
    reg [`DATA_WIDTH-1:0] cmp_b_reg;
    reg [`DATA_WIDTH-1:0] cmp_zero_in_reg;

    //=========================================================================
    // Write logic: Update D flip-flops on clock edge
    //=========================================================================
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            alu_add_a_reg   <= 32'd0;
            alu_add_b_reg   <= 32'd0;
            alu_sub_a_reg   <= 32'd0;
            alu_sub_b_reg   <= 32'd0;
            log_and_a_reg   <= 32'd0;
            log_and_b_reg   <= 32'd0;
            log_or_a_reg    <= 32'd0;
            log_or_b_reg    <= 32'd0;
            log_not_a_reg   <= 32'd0;
            log_xor_a_reg   <= 32'd0;
            log_xor_b_reg   <= 32'd0;
            log_shl_a_reg   <= 32'd0;
            log_shl_amt_reg <= 32'd0;
            log_shr_a_reg   <= 32'd0;
            cmp_a_reg       <= 32'd0;
            cmp_b_reg       <= 32'd0;
            cmp_zero_in_reg <= 32'd0;
        end else if (we) begin
            case (wr_addr)
                `ADDR_ALU_ADD_A:    alu_add_a_reg   <= wr_data;
                `ADDR_ALU_ADD_B:    alu_add_b_reg   <= wr_data;
                `ADDR_ALU_SUB_A:    alu_sub_a_reg   <= wr_data;
                `ADDR_ALU_SUB_B:    alu_sub_b_reg   <= wr_data;
                `ADDR_LOG_AND_A:    log_and_a_reg   <= wr_data;
                `ADDR_LOG_AND_B:    log_and_b_reg   <= wr_data;
                `ADDR_LOG_OR_A:     log_or_a_reg    <= wr_data;
                `ADDR_LOG_OR_B:     log_or_b_reg    <= wr_data;
                `ADDR_LOG_NOT_A:    log_not_a_reg   <= wr_data;
                `ADDR_LOG_XOR_A:    log_xor_a_reg   <= wr_data;
                `ADDR_LOG_XOR_B:    log_xor_b_reg   <= wr_data;
                `ADDR_LOG_SHL_A:    log_shl_a_reg   <= wr_data;
                `ADDR_LOG_SHL_AMT:  log_shl_amt_reg <= wr_data;
                `ADDR_LOG_SHR_A:    log_shr_a_reg   <= wr_data;
                `ADDR_CMP_A:        cmp_a_reg       <= wr_data;
                `ADDR_CMP_B:        cmp_b_reg       <= wr_data;
                `ADDR_CMP_ZERO_IN:  cmp_zero_in_reg <= wr_data;
                default: ;
            endcase
        end
    end

    //=========================================================================
    // Pure combinational logic: Operations happen instantly (combinational)
    // Outputs are directly readable without clock
    //=========================================================================

    // ALU ADD: Pure combinational
    wire [`DATA_WIDTH:0] add_result_full;  // 33-bit for carry
    assign add_result_full = {1'b0, alu_add_a_reg} + {1'b0, alu_add_b_reg};
    wire [`DATA_WIDTH-1:0] alu_add_out = add_result_full[`DATA_WIDTH-1:0];
    wire                   alu_add_carry = add_result_full[`DATA_WIDTH];

    // ALU SUB: Using adder with XOR + Cin (Control=1 for subtract)
    // A - B = A + (~B) + 1
    wire [`DATA_WIDTH-1:0] sub_b_xor = alu_sub_b_reg ^ {32{1'b1}};  // ~B
    wire [`DATA_WIDTH:0] sub_result_full;
    assign sub_result_full = {1'b0, alu_sub_a_reg} + {1'b0, sub_b_xor} + 33'd1;
    wire [`DATA_WIDTH-1:0] alu_sub_out = sub_result_full[`DATA_WIDTH-1:0];
    wire                   alu_sub_carry = sub_result_full[`DATA_WIDTH];

    // Logic operations: Pure combinational
    wire [`DATA_WIDTH-1:0] log_and_out  = log_and_a_reg & log_and_b_reg;
    wire [`DATA_WIDTH-1:0] log_or_out   = log_or_a_reg  | log_or_b_reg;
    wire [`DATA_WIDTH-1:0] log_not_out  = ~log_not_a_reg;
    wire [`DATA_WIDTH-1:0] log_xor_out  = log_xor_a_reg ^ log_xor_b_reg;
    wire [`DATA_WIDTH-1:0] log_shl_out  = log_shl_a_reg << log_shl_amt_reg[4:0];  // Shift by lower 5 bits
    wire [`DATA_WIDTH-1:0] log_shr_out  = log_shr_a_reg >> log_shl_amt_reg[4:0];  // Note: using same amt register

    // Comparator: Pure combinational
    wire cmp_eq  = (cmp_a_reg == cmp_b_reg);
    wire cmp_gt  = ($signed(cmp_a_reg) > $signed(cmp_b_reg));
    wire [`DATA_WIDTH-1:0] cmp_out = cmp_eq ? 32'd0 : (cmp_gt ? 32'd1 : 32'd2);  // 0=eq, 1=gt, 2=lt
    wire [`DATA_WIDTH-1:0] cmp_zero_out = (cmp_zero_in_reg == 32'd0) ? 32'd1 : 32'd0;  // 1=zero, 0=nonzero

    //=========================================================================
    // Read logic: Pure combinational, directly readable
    //=========================================================================
    reg [`DATA_WIDTH-1:0] rd_data_reg;
    reg                   rd_valid_reg;

    always @(*) begin
        rd_valid_reg = 1'b1;
        case (rd_addr)
            `ADDR_ALU_ADD_OUT:   rd_data_reg = alu_add_out;
            `ADDR_ALU_SUB_OUT:   rd_data_reg = alu_sub_out;
            `ADDR_LOG_AND_OUT:   rd_data_reg = log_and_out;
            `ADDR_LOG_OR_OUT:    rd_data_reg = log_or_out;
            `ADDR_LOG_NOT_OUT:   rd_data_reg = log_not_out;
            `ADDR_LOG_XOR_OUT:   rd_data_reg = log_xor_out;
            `ADDR_LOG_SHL_OUT:   rd_data_reg = log_shl_out;
            `ADDR_LOG_SHR_OUT:   rd_data_reg = log_shr_out;
            `ADDR_CMP_OUT:       rd_data_reg = cmp_out;
            `ADDR_CMP_ZERO_OUT:  rd_data_reg = cmp_zero_out;
            // Also allow reading back inputs for debugging
            `ADDR_ALU_ADD_A:     rd_data_reg = alu_add_a_reg;
            `ADDR_ALU_ADD_B:     rd_data_reg = alu_add_b_reg;
            `ADDR_ALU_SUB_A:     rd_data_reg = alu_sub_a_reg;
            `ADDR_ALU_SUB_B:     rd_data_reg = alu_sub_b_reg;
            default: begin
                rd_data_reg = 32'd0;
                rd_valid_reg = 1'b0;
            end
        endcase
    end

    assign rd_data = rd_data_reg;
    assign rd_valid = rd_valid_reg;

endmodule
