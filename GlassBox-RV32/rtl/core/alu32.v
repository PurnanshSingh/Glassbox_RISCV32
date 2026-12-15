
`timescale 1ns / 1ps

module alu32 (
    input [31:0] A,
    input [31:0] B,
    input [3:0] opcode,
    output reg [31:0] result,
    output zero
);

    // ALU operation codes
    localparam ADD    = 4'b0000;
    localparam SUB    = 4'b0001;
    localparam AND_OP = 4'b0010;
    localparam OR_OP  = 4'b0011;
    localparam XOR_OP = 4'b0100;
    localparam SLL    = 4'b0101;
    localparam SRL    = 4'b0110;
    localparam SRA    = 4'b0111;
    localparam SLT    = 4'b1000;
    localparam SLTU   = 4'b1001;
    localparam PASS_B = 4'b1010;

    always @(*) begin
        case (opcode)

            ADD:    result = A + B;
            SUB:    result = A - B;

            AND_OP: result = A & B;
            OR_OP:  result = A | B;
            XOR_OP: result = A ^ B;

            SLL:    result = A << B[4:0];
            SRL:    result = A >> B[4:0];
            SRA:    result = $signed(A) >>> B[4:0];

            SLT:    result = ($signed(A) < $signed(B)) ? 32'd1 : 32'd0;
            SLTU:   result = (A < B) ? 32'd1 : 32'd0;

            PASS_B: result = B;

            default: result = 32'b0;

        endcase
    end

    assign zero = (result == 32'b0);

endmodule
