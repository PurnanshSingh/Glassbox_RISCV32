`timescale 1ns / 1ps

module alu32_tb;

    reg  [31:0] A;
    reg  [31:0] B;
    reg  [3:0]  opcode;
    wire [31:0] result;
    wire        zero;

    integer tests_passed;

    alu32 dut (
        .A(A),
        .B(B),
        .opcode(opcode),
        .result(result),
        .zero(zero)
    );

    task check_alu;
        input [3:0]  op;
        input [31:0] a;
        input [31:0] b;
        input [31:0] expected;
        begin
            opcode = op;
            A      = a;
            B      = b;

            #1;
            tests_passed = tests_passed + 1;

            if ((result !== expected) ||
                (zero !== (expected == 32'b0))) begin
                $display("FAIL: opcode=%b A=%h B=%h", op, a, b);
                $display("Expected result=%h zero=%b",
                         expected, (expected == 32'b0));
                $display("Got      result=%h zero=%b", result, zero);
                $finish;
            end
            else begin
                $display("PASS: opcode=%b A=%h B=%h result=%h zero=%b",
                         op, a, b, result, zero);
            end
        end
    endtask

    initial begin
        tests_passed = 0;
        A = 0;
        B = 0;
        opcode = 0;

        check_alu(4'b0000, 32'd7,        32'd5,        32'd12);
        check_alu(4'b0000, 32'hFFFFFFFF, 32'd1,        32'h00000000);

        check_alu(4'b0001, 32'd9,        32'd4,        32'd5);
        check_alu(4'b0001, 32'd5,        32'd5,        32'd0);

        check_alu(4'b0010, 32'hF0F0F0F0, 32'h0FF00FF0, 32'h00F000F0);
        check_alu(4'b0011, 32'hF0000000, 32'h0000000F, 32'hF000000F);
        check_alu(4'b0100, 32'hAAAA5555, 32'hFFFF0000, 32'h55555555);

        check_alu(4'b0101, 32'h00000001, 32'd4,        32'h00000010);
        check_alu(4'b0101, 32'h00000001, 32'd32,       32'h00000001);
        check_alu(4'b0110, 32'h80000000, 32'd4,        32'h08000000);
        check_alu(4'b0111, 32'h80000000, 32'd4,        32'hF8000000);

        check_alu(4'b1000, 32'hFFFFFFFF, 32'd1,        32'd1);
        check_alu(4'b1001, 32'hFFFFFFFF, 32'd1,        32'd0);

        check_alu(4'b1010, 32'h12345678, 32'hCAFEBABE, 32'hCAFEBABE);
        check_alu(4'b1111, 32'h12345678, 32'hCAFEBABE, 32'h00000000);

        $display("All %0d ALU tests passed.", tests_passed);
        $finish;
    end

endmodule