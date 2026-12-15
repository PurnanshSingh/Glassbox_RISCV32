`timescale 1ns / 1ps

module glassbox_engine_tb;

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
    reg enable;

    reg [31:0] pc;
    reg [31:0] instruction;

    reg [4:0] rs1;
    reg [4:0] rs2;
    reg [4:0] rd;

    reg rs1_used;
    reg rs2_used;
    reg rd_write;

    wire rs1_error;
    wire rs2_error;

    reg [31:0] registers [0:31];
    reg parity [0:31];

    wire diagnostic_fault;
    wire record_valid;

    wire [31:0] fault_cycle;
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

    wire [135:0] actual_record;

    reg [135:0] saved_record;

    reg [17:0] expected_rs1_record;

    reg [31:0] reference_cycle;

    integer injection_cycle [0:31];

    integer checks;
    integer errors;
    integer passed;

    integer experiments;
    integer bounded_results;
    integer unavailable_results;
    integer containment_pass;
    integer containment_fail;

    integer i;
    integer j;
    integer k;

    reg [3:0] expected_window;
    reg [2:0] expected_history;
    reg [2:0] expected_status;
    reg expected_valid;

    glassbox_engine #(
        .EPOCH_BITS(EPOCH_BITS)
    ) dut (
        .clk(clk),
        .rst(rst),
        .enable(enable),
        .pc(pc),
        .instruction(instruction),
        .rs1(rs1),
        .rs2(rs2),
        .rd(rd),
        .rs1_used(rs1_used),
        .rs2_used(rs2_used),
        .rs1_error(rs1_error),
        .rs2_error(rs2_error),
        .rd_write(rd_write),
        .diagnostic_fault(diagnostic_fault),
        .record_valid(record_valid),
        .fault_cycle(fault_cycle),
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

    assign rs1_error = (rs1 != 0) &&
                       ((^registers[rs1]) != parity[rs1]);

    assign rs2_error = (rs2 != 0) &&
                       ((^registers[rs2]) != parity[rs2]);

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
        fault_cycle,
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

    always @(posedge clk) begin

        if (rst) begin

            for (k = 0; k < 32; k = k + 1) begin
                registers[k] <= 32'b0;
                parity[k] <= 1'b0;
            end

        end
        else if (enable && rd_write &&
                 (rd != 0) && !diagnostic_fault) begin

            registers[rd] <= 32'hA5A50000 + rd;
            parity[rd] <= ^(32'hA5A50000 + rd);

        end

    end

    task verify;

        input condition;
        input [8*80-1:0] test_name;

        begin

            checks = checks + 1;

            if (condition !== 1'b1) begin

                errors = errors + 1;

                $display("FAIL check=%0d time=%0t %0s",
                         checks, $time, test_name);

            end
            else begin

                passed = passed + 1;

            end

        end

    endtask

    task clear_inputs;

        begin

            pc = 0;
            instruction = 0;

            rs1 = 0;
            rs2 = 0;
            rd = 0;

            rs1_used = 0;
            rs2_used = 0;
            rd_write = 0;

        end

    endtask

    task reset_dut;

        integer n;

        begin

            @(negedge clk);

            clear_inputs;

            rst = 1;
            enable = 1;

            reference_cycle = 0;

            for (n = 0; n < 32; n = n + 1)
                injection_cycle[n] = -1;

            @(posedge clk);
            #1;

            verify(actual_record === 136'b0,
                   "Reset clears diagnostic record");

            verify(dut.phase === 3'd0,
                   "Reset clears epoch phase");

            verify(dut.cycle_count === 32'd0,
                   "Reset clears cycle counter");

            verify(diagnostic_fault === 1'b0,
                   "Reset clears diagnostic fault");

            rst = 0;

        end

    endtask

    task normal_cycle;

        input [4:0] source1;
        input [4:0] source2;
        input [4:0] destination;

        begin

            @(negedge clk);

            enable = 1;

            pc = reference_cycle * 4;

            instruction = {
                7'b0000000,
                source2,
                source1,
                3'b000,
                destination,
                7'b0110011
            };

            rs1 = source1;
            rs2 = source2;
            rd = destination;

            rs1_used = (source1 != 0);
            rs2_used = (source2 != 0);
            rd_write = (destination != 0);

            #1;

            verify(diagnostic_fault === 1'b0,
                   "No unexpected diagnostic fault");

            @(posedge clk);
            #1;

            reference_cycle = reference_cycle + 1;

            verify(record_valid === 1'b0,
                   "No unexpected fault capture");

            verify(dut.cycle_count === reference_cycle,
                   "Cycle counter synchronization");

            verify(dut.phase === reference_cycle[2:0],
                   "Epoch phase synchronization");

        end

    endtask

    task inject_fault;

        input [4:0] register_address;
        input [4:0] bit_position;

        begin

            registers[register_address] =
                registers[register_address] ^
                (32'h00000001 << bit_position);

            injection_cycle[register_address] =
                reference_cycle;

        end

    endtask

    task detect_fault;

        input [4:0] source1;
        input [4:0] source2;

        begin

            @(negedge clk);

            enable = 1;

            pc = reference_cycle * 4;

            instruction = {
                7'b0000000,
                source2,
                source1,
                3'b000,
                5'd7,
                7'b0110011
            };

            rs1 = source1;
            rs2 = source2;
            rd = 7;

            rs1_used = (source1 != 0);
            rs2_used = (source2 != 0);

            rd_write = 0;

            #1;

            verify(diagnostic_fault === 1'b1,
                   "Immediate fault detection");

            verify(record_valid === 1'b0,
                   "Record remains empty before capture edge");

            @(posedge clk);
            #1;

            verify(record_valid === 1'b1,
                   "Fault record captured");

            verify(diagnostic_fault === 1'b1,
                   "Diagnostic fault retained");

            verify(fault_cycle === reference_cycle,
                   "Correct detection cycle");

            verify(fault_phase === reference_cycle[2:0],
                   "Correct detection phase");

            verify(fault_pc === pc,
                   "Correct fault PC");

            verify(fault_instruction === instruction,
                   "Correct fault instruction");

            verify(dut.cycle_count === reference_cycle,
                   "Cycle counter frozen on detection");

        end

    endtask

    task check_containment;

        input [31:0] detection;
        input [31:0] injection;
        input [3:0] window_size;

        begin

            if ((detection >= injection) &&
                ((detection - injection) < window_size)) begin

                containment_pass = containment_pass + 1;

                verify(1'b1,
                       "Injection inside reported interval");

            end
            else begin

                containment_fail = containment_fail + 1;

                verify(1'b0,
                       "Injection outside reported interval");

                $display("Detection cycle = %0d", detection);
                $display("Injection cycle = %0d", injection);
                $display("Window size = %0d", window_size);

            end

        end

    endtask

    initial begin

        checks = 0;
        errors = 0;
        passed = 0;

        experiments = 0;
        bounded_results = 0;
        unavailable_results = 0;
        containment_pass = 0;
        containment_fail = 0;

        reference_cycle = 0;

        rst = 1;
        enable = 0;

        clear_inputs;

        $display("========================================");
        $display("GLASSBOX ENGINE VERIFICATION");
        $display("========================================");

        $display("TEST 1: RESET AND NORMAL EXECUTION");

        reset_dut;

        repeat (24)
            normal_cycle(0, 0, 0);

        $display("TEST 2: CURRENT EPOCH LOCALIZATION");

        reset_dut;

        normal_cycle(0, 0, 5);

        repeat (3)
            normal_cycle(0, 0, 0);

        inject_fault(5, 3);

        normal_cycle(0, 0, 0);

        detect_fault(5, 0);

        verify(fault_rs1 === 5'd5,
               "RS1 register address");

        verify(fault_rs1_error === 1'b1,
               "RS1 parity error");

        verify(fault_rs1_history === CURRENT,
               "Current epoch history");

        verify(fault_rs1_window === 4'd5,
               "Current epoch localization window");

        verify(fault_rs1_status === COARSE_INTERVAL,
               "Current epoch localization status");

        verify(fault_rs1_window_valid === 1'b1,
               "Current epoch valid window");

        verify(actual_rs2_record === 18'b0,
               "Unaffected RS2 record");

        $display("TEST 3: EXACT SINGLE CYCLE LOCALIZATION");

        reset_dut;

        normal_cycle(0, 0, 5);

        inject_fault(5, 7);

        detect_fault(5, 0);

        verify(fault_cycle === 32'd1,
               "Single cycle detection");

        verify(fault_rs1_window === 4'd1,
               "Single cycle window");

        verify(fault_rs1_status === EXACT_INTERVAL,
               "Exact interval classification");

        verify(fault_rs1_window_valid === 1'b1,
               "Exact interval validity");

        $display("TEST 4: PREVIOUS EPOCH LOCALIZATION");

        reset_dut;

        normal_cycle(0, 0, 5);

        repeat (11)
            normal_cycle(0, 0, 0);

        normal_cycle(5, 0, 0);

        repeat (5)
            normal_cycle(0, 0, 0);

        inject_fault(5, 12);

        repeat (3)
            normal_cycle(0, 0, 0);

        detect_fault(5, 0);

        verify(fault_cycle === 32'd21,
               "Previous epoch detection cycle");

        verify(fault_phase === 3'd5,
               "Previous epoch phase");

        verify(fault_rs1_history === PREVIOUS,
               "Previous epoch history");

        verify(fault_rs1_window === 4'd13,
               "Previous epoch window");

        verify(fault_rs1_window_valid === 1'b1,
               "Previous epoch window validity");

        verify((fault_cycle - injection_cycle[5]) <
               fault_rs1_window,
               "Previous epoch containment");

        $display("Injection cycle = %0d", injection_cycle[5]);
        $display("Detection cycle = %0d", fault_cycle);
        $display("Reported window = %0d", fault_rs1_window);
        $display("Lower bound = %0d",
                 fault_cycle - fault_rs1_window);
        $display("Upper bound = %0d", fault_cycle);

        $display("TEST 5: HISTORY EXPIRATION");

        reset_dut;

        normal_cycle(0, 0, 5);

        repeat (15)
            normal_cycle(0, 0, 0);

        inject_fault(5, 2);

        detect_fault(5, 0);

        verify(fault_rs1_history === UNKNOWN,
               "Expired history");

        verify(fault_rs1_window === 0,
               "Expired history zero window");

        verify(fault_rs1_status === NO_HISTORY,
               "No history classification");

        verify(fault_rs1_window_valid === 0,
               "Unavailable localization");

        $display("TEST 6: RS2 FAULT LOCALIZATION");

        reset_dut;

        normal_cycle(0, 0, 10);

        repeat (3)
            normal_cycle(0, 0, 0);

        inject_fault(10, 15);

        detect_fault(0, 10);

        verify(fault_rs2 === 5'd10,
               "RS2 register address");

        verify(fault_rs2_error === 1'b1,
               "RS2 parity detection");

        verify(fault_rs2_history === CURRENT,
               "RS2 current history");

        verify(fault_rs2_window === 4'd4,
               "RS2 localization window");

        verify(fault_rs2_status === COARSE_INTERVAL,
               "RS2 localization status");

        verify(fault_rs2_window_valid === 1'b1,
               "RS2 valid window");

        verify(actual_rs1_record === 18'b0,
               "Unaffected RS1 record");

        $display("TEST 7: SIMULTANEOUS REGISTER FAULTS");

        reset_dut;

        normal_cycle(0, 0, 5);
        normal_cycle(0, 0, 6);

        repeat (6)
            normal_cycle(0, 0, 0);

        normal_cycle(5, 0, 0);

        repeat (2)
            normal_cycle(0, 0, 0);

        inject_fault(5, 1);
        inject_fault(6, 8);

        detect_fault(5, 6);

        verify(fault_rs1_error === 1'b1,
               "Simultaneous RS1 fault");

        verify(fault_rs2_error === 1'b1,
               "Simultaneous RS2 fault");

        verify(fault_rs1_history === CURRENT,
               "Simultaneous RS1 current history");

        verify(fault_rs2_history === PREVIOUS,
               "Simultaneous RS2 previous history");

        verify(fault_rs1_window === 4'd3,
               "Simultaneous RS1 window");

        verify(fault_rs2_window === 4'd11,
               "Simultaneous RS2 window");

        verify(fault_rs1_window_valid &&
               fault_rs2_window_valid,
               "Both localization windows valid");

        $display("TEST 8: METADATA CORRUPTION");

        reset_dut;

        normal_cycle(0, 0, 5);

        repeat (3)
            normal_cycle(0, 0, 0);

        dut.u_integrity_history.history[5] =
            dut.u_integrity_history.history[5] ^ 3'b001;

        detect_fault(5, 0);

        verify(fault_rs1_metadata_error === 1'b1,
               "Metadata corruption detected");

        verify(fault_rs1_error === 1'b0,
               "Register data remains healthy");

        verify(fault_rs1_history === 3'b100,
               "Corrupted history preserved");

        verify(fault_rs1_status === METADATA_FAULT,
               "Metadata fault classification");

        verify(fault_rs1_window_valid === 1'b0,
               "Corrupted localization rejected");

        $display("TEST 9: DISABLE AND FREEZE");

        reset_dut;

        normal_cycle(0, 0, 5);

        repeat (3)
            normal_cycle(0, 0, 0);

        @(negedge clk);

        enable = 0;

        repeat (10) begin

            @(posedge clk);
            #1;

            verify(dut.cycle_count === 32'd4,
                   "Disabled cycle counter");

            verify(dut.phase === 3'd4,
                   "Disabled epoch counter");

            verify(record_valid === 1'b0,
                   "Disabled fault recorder");

        end

        normal_cycle(5, 0, 0);

        verify(dut.cycle_count === 32'd5,
               "Engine resumed");

        $display("TEST 10: EPOCH BOUNDARY VALIDATION");

        reset_dut;

        repeat (7)
            normal_cycle(0, 0, 0);

        normal_cycle(0, 0, 5);

        inject_fault(5, 4);

        detect_fault(5, 0);

        verify(fault_phase === 3'd0,
               "Epoch boundary phase");

        verify(fault_rs1_history === PREVIOUS,
               "Boundary validation history");

        verify(fault_rs1_window === 4'd8,
               "Boundary localization window");

        verify(fault_rs1_window_valid === 1'b1,
               "Boundary window valid");

        $display("TEST 11: FIRST FAULT RETENTION");

        saved_record = actual_record;

        for (i = 0; i < 50; i = i + 1) begin

            @(negedge clk);

            pc = $random;
            instruction = $random;

            rs1 = $random;
            rs2 = $random;
            rd = $random;

            rs1_used = $random;
            rs2_used = $random;
            rd_write = $random;

            @(posedge clk);
            #1;

            verify(actual_record === saved_record,
                   "First fault record retained");

            verify(diagnostic_fault === 1'b1,
                   "Diagnostic fault retained");

            verify(dut.cycle_count === 32'd8,
                   "Detection cycle retained");

            verify(dut.phase === 3'd0,
                   "Detection phase retained");

        end

        $display("TEST 12: UNUSED CORRUPTED REGISTER");

        reset_dut;

        normal_cycle(0, 0, 5);

        inject_fault(5, 10);

        @(negedge clk);

        rs1 = 5;
        rs2 = 0;

        rs1_used = 0;
        rs2_used = 0;

        rd_write = 0;

        @(posedge clk);
        #1;

        reference_cycle = reference_cycle + 1;

        verify(rs1_error === 1'b1,
               "Injected corruption exists");

        verify(diagnostic_fault === 1'b0,
               "Unused operand suppresses fault");

        verify(record_valid === 1'b0,
               "Unused operand not recorded");

        detect_fault(5, 0);

        verify(fault_cycle === 32'd2,
               "Fault detected when register consumed");

        $display("TEST 13: ALL REGISTER BIT POSITIONS");

        for (i = 0; i < 32; i = i + 1) begin

            reset_dut;

            normal_cycle(0, 0, 5);

            inject_fault(5, i[4:0]);

            detect_fault(5, 0);

            verify(fault_rs1_error === 1'b1,
                   "Register bit flip detection");

            verify(fault_rs1_status === EXACT_INTERVAL,
                   "Register bit flip localization");

        end

        $display("TEST 14: ALL WRITABLE REGISTERS");

        for (i = 1; i < 32; i = i + 1) begin

            reset_dut;

            normal_cycle(0, 0, i[4:0]);

            inject_fault(i[4:0], 5'd0);

            detect_fault(i[4:0], 0);

            verify(fault_rs1 === i[4:0],
                   "Correct faulty register address");

            verify(fault_rs1_error === 1'b1,
                   "Register fault detection");

            verify(fault_rs1_window === 4'd1,
                   "Register fault localization");

        end

        $display("TEST 15: SYSTEMATIC TEMPORAL FAULT INJECTION");

        for (i = 1; i <= 16; i = i + 1) begin

            for (j = 1; j <= i; j = j + 1) begin

                reset_dut;

                normal_cycle(0, 0, 5);

                repeat (j - 1)
                    normal_cycle(0, 0, 0);

                inject_fault(5, 5'd3);

                repeat (i - j)
                    normal_cycle(0, 0, 0);

                detect_fault(5, 0);

                experiments = experiments + 1;

                if (i < 8) begin

                    expected_history = CURRENT;
                    expected_window = i[3:0];
                    expected_valid = 1;

                    if (i == 1)
                        expected_status = EXACT_INTERVAL;
                    else
                        expected_status = COARSE_INTERVAL;

                end
                else if (i < 16) begin

                    expected_history = PREVIOUS;
                    expected_window = i[3:0];
                    expected_status = COARSE_INTERVAL;
                    expected_valid = 1;

                end
                else begin

                    expected_history = UNKNOWN;
                    expected_window = 0;
                    expected_status = NO_HISTORY;
                    expected_valid = 0;

                end

                expected_rs1_record = {
                    5'd5,
                    1'b1,
                    1'b0,
                    expected_history,
                    expected_window,
                    expected_status,
                    expected_valid
                };

                verify(actual_rs1_record === expected_rs1_record,
                       "Systematic localization result");

                verify(actual_rs2_record === 18'b0,
                       "No unintended RS2 capture");

                verify(fault_cycle === i,
                       "Systematic detection cycle");

                if (fault_rs1_window_valid === 1'b1) begin

                    bounded_results = bounded_results + 1;

                    check_containment(
                        fault_cycle,
                        injection_cycle[5],
                        fault_rs1_window
                    );

                end
                else begin

                    unavailable_results =
                        unavailable_results + 1;

                end

                $display("EXP=%0d INJECTION=%0d DETECTION=%0d WINDOW=%0d VALID=%b STATUS=%b",
                         experiments,
                         injection_cycle[5],
                         fault_cycle,
                         fault_rs1_window,
                         fault_rs1_window_valid,
                         fault_rs1_status);

            end

        end

        $display("TEST 16: FINAL RESET");

        reset_dut;

        $display("========================================");
        $display("GLASSBOX ENGINE VERIFICATION SUMMARY");
        $display("========================================");

        $display("TOTAL CHECKS          = %0d", checks);
        $display("PASSED CHECKS         = %0d", passed);
        $display("FAILED CHECKS         = %0d", errors);

        $display("========================================");
        $display("FAULT INJECTION EXPERIMENT RESULTS");
        $display("========================================");

        $display("TOTAL EXPERIMENTS     = %0d", experiments);
        $display("BOUNDED RESULTS       = %0d", bounded_results);
        $display("UNAVAILABLE RESULTS   = %0d", unavailable_results);
        $display("CONTAINMENT PASSED    = %0d", containment_pass);
        $display("CONTAINMENT FAILED    = %0d", containment_fail);

        if (experiments > 0)
            $display("LOCALIZATION AVAILABILITY = %0.2f%%",
                     (100.0 * bounded_results) / experiments);

        if (bounded_results > 0)
            $display("CONTAINMENT ACCURACY = %0.2f%%",
                     (100.0 * containment_pass) / bounded_results);

        $display("========================================");

        if ((errors == 0) &&
            (experiments == 136) &&
            (bounded_results == 120) &&
            (unavailable_results == 16) &&
            (containment_pass == 120) &&
            (containment_fail == 0)) begin

            $display("ALL GLASSBOX ENGINE TESTS PASSED");
            $display("EPOCH SYNCHRONIZATION VERIFIED");
            $display("INTEGRITY HISTORY VERIFIED");
            $display("TEMPORAL LOCALIZATION VERIFIED");
            $display("FAULT RECORDING VERIFIED");
            $display("METADATA PROTECTION VERIFIED");
            $display("FAULT RETENTION VERIFIED");
            $display("SINGLE BIT FAULT INJECTION VERIFIED");
            $display("TEMPORAL CONTAINMENT VERIFIED");

        end
        else begin

            $display("GLASSBOX ENGINE VERIFICATION FAILED");

        end

        $display("========================================");

        $finish;

    end

endmodule