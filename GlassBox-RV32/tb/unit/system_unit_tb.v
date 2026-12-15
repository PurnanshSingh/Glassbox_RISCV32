`timescale 1ns / 1ps

module system_unit_tb;

    reg [31:0] instruction;

    wire fence;
    wire ecall;
    wire ebreak;
    wire system_valid;
    wire system_exception;
    wire [3:0] exception_code;

    integer checks;
    integer errors;

    system_unit dut (
        .instruction(instruction),
        .fence(fence),
        .ecall(ecall),
        .ebreak(ebreak),
        .system_valid(system_valid),
        .system_exception(system_exception),
        .exception_code(exception_code)
    );

    task check_system;

        input [255:0] test_name;
        input [31:0] inst;
        input expected_fence;
        input expected_ecall;
        input expected_ebreak;
        input expected_valid;
        input expected_exception;
        input [3:0] expected_code;

        begin

            instruction = inst;

            #10;

            checks = checks + 1;

            if ((fence !== expected_fence) ||
                (ecall !== expected_ecall) ||
                (ebreak !== expected_ebreak) ||
                (system_valid !== expected_valid) ||
                (system_exception !== expected_exception) ||
                (exception_code !== expected_code)) begin

                errors = errors + 1;

                $display("FAIL: %0s", test_name);
                $display("Instruction = %h", instruction);

                $display("Fence = %b", fence);
                $display("ECALL = %b", ecall);
                $display("EBREAK = %b", ebreak);
                $display("Valid = %b", system_valid);
                $display("Exception = %b", system_exception);
                $display("Code = %b", exception_code);

            end

            else begin

                $display("PASS: %0s Instruction=%h Code=%b",
                         test_name, instruction,
                         exception_code);

            end

        end

    endtask

    initial begin

        checks = 0;
        errors = 0;
        instruction = 32'd0;

        check_system("FENCE",
                     32'h0FF0000F,
                     1, 0, 0, 1, 0, 4'b0000);

        check_system("FENCE ZERO",
                     32'h0000000F,
                     1, 0, 0, 1, 0, 4'b0000);

        check_system("ECALL",
                     32'h00000073,
                     0, 1, 0, 1, 1, 4'b1010);

        check_system("EBREAK",
                     32'h00100073,
                     0, 0, 1, 1, 1, 4'b1011);

        check_system("ADD",
                     32'h002082B3,
                     0, 0, 0, 0, 0, 4'b0000);

        check_system("ADDI",
                     32'h00500093,
                     0, 0, 0, 0, 0, 4'b0000);

        check_system("LOAD",
                     32'h0000A283,
                     0, 0, 0, 0, 0, 4'b0000);

        check_system("STORE",
                     32'h0050A023,
                     0, 0, 0, 0, 0, 4'b0000);

        check_system("UNSUPPORTED SYSTEM",
                     32'h00200073,
                     0, 0, 0, 0, 0, 4'b0000);

        check_system("UNSUPPORTED FENCE I",
                     32'h0000100F,
                     0, 0, 0, 0, 0, 4'b0000);

        check_system("INVALID ECALL RD",
                     32'h000000F3,
                     0, 0, 0, 0, 0, 4'b0000);

        check_system("INVALID INSTRUCTION",
                     32'hFFFFFFFF,
                     0, 0, 0, 0, 0, 4'b0000);

        $display("================================");
        $display("TOTAL TESTS : %0d", checks);
        $display("PASSED      : %0d", checks - errors);
        $display("FAILED      : %0d", errors);
        $display("================================");

        if (errors == 0)
            $display("ALL SYSTEM UNIT TESTS PASSED");
        else
            $display("SYSTEM UNIT VERIFICATION FAILED");

        $finish;

    end

endmodule