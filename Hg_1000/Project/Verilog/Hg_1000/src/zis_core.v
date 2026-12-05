// ZIS CPU Core - Fixed Version
// 3-stage pipeline: FETCH -> EXECUTE -> WRITEBACK
// Instructions: MOV, JMP (2 instructions = Turing complete)
// All device inputs have single-bit memory (D flip-flops)

`include "zis_defines.v"

module zis_core_legacy (
    input                   clk,
    input                   rst_n,

    // Memory interface (for RAM/ROM access)
    output reg [`ADDR_WIDTH-1:0] mem_addr,
    output reg                   mem_we,
    output reg [`DATA_WIDTH-1:0] mem_wr_data,
    input      [`DATA_WIDTH-1:0] mem_rd_data,

    // MMIO interface (for ALU, IO, registers)
    output reg [`ADDR_WIDTH-1:0] mmio_addr,
    output reg                   mmio_we,
    output reg [`DATA_WIDTH-1:0] mmio_wr_data,
    input      [`DATA_WIDTH-1:0] mmio_rd_data,
    input                        mmio_rd_valid,

    // System registers (exposed for debugging)
    output     [`DATA_WIDTH-1:0] pc_debug,
    output     [`DATA_WIDTH-1:0] ir_debug,
    output     [2:0]             state_debug
);

    //=========================================================================
    // Pipeline Stage Registers (Single-bit memory = D flip-flops)
    //=========================================================================

    // Stage 1: FETCH -> Latch instruction from memory
    reg [`DATA_WIDTH-1:0] s1_ir;        // Instruction register
    reg [`ADDR_WIDTH-1:0] s1_pc;        // PC value for this instruction
    reg                   s1_valid;     // Valid instruction

    // Stage 2: EXECUTE -> Decode and read source
    reg [`DATA_WIDTH-1:0] s2_ir;
    reg [`ADDR_WIDTH-1:0] s2_pc;
    reg                   s2_valid;
    reg [`DATA_WIDTH-1:0] s2_src_data;  // Source data read

    // Stage 3: WRITEBACK -> Write to destination
    reg                   s3_we;
    reg [`ADDR_WIDTH-1:0] s3_addr;
    reg [`DATA_WIDTH-1:0] s3_data;
    reg                   s3_is_jmp;
    reg [`ADDR_WIDTH-1:0] s3_jmp_target;

    //=========================================================================
    // Program Counter (PC) - Single-bit memory (D flip-flops)
    // Updated in WRITEBACK stage
    //=========================================================================

    reg [`ADDR_WIDTH-1:0] pc_reg;
    reg [`ADDR_WIDTH-1:0] pc_next;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pc_reg <= `ADDR_PROG_START;  // Start at user program
        end else begin
            pc_reg <= pc_next;
        end
    end

    //=========================================================================
    // Instruction Decode (Pure combinational)
    //=========================================================================

    wire [1:0]              s1_opcode   = s1_ir[31:30];
    wire [`ADDR_WIDTH-1:0]  s1_src_addr = s1_ir[29:15];
    wire [`ADDR_WIDTH-1:0]  s1_dst_addr = s1_ir[14:0];
    wire [1:0]              s2_opcode   = s2_ir[31:30];
    wire [`ADDR_WIDTH-1:0]  s2_src_addr = s2_ir[29:15];
    wire [`ADDR_WIDTH-1:0]  s2_dst_addr = s2_ir[14:0];

    wire s1_is_mov = (s1_opcode == `OPCODE_MOV);
    wire s2_is_mov = (s2_opcode == `OPCODE_MOV);
    wire s2_is_jmp = (s2_opcode == `OPCODE_JMP);

    //=========================================================================
    // Address classification (Pure combinational)
    //=========================================================================

    // Source address classification
    wire src_is_mem  = (s1_src_addr >= `ADDR_PROG_START) && (s1_src_addr <= `ADDR_DATA_END);
    wire src_is_bios = (s1_src_addr >= `ADDR_BIOS_START) && (s1_src_addr <= `ADDR_BIOS_END);
    wire src_is_mmio = (s1_src_addr >= `ADDR_MMIO_START) && (s1_src_addr <= `ADDR_MMIO_END);
    wire src_is_sys  = (s1_src_addr >= `ADDR_SYS_START)  && (s1_src_addr <= `ADDR_SYS_END);
    wire src_is_mem_or_bios = src_is_mem || src_is_bios;

    // Destination address classification
    wire dst_is_mem  = (s2_dst_addr >= `ADDR_PROG_START) && (s2_dst_addr <= `ADDR_DATA_END);
    wire dst_is_mmio = (s2_dst_addr >= `ADDR_MMIO_START) && (s2_dst_addr <= `ADDR_MMIO_END);
    wire dst_is_sys  = (s2_dst_addr >= `ADDR_SYS_START)  && (s2_dst_addr <= `ADDR_SYS_END);

    //=========================================================================
    // System register read (Pure combinational)
    //=========================================================================

    reg [`DATA_WIDTH-1:0] sys_reg_data;
    always @(*) begin
        case (s1_src_addr)
            `ADDR_SYS_ONE:   sys_reg_data = 32'd1;
            `ADDR_SYS_ZERO:  sys_reg_data = 32'd0;
            `ADDR_SYS_PC:    sys_reg_data = {17'd0, pc_reg};
            `ADDR_SYS_SP:    sys_reg_data = 32'd0;  // TODO: implement SP
            `ADDR_SYS_BP:    sys_reg_data = 32'd0;  // TODO: implement BP
            default:         sys_reg_data = 32'd0;
        endcase
    end

    //=========================================================================
    // Pipeline Stage 1: FETCH
    // Fetch instruction from memory at PC
    // Single-cycle: Address -> Memory -> IR latch
    //=========================================================================

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            s1_ir    <= 32'd0;
            s1_pc    <= 15'd0;
            s1_valid <= 1'b0;
        end else begin
            // Fetch instruction from memory
            mem_addr <= pc_reg;
            mem_we   <= 1'b0;  // Read

            // Latch fetched instruction (single-bit memory = D flip-flops)
            s1_ir    <= mem_rd_data;
            s1_pc    <= pc_reg;
            s1_valid <= 1'b1;

            // Default: increment PC (may be overridden by JMP in stage 3)
            pc_next  <= pc_reg + 15'd1;
        end
    end

    //=========================================================================
    // Pipeline Stage 2: EXECUTE
    // Decode instruction, read source data
    // For MOV: Read source data from memory/MMIO/system
    // For JMP: Read condition value
    //=========================================================================

    // Source data selection (combinational for MMIO/sys, registered for memory)
    reg [`DATA_WIDTH-1:0] src_data_mux;

    always @(*) begin
        // Setup read address for next cycle
        if (src_is_mem_or_bios) begin
            mem_addr = s1_src_addr;
            mem_we   = 1'b0;
            mmio_addr = 15'd0;
        end else if (src_is_mmio) begin
            mem_addr  = 15'd0;
            mem_we    = 1'b0;
            mmio_addr = s1_src_addr;
        end else begin
            mem_addr  = 15'd0;
            mem_we    = 1'b0;
            mmio_addr = 15'd0;
        end

        // Select source data
        if (src_is_sys) begin
            src_data_mux = sys_reg_data;
        end else if (src_is_mmio) begin
            src_data_mux = mmio_rd_data;
        end else begin
            src_data_mux = mem_rd_data;
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            s2_ir       <= 32'd0;
            s2_pc       <= 15'd0;
            s2_valid    <= 1'b0;
            s2_src_data <= 32'd0;
        end else begin
            s2_ir       <= s1_ir;
            s2_pc       <= s1_pc;
            s2_valid    <= s1_valid;
            s2_src_data <= src_data_mux;
        end
    end

    //=========================================================================
    // Pipeline Stage 3: WRITEBACK
    // Write result to destination
    // For MOV: Write src_data to dst_addr
    // For JMP: If condition is zero, update PC
    //=========================================================================

    // JMP condition evaluation
    wire jmp_condition = (s2_src_data == 32'd0);
    wire do_jmp = s2_is_jmp && jmp_condition;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            s3_we         <= 1'b0;
            s3_addr       <= 15'd0;
            s3_data       <= 32'd0;
            s3_is_jmp     <= 1'b0;
            s3_jmp_target <= 15'd0;
        end else begin
            s3_we         <= 1'b0;
            s3_is_jmp     <= s2_is_jmp;
            s3_jmp_target <= s2_dst_addr;  // For JMP, dst is target address

            if (s2_valid) begin
                if (s2_is_mov) begin
                    // MOV: Write src_data to dst_addr
                    s3_we   <= 1'b1;
                    s3_addr <= s2_dst_addr;
                    s3_data <= s2_src_data;

                    // Setup write for next cycle
                    if (dst_is_mem) begin
                        mem_addr    <= s2_dst_addr;
                        mem_we      <= 1'b1;
                        mem_wr_data <= s2_src_data;
                        mmio_we     <= 1'b0;
                    end else if (dst_is_mmio) begin
                        mem_addr     <= 15'd0;
                        mem_we       <= 1'b0;
                        mmio_addr    <= s2_dst_addr;
                        mmio_we      <= 1'b1;
                        mmio_wr_data <= s2_src_data;
                    end else if (dst_is_sys) begin
                        // Special handling for PC write
                        if (s2_dst_addr == `ADDR_SYS_PC) begin
                            pc_next <= s2_src_data[14:0];
                        end
                        mem_we  <= 1'b0;
                        mmio_we <= 1'b0;
                    end
                end else if (s2_is_jmp) begin
                    // JMP: If condition is zero, jump to target
                    if (do_jmp) begin
                        pc_next <= s2_dst_addr;
                    end
                    s3_we <= 1'b0;
                end
            end
        end
    end

    //=========================================================================
    // Debug outputs
    //=========================================================================

    assign pc_debug    = {17'd0, pc_reg};
    assign ir_debug    = s1_ir;
    assign state_debug = {s3_is_jmp, s2_is_mov, s1_valid};

endmodule

module zis_core (
    input                   clk,
    input                   rst_n,
    output reg [`ADDR_WIDTH-1:0] mem_addr,
    output reg              mem_we,
    output reg [`DATA_WIDTH-1:0] mem_wr_data,
    input      [`DATA_WIDTH-1:0] mem_rd_data,
    output reg [`ADDR_WIDTH-1:0] mmio_addr,
    output reg              mmio_we,
    output reg [`DATA_WIDTH-1:0] mmio_wr_data,
    input      [`DATA_WIDTH-1:0] mmio_rd_data,
    input                   mmio_rd_valid,
    output     [`DATA_WIDTH-1:0] pc_debug,
    output     [`DATA_WIDTH-1:0] ir_debug,
    output     [2:0]             state_debug
);
    localparam FETCH = 3'd0;
    localparam READ  = 3'd1;
    localparam EXEC  = 3'd2;
    reg [2:0] state;
    reg [`ADDR_WIDTH-1:0] pc_reg;
    reg [`DATA_WIDTH-1:0] ir_reg;
    reg [`DATA_WIDTH-1:0] src_data_reg;

    wire [1:0] opcode = ir_reg[31:30];
    wire [`ADDR_WIDTH-1:0] src_addr = ir_reg[29:15];
    wire [`ADDR_WIDTH-1:0] dst_addr = ir_reg[14:0];
    wire is_mov = opcode == `OPCODE_MOV;
    wire is_jmp = opcode == `OPCODE_JMP;
    wire src_is_mem = (src_addr >= `ADDR_PROG_START) && (src_addr <= `ADDR_DATA_END);
    wire src_is_bios = (src_addr >= `ADDR_BIOS_START) && (src_addr <= `ADDR_BIOS_END);
    wire src_is_mmio = (src_addr >= `ADDR_MMIO_START) && (src_addr <= `ADDR_MMIO_END);
    wire src_is_sys = (src_addr >= `ADDR_SYS_START) && (src_addr <= `ADDR_SYS_END);
    wire dst_is_mem = (dst_addr >= `ADDR_PROG_START) && (dst_addr <= `ADDR_DATA_END);
    wire dst_is_mmio = (dst_addr >= `ADDR_MMIO_START) && (dst_addr <= `ADDR_MMIO_END);

    reg [`DATA_WIDTH-1:0] sys_data;
    always @(*) begin
        case (src_addr)
            `ADDR_SYS_ONE: sys_data = 32'd1;
            `ADDR_SYS_ZERO: sys_data = 32'd0;
            `ADDR_SYS_PC: sys_data = {17'd0, pc_reg};
            default: sys_data = 32'd0;
        endcase
    end

    always @(*) begin
        mem_addr = 15'd0;
        mem_we = 1'b0;
        mem_wr_data = 32'd0;
        mmio_addr = 15'd0;
        mmio_we = 1'b0;
        mmio_wr_data = 32'd0;
        case (state)
            FETCH: mem_addr = pc_reg;
            READ: begin
                if (src_is_mem || src_is_bios) mem_addr = src_addr;
                else if (src_is_mmio) mmio_addr = src_addr;
            end
            EXEC: begin
                if (is_mov && dst_is_mem) begin
                    mem_addr = dst_addr;
                    mem_we = 1'b1;
                    mem_wr_data = src_data_reg;
                end else if (is_mov && dst_is_mmio) begin
                    mmio_addr = dst_addr;
                    mmio_we = 1'b1;
                    mmio_wr_data = src_data_reg;
                end
            end
            default: begin end
        endcase
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= FETCH;
            pc_reg <= `ADDR_PROG_START;
            ir_reg <= 32'd0;
            src_data_reg <= 32'd0;
        end else begin
            case (state)
                FETCH: begin
                    ir_reg <= mem_rd_data;
                    pc_reg <= pc_reg + 15'd1;
                    state <= READ;
                end
                READ: begin
                    if (src_is_sys) src_data_reg <= sys_data;
                    else if (src_is_mmio) src_data_reg <= mmio_rd_data;
                    else if (src_is_mem || src_is_bios) src_data_reg <= mem_rd_data;
                    else src_data_reg <= 32'd0;
                    state <= EXEC;
                end
                EXEC: begin
                    if (is_jmp && (src_data_reg == 32'd0)) pc_reg <= dst_addr;
                    else if (is_mov && (dst_addr == `ADDR_SYS_PC)) pc_reg <= src_data_reg[14:0];
                    state <= FETCH;
                end
                default: state <= FETCH;
            endcase
        end
    end

    assign pc_debug = {17'd0, pc_reg};
    assign ir_debug = ir_reg;
    assign state_debug = state;
endmodule
