`timescale 1ns / 1ps

module datapath_mux (
    input wire [31:0] rs1_data,
    input wire [31:0] rs2_data,
    input wire [31:0] immediate,
    input wire [31:0] pc,
    input wire [31:0] pc_plus4,
    input wire [31:0] alu_result,
    input wire [31:0] memory_data,

    input wire alu_a_pc,
    input wire alu_b_imm,
    input wire wb_mem,
    input wire wb_pc4,

    output wire [31:0] alu_a,
    output wire [31:0] alu_b,
    output reg [31:0] writeback_data
);

    assign alu_a = alu_a_pc ? pc : rs1_data;

    assign alu_b = alu_b_imm ? immediate : rs2_data;

    always @(*) begin

        case ({wb_pc4, wb_mem})

            2'b00: writeback_data = alu_result;

            2'b01: writeback_data = memory_data;

            2'b10: writeback_data = pc_plus4;

            default: writeback_data = 32'b0;

        endcase

    end

endmodule