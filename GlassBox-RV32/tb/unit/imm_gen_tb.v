`timescale 1ns / 1ps

module imm_gen_tb;

    reg [31:0] instruction;
    wire [31:0] immediate;

    integer checks;
    integer errors;

    imm_gen dut (
        .instruction(instruction),
        .immediate(immediate)
    );

    task check_immediate;
        input [31:0] encoded_instruction;
        input [31:0] expected;
        begin
            instruction = encoded_instruction;
            #1;

            checks = checks + 1;

            if (immediate !== expected) begin
                errors = errors + 1;
                $display(
                    "FAIL: instruction=%h immediate=%h expected=%h",
                    instruction, immediate, expected
                );
            end
            else begin
                $display(
                    "PASS: instruction=%h immediate=%h",
                    instruction, immediate
                );
            end
        end
    endtask

    initial begin
        checks = 0;
        errors = 0;
        instruction = 32'd0;

        check_immediate(32'h00C08293, 32'd12);
        check_immediate(32'hFFF08293, 32'hFFFFFFFF);
        check_immediate(32'h80008293, 32'hFFFFF800);
        check_immediate(32'h7FF08293, 32'h000007FF);
        check_immediate(32'hFFC0A283, 32'hFFFFFFFC);
        check_immediate(32'hFFC082E7, 32'hFFFFFFFC);
        check_immediate(32'h0050A623, 32'd12);
        check_immediate(32'hFE50AE23, 32'hFFFFFFFC);
        check_immediate(32'h00208463, 32'd8);
        check_immediate(32'hFE208EE3, 32'hFFFFFFFC);
        check_immediate(32'h123452B7, 32'h12345000);
        check_immediate(32'h80000297, 32'h80000000);
        check_immediate(32'h008000EF, 32'd8);
        check_immediate(32'hFFDFF0EF, 32'hFFFFFFFC);
        check_immediate(32'h002082B3, 32'd0);
        check_immediate(32'h00000000, 32'd0);

        if (errors == 0)
            $display("All %0d immediate-generator checks passed.",
                     checks);
        else
            $display("FAILED: %0d of %0d checks failed.",
                     errors, checks);

        $finish;
    end

endmodule