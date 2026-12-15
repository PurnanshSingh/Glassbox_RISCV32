`timescale 1ns / 1ps

module epoch_counter_tb;

    parameter EPOCH_BITS = 3;
    parameter EPOCH_LENGTH = 2**EPOCH_BITS;

    reg clk;
    reg rst;
    reg enable;

    wire [EPOCH_BITS-1:0] phase;
    wire epoch_end;

    integer errors;
    integer checks;
    integer expected_phase;

    reg expected_end;

    epoch_counter #(
        .EPOCH_BITS(EPOCH_BITS)
    ) dut (
        .clk(clk),
        .rst(rst),
        .enable(enable),
        .phase(phase),
        .epoch_end(epoch_end)
    );

    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    task check_outputs;
        begin
            expected_end = enable && !rst &&
                           (expected_phase == EPOCH_LENGTH - 1);

            checks = checks + 1;

            if ((phase !== expected_phase[EPOCH_BITS-1:0]) ||
                (epoch_end !== expected_end)) begin

                errors = errors + 1;

                $display("FAIL check %0d at time %0t", checks, $time);
                $display("Phase: actual=%0d expected=%0d",
                         phase, expected_phase);
                $display("Epoch end: actual=%b expected=%b",
                         epoch_end, expected_end);
            end
            else begin
                $display("PASS check %0d phase=%0d epoch_end=%b",
                         checks, phase, epoch_end);
            end
        end
    endtask

    task run_cycle;
        input reset_value;
        input enable_value;

        begin
            @(negedge clk);

            rst = reset_value;
            enable = enable_value;

            #1;
            check_outputs;

            @(posedge clk);

            if (rst)
                expected_phase = 0;
            else if (enable)
                expected_phase = (expected_phase + 1) % EPOCH_LENGTH;

            #1;
            check_outputs;
        end
    endtask

    initial begin

        rst = 1;
        enable = 0;
        errors = 0;
        checks = 0;
        expected_phase = 0;

        @(posedge clk);
        #1;
        check_outputs;

        $display("TEST 1: RESET VERIFICATION");

        repeat (3)
            run_cycle(1, 0);

        $display("TEST 2: NORMAL COUNTING");

        repeat (EPOCH_LENGTH)
            run_cycle(0, 1);

        $display("TEST 3: MULTIPLE EPOCHS");

        repeat (3 * EPOCH_LENGTH)
            run_cycle(0, 1);

        $display("TEST 4: DISABLE AND HOLD");

        repeat (4)
            run_cycle(0, 1);

        repeat (5)
            run_cycle(0, 0);

        $display("TEST 5: RESUME COUNTING");

        repeat (6)
            run_cycle(0, 1);

        $display("TEST 6: RESET DURING COUNTING");

        run_cycle(1, 1);
        run_cycle(0, 1);
        run_cycle(0, 1);
        run_cycle(1, 0);

        $display("TEST 7: DISABLE AT EPOCH BOUNDARY");

        repeat (EPOCH_LENGTH - 1)
            run_cycle(0, 1);

        repeat (4)
            run_cycle(0, 0);

        $display("TEST 8: RESUME AT EPOCH BOUNDARY");

        run_cycle(0, 1);

        $display("TEST 9: RESET AT EPOCH BOUNDARY");

        repeat (EPOCH_LENGTH - 1)
            run_cycle(0, 1);

        run_cycle(1, 1);

        $display("TEST 10: FINAL CONTINUOUS COUNTING");

        repeat (2 * EPOCH_LENGTH)
            run_cycle(0, 1);

        $display("====================================");

        if (errors == 0) begin
            $display("ALL EPOCH COUNTER TESTS PASSED");
            $display("TOTAL CHECKS: %0d", checks);
            $display("RESET VERIFIED");
            $display("COUNTING VERIFIED");
            $display("ENABLE CONTROL VERIFIED");
            $display("EPOCH WRAPAROUND VERIFIED");
            $display("BOUNDARY CONDITIONS VERIFIED");
        end
        else begin
            $display("FAILED: %0d OF %0d CHECKS FAILED",
                     errors, checks);
        end

        $display("====================================");

        $finish;

    end

endmodule