`timescale 1ns / 1ps

module system_unit (
    input wire [31:0] instruction,

    output reg fence,
    output reg ecall,
    output reg ebreak,
    output reg system_valid,
    output reg system_exception,
    output reg [3:0] exception_code
);

    localparam NO_EXCEPTION = 4'b0000;
    localparam ECALL_CODE   = 4'b1010;
    localparam EBREAK_CODE  = 4'b1011;

    wire [6:0] opcode;
    wire [2:0] funct3;

    assign opcode = instruction[6:0];
    assign funct3 = instruction[14:12];

    always @(*) begin

        fence = 1'b0;
        ecall = 1'b0;
        ebreak = 1'b0;
        system_valid = 1'b0;
        system_exception = 1'b0;
        exception_code = NO_EXCEPTION;

        case (opcode)

            7'b0001111: begin

                if (funct3 == 3'b000) begin
                    fence = 1'b1;
                    system_valid = 1'b1;
                end

            end

            7'b1110011: begin

                case (instruction)

                    32'h00000073: begin
                        ecall = 1'b1;
                        system_valid = 1'b1;
                        system_exception = 1'b1;
                        exception_code = ECALL_CODE;
                    end

                    32'h00100073: begin
                        ebreak = 1'b1;
                        system_valid = 1'b1;
                        system_exception = 1'b1;
                        exception_code = EBREAK_CODE;
                    end

                    default: begin
                        system_valid = 1'b0;
                    end

                endcase

            end

            default: begin
                system_valid = 1'b0;
            end

        endcase

    end

endmodule