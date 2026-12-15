`timescale 1ns / 1ps

module control_unit (
    input wire [6:0] opcode,
    input wire [2:0] funct3,
    input wire [6:0] funct7,

    output reg [3:0] alu_op,
    output reg alu_a_pc,
    output reg alu_b_imm,
    output reg rd_write,
    output reg rs1_used,
    output reg rs2_used,
    output reg illegal_instruction,

    output reg mem_read,
    output reg mem_write,
    output reg [1:0] mem_size,
    output reg load_unsigned,
    output reg wb_mem,

    output reg branch,
    output reg jump,
    output reg jalr,
    output reg wb_pc4
);

    localparam ALU_ADD    = 4'b0000;
    localparam ALU_SUB    = 4'b0001;
    localparam ALU_AND    = 4'b0010;
    localparam ALU_OR     = 4'b0011;
    localparam ALU_XOR    = 4'b0100;
    localparam ALU_SLL    = 4'b0101;
    localparam ALU_SRL    = 4'b0110;
    localparam ALU_SRA    = 4'b0111;
    localparam ALU_SLT    = 4'b1000;
    localparam ALU_SLTU   = 4'b1001;
    localparam ALU_PASS_B = 4'b1010;

    always @(*) begin

        alu_op = ALU_ADD;
        alu_a_pc = 1'b0;
        alu_b_imm = 1'b0;
        rd_write = 1'b0;
        rs1_used = 1'b0;
        rs2_used = 1'b0;
        illegal_instruction = 1'b1;

        mem_read = 1'b0;
        mem_write = 1'b0;
        mem_size = 2'b00;
        load_unsigned = 1'b0;
        wb_mem = 1'b0;

        branch = 1'b0;
        jump = 1'b0;
        jalr = 1'b0;
        wb_pc4 = 1'b0;

        case (opcode)

            7'b0110011: begin
                rd_write = 1'b1;
                rs1_used = 1'b1;
                rs2_used = 1'b1;
                illegal_instruction = 1'b0;

                case ({funct7, funct3})

                    10'b0000000_000: alu_op = ALU_ADD;
                    10'b0100000_000: alu_op = ALU_SUB;
                    10'b0000000_111: alu_op = ALU_AND;
                    10'b0000000_110: alu_op = ALU_OR;
                    10'b0000000_100: alu_op = ALU_XOR;
                    10'b0000000_001: alu_op = ALU_SLL;
                    10'b0000000_101: alu_op = ALU_SRL;
                    10'b0100000_101: alu_op = ALU_SRA;
                    10'b0000000_010: alu_op = ALU_SLT;
                    10'b0000000_011: alu_op = ALU_SLTU;

                    default: illegal_instruction = 1'b1;

                endcase
            end

            7'b0010011: begin
                alu_b_imm = 1'b1;
                rd_write = 1'b1;
                rs1_used = 1'b1;
                illegal_instruction = 1'b0;

                case (funct3)

                    3'b000: alu_op = ALU_ADD;
                    3'b111: alu_op = ALU_AND;
                    3'b110: alu_op = ALU_OR;
                    3'b100: alu_op = ALU_XOR;
                    3'b010: alu_op = ALU_SLT;
                    3'b011: alu_op = ALU_SLTU;

                    3'b001: begin
                        if (funct7 == 7'b0000000)
                            alu_op = ALU_SLL;
                        else
                            illegal_instruction = 1'b1;
                    end

                    3'b101: begin
                        case (funct7)
                            7'b0000000: alu_op = ALU_SRL;
                            7'b0100000: alu_op = ALU_SRA;
                            default: illegal_instruction = 1'b1;
                        endcase
                    end

                    default: illegal_instruction = 1'b1;

                endcase
            end

            7'b0110111: begin
                alu_op = ALU_PASS_B;
                alu_b_imm = 1'b1;
                rd_write = 1'b1;
                illegal_instruction = 1'b0;
            end

            7'b0010111: begin
                alu_op = ALU_ADD;
                alu_a_pc = 1'b1;
                alu_b_imm = 1'b1;
                rd_write = 1'b1;
                illegal_instruction = 1'b0;
            end

            7'b0000011: begin
                alu_op = ALU_ADD;
                alu_b_imm = 1'b1;
                rd_write = 1'b1;
                rs1_used = 1'b1;
                mem_read = 1'b1;
                wb_mem = 1'b1;
                illegal_instruction = 1'b0;

                case (funct3)

                    3'b000: begin
                        mem_size = 2'b00;
                        load_unsigned = 1'b0;
                    end

                    3'b001: begin
                        mem_size = 2'b01;
                        load_unsigned = 1'b0;
                    end

                    3'b010: begin
                        mem_size = 2'b10;
                        load_unsigned = 1'b0;
                    end

                    3'b100: begin
                        mem_size = 2'b00;
                        load_unsigned = 1'b1;
                    end

                    3'b101: begin
                        mem_size = 2'b01;
                        load_unsigned = 1'b1;
                    end

                    default: illegal_instruction = 1'b1;

                endcase
            end

            7'b0100011: begin
                alu_op = ALU_ADD;
                alu_b_imm = 1'b1;
                rs1_used = 1'b1;
                rs2_used = 1'b1;
                mem_write = 1'b1;
                illegal_instruction = 1'b0;

                case (funct3)

                    3'b000: mem_size = 2'b00;
                    3'b001: mem_size = 2'b01;
                    3'b010: mem_size = 2'b10;

                    default: illegal_instruction = 1'b1;

                endcase
            end

            7'b1100011: begin
                alu_op = ALU_ADD;
                alu_a_pc = 1'b1;
                alu_b_imm = 1'b1;
                rs1_used = 1'b1;
                rs2_used = 1'b1;
                branch = 1'b1;

                case (funct3)

                    3'b000,
                    3'b001,
                    3'b100,
                    3'b101,
                    3'b110,
                    3'b111: illegal_instruction = 1'b0;

                    default: illegal_instruction = 1'b1;

                endcase
            end

            7'b1101111: begin
                alu_op = ALU_ADD;
                alu_a_pc = 1'b1;
                alu_b_imm = 1'b1;
                rd_write = 1'b1;
                jump = 1'b1;
                wb_pc4 = 1'b1;
                illegal_instruction = 1'b0;
            end

            7'b1100111: begin
                if (funct3 == 3'b000) begin
                    alu_op = ALU_ADD;
                    alu_b_imm = 1'b1;
                    rs1_used = 1'b1;
                    rd_write = 1'b1;
                    jump = 1'b1;
                    jalr = 1'b1;
                    wb_pc4 = 1'b1;
                    illegal_instruction = 1'b0;
                end
            end

            default: begin
                illegal_instruction = 1'b1;
            end

        endcase

        if (illegal_instruction) begin
            alu_op = ALU_ADD;
            alu_a_pc = 1'b0;
            alu_b_imm = 1'b0;
            rd_write = 1'b0;
            rs1_used = 1'b0;
            rs2_used = 1'b0;

            mem_read = 1'b0;
            mem_write = 1'b0;
            mem_size = 2'b00;
            load_unsigned = 1'b0;
            wb_mem = 1'b0;

            branch = 1'b0;
            jump = 1'b0;
            jalr = 1'b0;
            wb_pc4 = 1'b0;
        end

    end

endmodule