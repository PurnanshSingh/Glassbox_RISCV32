`timescale 1ns / 1ps

module fault_recorder_tb;

    localparam EPOCH_BITS = 3;

    localparam UNKNOWN  = 3'b000;
    localparam PREVIOUS = 3'b011;
    localparam CURRENT  = 3'b101;

    localparam NO_FAULT        = 3'b000;
    localparam EXACT_INTERVAL  = 3'b001;
    localparam COARSE_INTERVAL = 3'b010;
    localparam NO_HISTORY      = 3'b011;
    localparam METADATA_FAULT  = 3'b100;
    localparam INVALID_HISTORY = 3'b101;

    reg clk;
    reg rst;

    reg [31:0] pc;
    reg [31:0] instruction;

    reg [EPOCH_BITS-1:0] phase;

    reg [4:0] rs1;
    reg [4:0] rs2;

    reg rs1_used;
    reg rs2_used;

    reg rs1_error;
    reg rs2_error;

    reg rs1_metadata_error;
    reg rs2_metadata_error;

    reg [2:0] rs1_history;
    reg [2:0] rs2_history;

    reg [EPOCH_BITS:0] rs1_window_cycles;
    reg [EPOCH_BITS:0] rs2_window_cycles;

    reg [2:0] rs1_localization_status;
    reg [2:0] rs2_localization_status;

    reg rs1_window_valid;
    reg rs2_window_valid;

    wire record_valid;

    wire [31:0] fault_pc;
    wire [31:0] fault_instruction;

    wire [EPOCH_BITS-1:0] fault_phase;

    wire [4:0] fault_rs1;
    wire [4:0] fault_rs2;

    wire fault_rs1_error;
    wire fault_rs2_error;

    wire fault_rs1_metadata_error;
    wire fault_rs2_metadata_error;

    wire [2:0] fault_rs1_history;
    wire [2:0] fault_rs2_history;

    wire [EPOCH_BITS:0] fault_rs1_window;
    wire [EPOCH_BITS:0] fault_rs2_window;

    wire [2:0] fault_rs1_status;
    wire [2:0] fault_rs2_status;

    wire fault_rs1_window_valid;
    wire fault_rs2_window_valid;

    wire [17:0] actual_rs1_record;
    wire [17:0] actual_rs2_record;

    wire [103:0] actual_record;

    reg [103:0] expected_record;
    reg [103:0] saved_record;

    integer checks;
    integer errors;
    integer passed;
    integer i;

    fault_recorder #(
        .EPOCH_BITS(EPOCH_BITS)
    ) dut (
        .clk(clk),
        .rst(rst),
        .pc(pc),
        .instruction(instruction),
        .phase(phase),
        .rs1(rs1),
        .rs2(rs2),
        .rs1_used(rs1_used),
        .rs2_used(rs2_used),
        .rs1_error(rs1_error),
        .rs2_error(rs2_error),
        .rs1_metadata_error(rs1_metadata_error),
        .rs2_metadata_error(rs2_metadata_error),
        .rs1_history(rs1_history),
        .rs2_history(rs2_history),
        .rs1_window_cycles(rs1_window_cycles),
        .rs2_window_cycles(rs2_window_cycles),
        .rs1_localization_status(rs1_localization_status),
        .rs2_localization_status(rs2_localization_status),
        .rs1_window_valid(rs1_window_valid),
        .rs2_window_valid(rs2_window_valid),
        .record_valid(record_valid),
        .fault_pc(fault_pc),
        .fault_instruction(fault_instruction),
        .fault_phase(fault_phase),
        .fault_rs1(fault_rs1),
        .fault_rs2(fault_rs2),
        .fault_rs1_error(fault_rs1_error),
        .fault_rs2_error(fault_rs2_error),
        .fault_rs1_metadata_error(fault_rs1_metadata_error),
        .fault_rs2_metadata_error(fault_rs2_metadata_error),
        .fault_rs1_history(fault_rs1_history),
        .fault_rs2_history(fault_rs2_history),
        .fault_rs1_window(fault_rs1_window),
        .fault_rs2_window(fault_rs2_window),
        .fault_rs1_status(fault_rs1_status),
        .fault_rs2_status(fault_rs2_status),
        .fault_rs1_window_valid(fault_rs1_window_valid),
        .fault_rs2_window_valid(fault_rs2_window_valid)
    );

    assign actual_rs1_record = {
        fault_rs1,
        fault_rs1_error,
        fault_rs1_metadata_error,
        fault_rs1_history,
        fault_rs1_window,
        fault_rs1_status,
        fault_rs1_window_valid
    };

    assign actual_rs2_record = {
        fault_rs2,
        fault_rs2_error,
        fault_rs2_metadata_error,
        fault_rs2_history,
        fault_rs2_window,
        fault_rs2_status,
        fault_rs2_window_valid
    };

    assign actual_record = {
        record_valid,
        fault_pc,
        fault_instruction,
        fault_phase,
        actual_rs1_record,
        actual_rs2_record
    };

    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    task clear_inputs;
        begin

            pc = 0;
            instruction = 0;
            phase = 0;

            rs1 = 0;
            rs2 = 0;

            rs1_used = 0;
            rs2_used = 0;

            rs1_error = 0;
            rs2_error = 0;

            rs1_metadata_error = 0;
            rs2_metadata_error = 0;

            rs1_history = UNKNOWN;
            rs2_history = UNKNOWN;

            rs1_window_cycles = 0;
            rs2_window_cycles = 0;

            rs1_localization_status = NO_FAULT;
            rs2_localization_status = NO_FAULT;

            rs1_window_valid = 0;
            rs2_window_valid = 0;

        end
    endtask

    task check_record;

        input [103:0] expected;

        begin

            @(posedge clk);
            #1;

            checks = checks + 1;

            if (actual_record !== expected) begin

                errors = errors + 1;

                $display("========================================");
                $display("FAIL CHECK %0d", checks);
                $display("TIME = %0t", $time);

                $display("Actual record   = %h", actual_record);
                $display("Expected record = %h", expected);

                $display("Record valid = %b", record_valid);
                $display("Fault PC = %h", fault_pc);
                $display("Fault instruction = %h", fault_instruction);
                $display("Fault phase = %0d", fault_phase);

                $display("RS1 = %0d", fault_rs1);
                $display("RS2 = %0d", fault_rs2);

                $display("RS1 error = %b", fault_rs1_error);
                $display("RS2 error = %b", fault_rs2_error);

                $display("RS1 metadata error = %b",
                         fault_rs1_metadata_error);

                $display("RS2 metadata error = %b",
                         fault_rs2_metadata_error);

                $display("RS1 history = %b", fault_rs1_history);
                $display("RS2 history = %b", fault_rs2_history);

                $display("RS1 window = %0d", fault_rs1_window);
                $display("RS2 window = %0d", fault_rs2_window);

                $display("RS1 status = %b", fault_rs1_status);
                $display("RS2 status = %b", fault_rs2_status);

                $display("RS1 window valid = %b",
                         fault_rs1_window_valid);

                $display("RS2 window valid = %b",
                         fault_rs2_window_valid);

                $display("========================================");

            end
            else begin

                passed = passed + 1;

                $display("PASS check=%0d valid=%b PC=%h RS1=%0d RS2=%0d",
                         checks,
                         record_valid,
                         fault_pc,
                         fault_rs1,
                         fault_rs2);

            end

        end

    endtask

    task reset_dut;
        begin

            clear_inputs;

            rst = 1;

            check_record(104'b0);

            rst = 0;

        end
    endtask

    initial begin

        checks = 0;
        errors = 0;
        passed = 0;

        expected_record = 0;
        saved_record = 0;

        rst = 0;

        clear_inputs;

        $display("========================================");
        $display("FAULT RECORDER VERIFICATION");
        $display("========================================");

        $display("TEST 1: RESET INITIALIZATION");

        reset_dut;

        $display("TEST 2: NORMAL EXECUTION");

        pc = 32'h00000004;
        instruction = 32'h00A00113;
        phase = 3'd2;

        rs1 = 5'd1;
        rs2 = 5'd2;

        rs1_used = 1;
        rs2_used = 1;

        repeat (5)
            check_record(104'b0);

        $display("TEST 3: UNUSED REGISTER ERRORS");

        rs1_used = 0;
        rs2_used = 0;

        rs1_error = 1;
        rs2_error = 1;

        rs1_metadata_error = 1;
        rs2_metadata_error = 1;

        check_record(104'b0);

        $display("TEST 4: X0 PROTECTION");

        rs1 = 0;
        rs2 = 0;

        rs1_used = 1;
        rs2_used = 1;

        check_record(104'b0);

        $display("TEST 5: RS1 PARITY FAULT");

        reset_dut;

        pc = 32'h00000020;
        instruction = 32'h006283B3;
        phase = 3'd5;

        rs1 = 5'd5;
        rs2 = 5'd6;

        rs1_used = 1;
        rs2_used = 1;

        rs1_error = 1;

        rs1_history = PREVIOUS;
        rs1_window_cycles = 4'd13;
        rs1_localization_status = COARSE_INTERVAL;
        rs1_window_valid = 1;

        expected_record = {
            1'b1,
            32'h00000020,
            32'h006283B3,
            3'd5,
            5'd5,
            1'b1,
            1'b0,
            PREVIOUS,
            4'd13,
            COARSE_INTERVAL,
            1'b1,
            18'b0
        };

        check_record(expected_record);

        saved_record = expected_record;

        $display("TEST 6: FIRST FAULT RETENTION");

        clear_inputs;

        pc = 32'h00000040;
        instruction = 32'h002081B3;
        phase = 3'd3;

        rs2 = 5'd2;
        rs2_used = 1;
        rs2_error = 1;

        rs2_history = CURRENT;
        rs2_window_cycles = 4'd3;
        rs2_localization_status = COARSE_INTERVAL;
        rs2_window_valid = 1;

        check_record(saved_record);

        $display("TEST 7: RETENTION WITHOUT ACTIVE FAULT");

        clear_inputs;

        repeat (10)
            check_record(saved_record);

        $display("TEST 8: RS2 PARITY FAULT");

        reset_dut;

        pc = 32'h00000030;
        instruction = 32'h002081B3;
        phase = 3'd1;

        rs1 = 5'd1;
        rs2 = 5'd2;

        rs1_used = 1;
        rs2_used = 1;

        rs2_error = 1;

        rs2_history = CURRENT;
        rs2_window_cycles = 4'd1;
        rs2_localization_status = EXACT_INTERVAL;
        rs2_window_valid = 1;

        expected_record = {
            1'b1,
            32'h00000030,
            32'h002081B3,
            3'd1,
            18'b0,
            5'd2,
            1'b1,
            1'b0,
            CURRENT,
            4'd1,
            EXACT_INTERVAL,
            1'b1
        };

        check_record(expected_record);

        $display("TEST 9: SIMULTANEOUS PARITY FAULTS");

        reset_dut;

        pc = 32'h00000050;
        instruction = 32'h006283B3;
        phase = 3'd4;

        rs1 = 5'd5;
        rs2 = 5'd6;

        rs1_used = 1;
        rs2_used = 1;

        rs1_error = 1;
        rs2_error = 1;

        rs1_history = CURRENT;
        rs2_history = PREVIOUS;

        rs1_window_cycles = 4'd4;
        rs2_window_cycles = 4'd12;

        rs1_localization_status = COARSE_INTERVAL;
        rs2_localization_status = COARSE_INTERVAL;

        rs1_window_valid = 1;
        rs2_window_valid = 1;

        expected_record = {
            1'b1,
            32'h00000050,
            32'h006283B3,
            3'd4,
            5'd5,
            1'b1,
            1'b0,
            CURRENT,
            4'd4,
            COARSE_INTERVAL,
            1'b1,
            5'd6,
            1'b1,
            1'b0,
            PREVIOUS,
            4'd12,
            COARSE_INTERVAL,
            1'b1
        };

        check_record(expected_record);

        $display("TEST 10: RS1 METADATA CORRUPTION");

        reset_dut;

        pc = 32'h00000060;
        instruction = 32'h006283B3;
        phase = 3'd2;

        rs1 = 5'd5;
        rs1_used = 1;

        rs1_metadata_error = 1;
        rs1_history = 3'b111;

        rs1_localization_status = METADATA_FAULT;
        rs1_window_valid = 1;

        expected_record = {
            1'b1,
            32'h00000060,
            32'h006283B3,
            3'd2,
            5'd5,
            1'b0,
            1'b1,
            3'b111,
            4'd0,
            METADATA_FAULT,
            1'b0,
            18'b0
        };

        check_record(expected_record);

        $display("TEST 11: RS2 METADATA CORRUPTION");

        reset_dut;

        pc = 32'h00000070;
        instruction = 32'h006283B3;
        phase = 3'd6;

        rs2 = 5'd6;
        rs2_used = 1;

        rs2_metadata_error = 1;
        rs2_history = 3'b001;

        rs2_localization_status = METADATA_FAULT;
        rs2_window_valid = 1;

        expected_record = {
            1'b1,
            32'h00000070,
            32'h006283B3,
            3'd6,
            18'b0,
            5'd6,
            1'b0,
            1'b1,
            3'b001,
            4'd0,
            METADATA_FAULT,
            1'b0
        };

        check_record(expected_record);

        $display("TEST 12: MIXED PARITY AND METADATA FAULT");

        reset_dut;

        pc = 32'h00000080;
        instruction = 32'h006283B3;
        phase = 3'd3;

        rs1 = 5'd5;
        rs2 = 5'd6;

        rs1_used = 1;
        rs2_used = 1;

        rs1_error = 1;
        rs2_metadata_error = 1;

        rs1_history = CURRENT;
        rs2_history = 3'b110;

        rs1_window_cycles = 4'd3;
        rs2_window_cycles = 4'd0;

        rs1_localization_status = COARSE_INTERVAL;
        rs2_localization_status = METADATA_FAULT;

        rs1_window_valid = 1;
        rs2_window_valid = 0;

        expected_record = {
            1'b1,
            32'h00000080,
            32'h006283B3,
            3'd3,
            5'd5,
            1'b1,
            1'b0,
            CURRENT,
            4'd3,
            COARSE_INTERVAL,
            1'b1,
            5'd6,
            1'b0,
            1'b1,
            3'b110,
            4'd0,
            METADATA_FAULT,
            1'b0
        };

        check_record(expected_record);

        $display("TEST 13: FAULT WITHOUT HISTORY");

        reset_dut;

        pc = 32'h00000090;
        instruction = 32'h006283B3;
        phase = 3'd5;

        rs1 = 5'd5;
        rs1_used = 1;
        rs1_error = 1;

        rs1_history = UNKNOWN;
        rs1_window_cycles = 0;
        rs1_localization_status = NO_HISTORY;
        rs1_window_valid = 0;

        expected_record = {
            1'b1,
            32'h00000090,
            32'h006283B3,
            3'd5,
            5'd5,
            1'b1,
            1'b0,
            UNKNOWN,
            4'd0,
            NO_HISTORY,
            1'b0,
            18'b0
        };

        check_record(expected_record);

        $display("TEST 14: MAXIMUM LOCALIZATION WINDOW");

        reset_dut;

        pc = 32'h000000A0;
        instruction = 32'h006283B3;
        phase = 3'd7;

        rs1 = 5'd5;
        rs1_used = 1;
        rs1_error = 1;

        rs1_history = PREVIOUS;
        rs1_window_cycles = 4'd15;
        rs1_localization_status = COARSE_INTERVAL;
        rs1_window_valid = 1;

        expected_record = {
            1'b1,
            32'h000000A0,
            32'h006283B3,
            3'd7,
            5'd5,
            1'b1,
            1'b0,
            PREVIOUS,
            4'd15,
            COARSE_INTERVAL,
            1'b1,
            18'b0
        };

        check_record(expected_record);

        $display("TEST 15: RESET PRIORITY OVER ACTIVE FAULT");

        rst = 1;

        check_record(104'b0);

        rst = 0;

        $display("TEST 16: FAULT RECAPTURE AFTER RESET");

        check_record(expected_record);

        $display("TEST 17: BOTH ERRORS ON SAME REGISTER");

        reset_dut;

        pc = 32'h000000B0;
        instruction = 32'h006283B3;
        phase = 3'd4;

        rs1 = 5'd5;
        rs1_used = 1;

        rs1_error = 1;
        rs1_metadata_error = 1;

        rs1_history = 3'b100;
        rs1_localization_status = METADATA_FAULT;
        rs1_window_valid = 1;

        expected_record = {
            1'b1,
            32'h000000B0,
            32'h006283B3,
            3'd4,
            5'd5,
            1'b1,
            1'b1,
            3'b100,
            4'd0,
            METADATA_FAULT,
            1'b0,
            18'b0
        };

        check_record(expected_record);

        $display("TEST 18: ALL WRITABLE REGISTER ADDRESSES");

        for (i = 1; i < 32; i = i + 1) begin

            reset_dut;

            pc = i * 4;
            instruction = 32'h00000013;
            phase = 3'd2;

            rs1 = i[4:0];
            rs1_used = 1;
            rs1_error = 1;

            rs1_history = CURRENT;
            rs1_window_cycles = 4'd2;
            rs1_localization_status = COARSE_INTERVAL;
            rs1_window_valid = 1;

            expected_record = {
                1'b1,
                pc,
                instruction,
                3'd2,
                i[4:0],
                1'b1,
                1'b0,
                CURRENT,
                4'd2,
                COARSE_INTERVAL,
                1'b1,
                18'b0
            };

            check_record(expected_record);

        end

        $display("TEST 19: EXTENDED FAULT RETENTION");

        saved_record = expected_record;

        for (i = 0; i < 50; i = i + 1) begin

            pc = $random;
            instruction = $random;
            phase = $random;

            rs1 = $random;
            rs2 = $random;

            rs1_used = $random;
            rs2_used = $random;

            rs1_error = $random;
            rs2_error = $random;

            rs1_metadata_error = $random;
            rs2_metadata_error = $random;

            rs1_history = $random;
            rs2_history = $random;

            rs1_window_cycles = $random;
            rs2_window_cycles = $random;

            rs1_localization_status = $random;
            rs2_localization_status = $random;

            rs1_window_valid = $random;
            rs2_window_valid = $random;

            check_record(saved_record);

        end

        $display("TEST 20: FINAL RESET");

        reset_dut;

        $display("========================================");
        $display("FAULT RECORDER VERIFICATION SUMMARY");
        $display("========================================");

        $display("TOTAL CHECKS  = %0d", checks);
        $display("PASSED CHECKS = %0d", passed);
        $display("FAILED CHECKS = %0d", errors);

        $display("========================================");

        if (errors == 0) begin

            $display("ALL FAULT RECORDER TESTS PASSED");
            $display("RESET VERIFIED");
            $display("FAULT CAPTURE VERIFIED");
            $display("FIRST FAULT RETENTION VERIFIED");
            $display("SIMULTANEOUS FAULT CAPTURE VERIFIED");
            $display("METADATA FAULT HANDLING VERIFIED");
            $display("LOCALIZATION DATA VERIFIED");
            $display("WINDOW VALIDITY PROTECTION VERIFIED");
            $display("X0 PROTECTION VERIFIED");
            $display("REGISTER ADDRESS COVERAGE VERIFIED");
            $display("RANDOMIZED RETENTION VERIFIED");
            $display("RESET RECOVERY VERIFIED");

        end
        else begin

            $display("FAULT RECORDER VERIFICATION FAILED");
            $display("%0d OF %0d CHECKS FAILED", errors, checks);

        end

        $display("========================================");

        $finish;

    end

endmodule