`timescale 1ns / 1ps

module next_pc_logic (
    input wire [31:0] pc,
    input wire [31:0] alu_result,
    input wire branch_taken,
    input wire jump,
    input wire jalr,

    output reg [31:0] next_pc,
    output reg instruction_misaligned,
    output wire [31:0] pc_plus4
);

    reg [31:0] target_address;

    assign pc_plus4 = pc + 32'd4;

    always @(*) begin

        next_pc = pc_plus4;
        target_address = alu_result;
        instruction_misaligned = 1'b0;

        if (jump && jalr)
            target_address = {alu_result[31:1], 1'b0};

        if (jump || branch_taken) begin

            if (target_address[1:0] != 2'b00) begin
                instruction_misaligned = 1'b1;
                next_pc = pc;
            end

            else begin
                next_pc = target_address;
            end

        end

    end

endmodule