`timescale 1ns / 1ps

module fault_controller (
    input wire clk,
    input wire rst,

    input wire rs1_error,
    input wire rs2_error,
    input wire rs1_used,
    input wire rs2_used,

    input wire illegal_instruction,
    input wire instruction_access_fault,
    input wire instruction_misaligned,

    input wire data_access_fault,
    input wire data_misaligned,
    input wire parity_error,

    input wire rd_write,
    input wire mem_read,
    input wire mem_write,

    output wire fault,
    output wire [3:0] fault_code,

    output wire safe_rd_write,
    output wire mem_read_req,
    output wire mem_write_req,

    output reg fault_latched,
    output reg [3:0] saved_fault_code
);

    localparam NO_FAULT       = 4'b0000;
    localparam INST_ACCESS    = 4'b0001;
    localparam ILLEGAL_INST   = 4'b0010;
    localparam RS1_PARITY     = 4'b0011;
    localparam RS2_PARITY     = 4'b0100;
    localparam INST_MISALIGN  = 4'b0101;
    localparam DATA_MISALIGN  = 4'b0110;
    localparam DATA_ACCESS    = 4'b0111;
    localparam DATA_PARITY    = 4'b1000;
    localparam MEM_CONFLICT   = 4'b1001;

    reg [3:0] current_fault_code;

    wire rs1_fault;
    wire rs2_fault;
    wire memory_conflict;
    wire pre_memory_fault;
    wire current_fault;

    assign rs1_fault = rs1_used && rs1_error;

    assign rs2_fault = rs2_used && rs2_error;

    assign memory_conflict = mem_read && mem_write;

    assign pre_memory_fault =
        instruction_access_fault ||
        illegal_instruction ||
        rs1_fault ||
        rs2_fault ||
        instruction_misaligned ||
        memory_conflict;

    assign mem_read_req =
        mem_read &&
        !pre_memory_fault &&
        !fault_latched &&
        !rst;

    assign mem_write_req =
        mem_write &&
        !pre_memory_fault &&
        !fault_latched &&
        !rst;

    always @(*) begin

        current_fault_code = NO_FAULT;

        if (instruction_access_fault)
            current_fault_code = INST_ACCESS;

        else if (illegal_instruction)
            current_fault_code = ILLEGAL_INST;

        else if (rs1_fault)
            current_fault_code = RS1_PARITY;

        else if (rs2_fault)
            current_fault_code = RS2_PARITY;

        else if (instruction_misaligned)
            current_fault_code = INST_MISALIGN;

        else if (memory_conflict)
            current_fault_code = MEM_CONFLICT;

        else if (data_misaligned)
            current_fault_code = DATA_MISALIGN;

        else if (data_access_fault)
            current_fault_code = DATA_ACCESS;

        else if (parity_error)
            current_fault_code = DATA_PARITY;

    end

    assign current_fault =
        (current_fault_code != NO_FAULT);

    assign fault =
        !rst && (current_fault || fault_latched);

    assign fault_code =
        rst ? NO_FAULT :
        fault_latched ? saved_fault_code :
        current_fault_code;

    assign safe_rd_write =
        rd_write && !fault && !rst;

    always @(posedge clk) begin

        if (rst) begin

            fault_latched <= 1'b0;
            saved_fault_code <= NO_FAULT;

        end

        else if (current_fault && !fault_latched) begin

            fault_latched <= 1'b1;
            saved_fault_code <= current_fault_code;

        end

    end

endmodule