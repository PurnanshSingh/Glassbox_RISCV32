`timescale 1ns / 1ps

module integrity_history_tb;

    reg clk;
    reg rst;
    reg enable;
    reg epoch_end;

    reg [4:0] rs1;
    reg [4:0] rs2;
    reg [4:0] rd;

    reg rs1_used;
    reg rs2_used;

    reg rs1_error;
    reg rs2_error;

    reg rd_write;

    wire [2:0] rs1_history;
    wire [2:0] rs2_history;

    wire rs1_metadata_error;
    wire rs2_metadata_error;

    localparam UNKNOWN  = 3'b000;
    localparam PREVIOUS = 3'b011;
    localparam CURRENT  = 3'b101;

    integer checks;
    integer errors;
    integer i;
    integer j;

    reg [2:0] original_state;
    reg [2:0] corrupted_state;

    integrity_history dut (
        .clk(clk),
        .rst(rst),
        .enable(enable),
        .epoch_end(epoch_end),
        .rs1(rs1),
        .rs2(rs2),
        .rd(rd),
        .rs1_used(rs1_used),
        .rs2_used(rs2_used),
        .rs1_error(rs1_error),
        .rs2_error(rs2_error),
        .rd_write(rd_write),
        .rs1_history(rs1_history),
        .rs2_history(rs2_history),
        .rs1_metadata_error(rs1_metadata_error),
        .rs2_metadata_error(rs2_metadata_error)
    );

    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    task tick;
        begin
            @(posedge clk);
            #1;
        end
    endtask

    task clear_inputs;
        begin
            enable = 1;
            epoch_end = 0;
            rs1 = 0;
            rs2 = 0;
            rd = 0;
            rs1_used = 0;
            rs2_used = 0;
            rs1_error = 0;
            rs2_error = 0;
            rd_write = 0;
        end
    endtask

    task reset_dut;
        begin
            clear_inputs;
            rst = 1;
            tick;
            rst = 0;
        end
    endtask

    task check_outputs;

        input [2:0] expected_rs1;
        input [2:0] expected_rs2;
        input expected_error1;
        input expected_error2;

        begin

            #1;

            checks = checks + 1;

            if ((rs1_history !== expected_rs1) ||
                (rs2_history !== expected_rs2) ||
                (rs1_metadata_error !== expected_error1) ||
                (rs2_metadata_error !== expected_error2)) begin

                errors = errors + 1;

                $display("FAIL check %0d at time %0t",
                         checks, $time);

                $display("RS1 x%0d actual=%b expected=%b",
                         rs1, rs1_history, expected_rs1);

                $display("RS2 x%0d actual=%b expected=%b",
                         rs2, rs2_history, expected_rs2);

                $display("Metadata error 1 actual=%b expected=%b",
                         rs1_metadata_error, expected_error1);

                $display("Metadata error 2 actual=%b expected=%b",
                         rs2_metadata_error, expected_error2);

            end
            else begin

                $display("PASS check %0d RS1=%b RS2=%b ERR1=%b ERR2=%b",
                         checks, rs1_history, rs2_history,
                         rs1_metadata_error, rs2_metadata_error);

            end

        end

    endtask

    initial begin

        checks = 0;
        errors = 0;
        rst = 0;

        clear_inputs;

        $display("========================================");
        $display("INTEGRITY HISTORY VERIFICATION");
        $display("========================================");

        $display("TEST 1: RESET ALL REGISTERS");

        reset_dut;

        for (i = 0; i < 32; i = i + 1) begin

            rs1 = i[4:0];
            rs2 = 31 - i;

            tick;

            check_outputs(UNKNOWN, UNKNOWN, 0, 0);

        end

        $display("TEST 2: VALID RS1 READ");

        reset_dut;

        rs1 = 5;
        rs2 = 6;
        rs1_used = 1;

        tick;

        check_outputs(CURRENT, UNKNOWN, 0, 0);

        $display("TEST 3: VALID RS2 READ");

        rs1_used = 0;
        rs2_used = 1;

        tick;

        check_outputs(CURRENT, CURRENT, 0, 0);

        $display("TEST 4: REGISTER WRITE VALIDATION");

        reset_dut;

        rd = 10;
        rd_write = 1;

        tick;

        rd_write = 0;
        rs1 = 10;
        rs2 = 11;

        check_outputs(CURRENT, UNKNOWN, 0, 0);

        $display("TEST 5: SIMULTANEOUS READ AND WRITE");

        reset_dut;

        rs1 = 1;
        rs2 = 2;
        rd = 3;

        rs1_used = 1;
        rs2_used = 1;
        rd_write = 1;

        tick;

        check_outputs(CURRENT, CURRENT, 0, 0);

        clear_inputs;

        rs1 = 3;
        rs2 = 4;

        check_outputs(CURRENT, UNKNOWN, 0, 0);

        $display("TEST 6: X0 PROTECTION");

        reset_dut;

        rs1 = 0;
        rs2 = 0;
        rd = 0;

        rs1_used = 1;
        rs2_used = 1;
        rd_write = 1;

        tick;

        check_outputs(UNKNOWN, UNKNOWN, 0, 0);

        $display("TEST 7: RS1 PARITY FAILURE");

        reset_dut;

        rs1 = 5;
        rs2 = 6;

        rs1_used = 1;
        rs2_used = 1;

        rs1_error = 1;
        rs2_error = 0;

        tick;

        check_outputs(UNKNOWN, CURRENT, 0, 0);

        $display("TEST 8: RS2 PARITY FAILURE");

        reset_dut;

        rs1 = 7;
        rs2 = 8;

        rs1_used = 1;
        rs2_used = 1;

        rs1_error = 0;
        rs2_error = 1;

        tick;

        check_outputs(CURRENT, UNKNOWN, 0, 0);

        $display("TEST 9: BOTH PARITY CHECKS FAIL");

        reset_dut;

        rs1 = 9;
        rs2 = 10;

        rs1_used = 1;
        rs2_used = 1;

        rs1_error = 1;
        rs2_error = 1;

        tick;

        check_outputs(UNKNOWN, UNKNOWN, 0, 0);

        $display("TEST 10: UNUSED REGISTERS");

        reset_dut;

        rs1 = 11;
        rs2 = 12;
        rd = 13;

        tick;

        check_outputs(UNKNOWN, UNKNOWN, 0, 0);

        rs1 = 13;

        check_outputs(UNKNOWN, UNKNOWN, 0, 0);

        $display("TEST 11: CURRENT TO PREVIOUS");

        reset_dut;

        rs1 = 5;
        rs2 = 6;

        rs1_used = 1;
        rs2_used = 1;

        tick;

        check_outputs(CURRENT, CURRENT, 0, 0);

        rs1_used = 0;
        rs2_used = 0;
        epoch_end = 1;

        tick;

        check_outputs(PREVIOUS, PREVIOUS, 0, 0);

        $display("TEST 12: PREVIOUS TO UNKNOWN");

        tick;

        check_outputs(UNKNOWN, UNKNOWN, 0, 0);

        $display("TEST 13: UNKNOWN RETENTION");

        tick;

        check_outputs(UNKNOWN, UNKNOWN, 0, 0);

        $display("TEST 14: REVALIDATION");

        reset_dut;

        rs1 = 15;
        rs2 = 16;

        rs1_used = 1;
        rs2_used = 1;

        tick;

        rs1_used = 0;
        rs2_used = 0;
        epoch_end = 1;

        tick;

        check_outputs(PREVIOUS, PREVIOUS, 0, 0);

        epoch_end = 0;
        rs1_used = 1;

        tick;

        check_outputs(CURRENT, PREVIOUS, 0, 0);

        $display("TEST 15: READ AT EPOCH BOUNDARY");

        reset_dut;

        rs1 = 17;
        rs2 = 18;

        rs1_used = 1;
        rs2_used = 1;
        epoch_end = 1;

        tick;

        check_outputs(PREVIOUS, PREVIOUS, 0, 0);

        $display("TEST 16: WRITE AT EPOCH BOUNDARY");

        reset_dut;

        rd = 20;
        rd_write = 1;
        epoch_end = 1;

        tick;

        clear_inputs;

        rs1 = 20;
        rs2 = 21;

        check_outputs(PREVIOUS, UNKNOWN, 0, 0);

        $display("TEST 17: PARITY FAILURE HISTORY RETENTION");

        reset_dut;

        rs1 = 5;
        rs2 = 6;
        rs1_used = 1;

        tick;

        rs1_used = 0;
        epoch_end = 1;

        tick;

        check_outputs(PREVIOUS, UNKNOWN, 0, 0);

        epoch_end = 0;
        rs1_used = 1;
        rs1_error = 1;

        tick;

        check_outputs(PREVIOUS, UNKNOWN, 0, 0);

        $display("TEST 18: DISABLE AND FREEZE");

        reset_dut;

        rs1 = 5;
        rs2 = 6;
        rs1_used = 1;

        tick;

        enable = 0;
        epoch_end = 1;
        rs2_used = 1;
        rd = 7;
        rd_write = 1;

        repeat (5)
            tick;

        check_outputs(CURRENT, UNKNOWN, 0, 0);

        rs2 = 7;

        check_outputs(CURRENT, UNKNOWN, 0, 0);

        $display("TEST 19: RESUME OPERATION");

        enable = 1;
        epoch_end = 0;

        tick;

        check_outputs(CURRENT, CURRENT, 0, 0);

        $display("TEST 20: SAME REGISTER MULTIPLE ACCESSES");

        reset_dut;

        rs1 = 22;
        rs2 = 22;
        rd = 22;

        rs1_used = 1;
        rs2_used = 1;
        rd_write = 1;

        tick;

        check_outputs(CURRENT, CURRENT, 0, 0);

        $display("TEST 21: ALL WRITABLE REGISTERS");

        reset_dut;

        for (i = 1; i < 32; i = i + 1) begin

            rd = i[4:0];
            rd_write = 1;

            tick;

            rs1 = i[4:0];
            rs2 = 0;

            check_outputs(CURRENT, UNKNOWN, 0, 0);

        end

        $display("TEST 22: GLOBAL HISTORY AGING");

        clear_inputs;

        epoch_end = 1;

        tick;

        epoch_end = 0;

        for (i = 1; i < 32; i = i + 1) begin

            rs1 = i[4:0];
            rs2 = 0;

            tick;

            check_outputs(PREVIOUS, UNKNOWN, 0, 0);

        end

        epoch_end = 1;

        tick;

        epoch_end = 0;

        for (i = 1; i < 32; i = i + 1) begin

            rs1 = i[4:0];
            rs2 = 0;

            tick;

            check_outputs(UNKNOWN, UNKNOWN, 0, 0);

        end

        $display("TEST 23: SINGLE BIT METADATA FAULT INJECTION");

        for (i = 0; i < 3; i = i + 1) begin

            case (i)
                0: original_state = UNKNOWN;
                1: original_state = PREVIOUS;
                2: original_state = CURRENT;
                default: original_state = UNKNOWN;
            endcase

            for (j = 0; j < 3; j = j + 1) begin

                reset_dut;

                rs1 = 5;
                rs2 = 6;

                corrupted_state =
                    original_state ^ (3'b001 << j);

                @(negedge clk);

                dut.history[5] = corrupted_state;

                check_outputs(corrupted_state, UNKNOWN, 1, 0);

            end

        end

        $display("TEST 24: RS2 METADATA CORRUPTION");

        reset_dut;

        rs1 = 5;
        rs2 = 6;

        @(negedge clk);

        dut.history[6] = 3'b110;

        check_outputs(UNKNOWN, 3'b110, 0, 1);

        $display("TEST 25: SIMULTANEOUS METADATA CORRUPTION");

        reset_dut;

        rs1 = 5;
        rs2 = 6;

        @(negedge clk);

        dut.history[5] = 3'b111;
        dut.history[6] = 3'b001;

        check_outputs(3'b111, 3'b001, 1, 1);

        $display("TEST 26: CORRUPTED METADATA RETENTION");

        rs1_used = 1;
        rs2_used = 1;
        rd = 5;
        rd_write = 1;

        tick;

        check_outputs(3'b111, 3'b001, 1, 1);

        epoch_end = 1;

        tick;

        check_outputs(3'b111, 3'b001, 1, 1);

        $display("TEST 27: RESET AFTER METADATA CORRUPTION");

        rst = 1;

        tick;

        check_outputs(UNKNOWN, UNKNOWN, 0, 0);

        $display("TEST 28: RESET PRIORITY OVER DISABLE");

        rst = 0;
        enable = 1;
        epoch_end = 0;

        tick;

        check_outputs(CURRENT, CURRENT, 0, 0);

        enable = 0;
        rst = 1;

        tick;

        check_outputs(UNKNOWN, UNKNOWN, 0, 0);

        $display("========================================");

        if (errors == 0) begin

            $display("ALL INTEGRITY HISTORY TESTS PASSED");
            $display("TOTAL CHECKS: %0d", checks);
            $display("RESET VERIFIED");
            $display("REGISTER VALIDATION VERIFIED");
            $display("PARITY FAILURE HANDLING VERIFIED");
            $display("EPOCH TRANSITIONS VERIFIED");
            $display("HISTORY RETENTION VERIFIED");
            $display("X0 PROTECTION VERIFIED");
            $display("METADATA FAULT DETECTION VERIFIED");
            $display("SINGLE BIT FAULT INJECTION VERIFIED");
            $display("CORRUPTION RETENTION VERIFIED");

        end
        else begin

            $display("FAILED: %0d OF %0d CHECKS FAILED",
                     errors, checks);

        end

        $display("========================================");

        $finish;

    end

endmodule