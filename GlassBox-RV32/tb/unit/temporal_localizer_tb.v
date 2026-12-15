`timescale 1ns / 1ps

module temporal_localizer_tb;

    localparam EPOCH_BITS = 3;
    localparam EPOCH_LENGTH = 8;

    reg [EPOCH_BITS-1:0] phase;
    reg [2:0] history;
    reg fault_detected;
    reg metadata_error;

    wire [EPOCH_BITS:0] window_cycles;
    wire [2:0] localization_status;
    wire window_valid;

    localparam UNKNOWN  = 3'b000;
    localparam PREVIOUS = 3'b011;
    localparam CURRENT  = 3'b101;

    localparam NO_FAULT        = 3'b000;
    localparam EXACT_INTERVAL  = 3'b001;
    localparam COARSE_INTERVAL = 3'b010;
    localparam NO_HISTORY      = 3'b011;
    localparam METADATA_FAULT  = 3'b100;
    localparam INVALID_HISTORY = 3'b101;

    reg [EPOCH_BITS:0] expected_window;
    reg [2:0] expected_status;
    reg expected_valid;

    integer checks;
    integer errors;
    integer passed;

    integer no_fault_count;
    integer exact_count;
    integer coarse_count;
    integer no_history_count;
    integer metadata_fault_count;
    integer invalid_history_count;
    integer valid_window_count;

    integer i;
    integer j;
    integer k;
    integer m;

    temporal_localizer #(
        .EPOCH_BITS(EPOCH_BITS)
    ) dut (
        .phase(phase),
        .history(history),
        .fault_detected(fault_detected),
        .metadata_error(metadata_error),
        .window_cycles(window_cycles),
        .localization_status(localization_status),
        .window_valid(window_valid)
    );

    task calculate_expected;

        begin

            expected_window = 0;
            expected_status = NO_FAULT;
            expected_valid = 0;

            if (metadata_error == 1'b1) begin

                expected_status = METADATA_FAULT;

            end
            else if (fault_detected == 1'b0) begin

                expected_status = NO_FAULT;

            end
            else begin

                case (history)

                    3'b000: begin
                        expected_status = NO_HISTORY;
                    end

                    3'b011: begin

                        expected_valid = 1;
                        expected_status = COARSE_INTERVAL;

                        case (phase)
                            3'd0: expected_window = 4'd8;
                            3'd1: expected_window = 4'd9;
                            3'd2: expected_window = 4'd10;
                            3'd3: expected_window = 4'd11;
                            3'd4: expected_window = 4'd12;
                            3'd5: expected_window = 4'd13;
                            3'd6: expected_window = 4'd14;
                            3'd7: expected_window = 4'd15;
                        endcase

                    end

                    3'b101: begin

                        case (phase)

                            3'd0: begin
                                expected_window = 0;
                                expected_status = INVALID_HISTORY;
                                expected_valid = 0;
                            end

                            3'd1: begin
                                expected_window = 1;
                                expected_status = EXACT_INTERVAL;
                                expected_valid = 1;
                            end

                            3'd2: begin
                                expected_window = 2;
                                expected_status = COARSE_INTERVAL;
                                expected_valid = 1;
                            end

                            3'd3: begin
                                expected_window = 3;
                                expected_status = COARSE_INTERVAL;
                                expected_valid = 1;
                            end

                            3'd4: begin
                                expected_window = 4;
                                expected_status = COARSE_INTERVAL;
                                expected_valid = 1;
                            end

                            3'd5: begin
                                expected_window = 5;
                                expected_status = COARSE_INTERVAL;
                                expected_valid = 1;
                            end

                            3'd6: begin
                                expected_window = 6;
                                expected_status = COARSE_INTERVAL;
                                expected_valid = 1;
                            end

                            3'd7: begin
                                expected_window = 7;
                                expected_status = COARSE_INTERVAL;
                                expected_valid = 1;
                            end

                        endcase

                    end

                    default: begin
                        expected_status = INVALID_HISTORY;
                    end

                endcase

            end

        end

    endtask

    task check_outputs;

        begin

            checks = checks + 1;

            if ((window_cycles !== expected_window) ||
                (localization_status !== expected_status) ||
                (window_valid !== expected_valid)) begin

                errors = errors + 1;

                $display("========================================");

                $display("FAIL CHECK %0d", checks);

                $display("Phase = %0d", phase);

                $display("History = %b", history);

                $display("Fault detected = %b", fault_detected);

                $display("Metadata error = %b", metadata_error);

                $display("Window actual=%0d expected=%0d",
                         window_cycles, expected_window);

                $display("Status actual=%b expected=%b",
                         localization_status, expected_status);

                $display("Valid actual=%b expected=%b",
                         window_valid, expected_valid);

                $display("========================================");

            end
            else begin

                passed = passed + 1;

                $display("PASS check=%0d phase=%0d history=%b fault=%b metadata=%b window=%0d status=%b valid=%b",
                         checks,
                         phase,
                         history,
                         fault_detected,
                         metadata_error,
                         window_cycles,
                         localization_status,
                         window_valid);

            end

            case (localization_status)

                NO_FAULT:
                    no_fault_count = no_fault_count + 1;

                EXACT_INTERVAL:
                    exact_count = exact_count + 1;

                COARSE_INTERVAL:
                    coarse_count = coarse_count + 1;

                NO_HISTORY:
                    no_history_count = no_history_count + 1;

                METADATA_FAULT:
                    metadata_fault_count = metadata_fault_count + 1;

                INVALID_HISTORY:
                    invalid_history_count = invalid_history_count + 1;

            endcase

            if (window_valid === 1'b1)
                valid_window_count = valid_window_count + 1;

        end

    endtask

    initial begin

        phase = 0;
        history = 0;
        fault_detected = 0;
        metadata_error = 0;

        checks = 0;
        errors = 0;
        passed = 0;

        no_fault_count = 0;
        exact_count = 0;
        coarse_count = 0;
        no_history_count = 0;
        metadata_fault_count = 0;
        invalid_history_count = 0;
        valid_window_count = 0;

        $display("========================================");
        $display("TEMPORAL LOCALIZER VERIFICATION");
        $display("EXHAUSTIVE INPUT TESTING");
        $display("========================================");

        for (i = 0; i < 2; i = i + 1) begin

            for (j = 0; j < 2; j = j + 1) begin

                for (k = 0; k < 8; k = k + 1) begin

                    for (m = 0; m < EPOCH_LENGTH; m = m + 1) begin

                        metadata_error = i[0];
                        fault_detected = j[0];
                        history = k[2:0];
                        phase = m[EPOCH_BITS-1:0];

                        #1;

                        calculate_expected;
                        check_outputs;

                    end

                end

            end

        end

        $display("========================================");
        $display("VERIFICATION SUMMARY");
        $display("========================================");

        $display("TOTAL CHECKS          = %0d", checks);
        $display("PASSED CHECKS         = %0d", passed);
        $display("FAILED CHECKS         = %0d", errors);

        $display("========================================");

        $display("NO FAULT              = %0d", no_fault_count);
        $display("EXACT INTERVAL        = %0d", exact_count);
        $display("COARSE INTERVAL       = %0d", coarse_count);
        $display("NO HISTORY            = %0d", no_history_count);
        $display("METADATA FAULT        = %0d", metadata_fault_count);
        $display("INVALID HISTORY       = %0d", invalid_history_count);
        $display("VALID WINDOWS         = %0d", valid_window_count);

        $display("========================================");

        if ((errors == 0) &&
            (checks == 256) &&
            (no_fault_count == 64) &&
            (exact_count == 1) &&
            (coarse_count == 14) &&
            (no_history_count == 8) &&
            (metadata_fault_count == 128) &&
            (invalid_history_count == 41) &&
            (valid_window_count == 15)) begin

            $display("ALL TEMPORAL LOCALIZER TESTS PASSED");
            $display("EXHAUSTIVE INPUT COVERAGE VERIFIED");
            $display("CURRENT EPOCH LOCALIZATION VERIFIED");
            $display("PREVIOUS EPOCH LOCALIZATION VERIFIED");
            $display("EXACT INTERVAL VERIFIED");
            $display("COARSE INTERVAL VERIFIED");
            $display("INVALID HISTORY HANDLING VERIFIED");
            $display("METADATA ERROR PRIORITY VERIFIED");
            $display("BOUNDARY CONDITIONS VERIFIED");

        end
        else begin

            $display("TEMPORAL LOCALIZER VERIFICATION FAILED");

        end

        $display("========================================");

        $finish;

    end

endmodule