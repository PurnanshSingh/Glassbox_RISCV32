`timescale 1ns / 1ps

module glassbox_campaign_tb;

    localparam EPOCH_BITS = 3;
    localparam TOTAL_TRIALS = 7936;

    localparam UNKNOWN  = 3'b000;
    localparam PREVIOUS = 3'b011;
    localparam CURRENT  = 3'b101;

    localparam NO_FAULT        = 3'b000;
    localparam EXACT_INTERVAL  = 3'b001;
    localparam COARSE_INTERVAL = 3'b010;
    localparam NO_HISTORY      = 3'b011;
    localparam METADATA_FAULT  = 3'b100;
    localparam INVALID_HISTORY = 3'b101;

    localparam NOP  = 32'h00000013;
    localparam LOOP = 32'h0000006F;

    reg clk;
    reg rst;

    reg prog_mode;
    reg prog_we;

    reg [31:0] prog_addr;
    reg [31:0] prog_data;

    wire prog_error;

    wire [31:0] pc;
    wire [31:0] instruction;
    wire [31:0] alu_result;
    wire [31:0] writeback_data;

    wire fault;
    wire [3:0] fault_code;
    wire cpu_halt;
    wire [3:0] diagnostic_code;

    wire ecall;
    wire ebreak;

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

    wire [17:0] rs1_record;
    wire [17:0] rs2_record;
    wire [135:0] complete_record;

    reg [135:0] saved_record;

    reg [31:0] image [0:63];
    reg [47:0] dataset [0:TOTAL_TRIALS-1];

    reg [31:0] reference_cycle;

    reg [4:0] target_register;
    reg [4:0] target_bit;
    reg [4:0] destination;

    reg [7:0] write_cycle;
    reg [7:0] validation_cycle;
    reg [7:0] inject_cycle;
    reg [7:0] detect_cycle;

    reg [2:0] expected_history;
    reg [3:0] expected_window;
    reg [2:0] expected_status;
    reg expected_valid;

    reg [17:0] expected_rs1_record;

    integer trial;
    integer csv_file;

    integer checks;
    integer passed;
    integer errors;

    integer experiments;
    integer detected_faults;
    integer bounded_results;
    integer unavailable_results;

    integer containment_pass;
    integer containment_fail;

    integer total_latency;
    integer total_window;

    integer false_positives;
    integer control_pass;
    integer control_fail;

    integer exact_results;
    integer coarse_results;

    integer current_results;
    integer previous_results;

    integer silent_corruptions;
    integer protection_failures;
    integer invalid_records;
    integer unexpected_alarms;

    integer errors_before;
    integer trial_errors;

    integer measured_latency;
    integer measured_window;
    integer actual_detection;
    integer lower_bound;
    integer upper_bound;

    reg detected;
    reg bounded;
    reg contained;
    reg protected_writeback;
    reg silent_corruption;
    reg control_alarm;
    reg control_ok;
    reg early_alarm;
    reg blocked_at_detection;

    glassbox_rv32 #(
        .IMEM_ADDR_WIDTH(8),
        .EPOCH_BITS(EPOCH_BITS)
    ) dut (
        .clk(clk),
        .rst(rst),

        .prog_mode(prog_mode),
        .prog_we(prog_we),
        .prog_addr(prog_addr),
        .prog_data(prog_data),
        .prog_error(prog_error),

        .pc(pc),
        .instruction(instruction),
        .alu_result(alu_result),
        .writeback_data(writeback_data),

        .fault(fault),
        .fault_code(fault_code),
        .cpu_halt(cpu_halt),
        .diagnostic_code(diagnostic_code),

        .ecall(ecall),
        .ebreak(ebreak),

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

    assign rs1_record = {
        fault_rs1,
        fault_rs1_error,
        fault_rs1_metadata_error,
        fault_rs1_history,
        fault_rs1_window,
        fault_rs1_status,
        fault_rs1_window_valid
    };

    assign rs2_record = {
        fault_rs2,
        fault_rs2_error,
        fault_rs2_metadata_error,
        fault_rs2_history,
        fault_rs2_window,
        fault_rs2_status,
        fault_rs2_window_valid
    };

    assign complete_record = {
        record_valid,
        fault_cycle,
        fault_pc,
        fault_instruction,
        fault_phase,
        rs1_record,
        rs2_record
    };

    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    task verify;

        input condition;
        input [8*100-1:0] test_name;

        begin

            checks = checks + 1;

            if (condition !== 1'b1) begin

                errors = errors + 1;

                if (errors <= 20) begin

                    $display("========================================");
                    $display("FAILED CHECK = %0d", checks);
                    $display("TRIAL = %0d", trial + 1);
                    $display("TEST = %0s", test_name);
                    $display("REGISTER = x%0d", target_register);
                    $display("BIT = %0d", target_bit);
                    $display("REFERENCE CYCLE = %0d", reference_cycle);
                    $display("INJECTION CYCLE = %0d", inject_cycle);
                    $display("DETECTION CYCLE = %0d", detect_cycle);
                    $display("FAULT CYCLE = %0d", fault_cycle);
                    $display("PC = %h", pc);
                    $display("INSTRUCTION = %h", instruction);
                    $display("FAULT = %b", fault);
                    $display("CPU HALT = %b", cpu_halt);
                    $display("RECORD VALID = %b", record_valid);
                    $display("HISTORY = %b", fault_rs1_history);
                    $display("WINDOW = %0d", fault_rs1_window);
                    $display("STATUS = %b", fault_rs1_status);
                    $display("========================================");

                end

            end
            else begin

                passed = passed + 1;

            end

        end

    endtask

    task clear_image;

        integer a;

        begin

            for (a = 0; a < 64; a = a + 1)
                image[a] = NOP;

        end

    endtask

    task build_program;

        begin

            clear_image;

            if (target_register == 5'd31)
                destination = 5'd30;
            else
                destination = 5'd31;

            image[write_cycle] = {
                12'd10,
                5'd0,
                3'b000,
                target_register,
                7'b0010011
            };

            image[validation_cycle] = {
                12'd0,
                target_register,
                3'b000,
                destination,
                7'b0010011
            };

            image[detect_cycle] = {
                12'd1,
                target_register,
                3'b000,
                destination,
                7'b0010011
            };

            image[detect_cycle + 1] = LOOP;

        end

    endtask

    task load_program;

        input integer last_address;

        integer a;

        begin

            @(negedge clk);

            rst = 1;
            prog_mode = 1;
            prog_we = 0;
            prog_addr = 0;
            prog_data = 0;

            reference_cycle = 0;

            @(negedge clk);

            rst = 0;
            prog_mode = 1;
            prog_we = 1;

            for (a = 0; a <= last_address; a = a + 1) begin

                prog_addr = a * 4;
                prog_data = image[a];

                #1;

                verify(prog_error === 1'b0,
                       "Instruction programming accepted");

                @(posedge clk);

                #1;

                verify(pc === 32'd0,
                       "PC held at zero during programming");

                verify(instruction === NOP,
                       "Instruction fetch suppressed");

                verify(record_valid === 1'b0,
                       "Diagnostic record cleared");

                @(negedge clk);

            end

            prog_we = 0;
            prog_mode = 0;
            prog_addr = 0;
            prog_data = 0;

            #1;

            verify(pc === 32'd0,
                   "Execution starts at PC zero");

            verify(instruction === image[0],
                   "First instruction correctly loaded");

            verify(dut.u_glassbox.cycle_count === 32'd0,
                   "Cycle counter initialized");

            verify(dut.u_glassbox.phase === 3'd0,
                   "Epoch phase initialized");

        end

    endtask

    task execute_cycle;

        begin

            #1;

            verify(pc === (reference_cycle * 4),
                   "Sequential execution PC");

            verify(instruction === image[reference_cycle],
                   "Instruction fetch verification");

            verify(fault === 1'b0,
                   "No unexpected baseline fault");

            verify(cpu_halt === 1'b0,
                   "No unexpected CPU halt");

            verify(diagnostic_fault === 1'b0,
                   "No unexpected diagnostic fault");

            verify(record_valid === 1'b0,
                   "No unexpected record");

            @(posedge clk);

            #1;

            reference_cycle = reference_cycle + 1;

            verify(pc === (reference_cycle * 4),
                   "Correct next PC");

            verify(dut.u_glassbox.cycle_count === reference_cycle,
                   "Cycle counter synchronized");

            verify(dut.u_glassbox.phase === reference_cycle[2:0],
                   "Epoch phase synchronized");

        end

    endtask

    task check_register;

        input [4:0] register_address;
        input [31:0] expected_value;

        begin

            verify(
                dut.u_regfile.registers[register_address]
                === expected_value,
                "Register value verification"
            );

        end

    endtask

    task inject_register_fault;

        input [4:0] register_address;
        input [4:0] bit_position;

        begin

            dut.u_regfile.registers[register_address] =
                dut.u_regfile.registers[register_address] ^
                (32'h00000001 << bit_position);

        end

    endtask

    task capture_fault;

        begin

            #1;

            verify(pc === (reference_cycle * 4),
                   "Correct faulting PC");

            verify(instruction === image[reference_cycle],
                   "Correct faulting instruction");

            verify(diagnostic_fault === 1'b1,
                   "Immediate GlassBox detection");

            verify(cpu_halt === 1'b1,
                   "Immediate CPU halt");

            verify(record_valid === 1'b0,
                   "Recorder empty before capture");

            verify(dut.protected_rd_write === 1'b0,
                   "Register write blocked");

            verify(dut.protected_mem_write === 1'b0,
                   "Memory write blocked");

            blocked_at_detection =
                (dut.protected_rd_write === 1'b0) &&
                (dut.protected_mem_write === 1'b0) &&
                (cpu_halt === 1'b1);

            @(posedge clk);

            #1;

            verify(record_valid === 1'b1,
                   "Fault record captured");

            verify(diagnostic_fault === 1'b1,
                   "Diagnostic fault retained");

            verify(cpu_halt === 1'b1,
                   "CPU halt retained");

            verify(fault_pc === (reference_cycle * 4),
                   "Recorded fault PC");

            verify(fault_instruction === image[reference_cycle],
                   "Recorded fault instruction");

            verify(fault_cycle === reference_cycle,
                   "Recorded detection cycle");

            verify(fault_phase === reference_cycle[2:0],
                   "Recorded epoch phase");

            verify(pc === (reference_cycle * 4),
                   "PC frozen");

            verify(dut.u_glassbox.cycle_count === reference_cycle,
                   "Diagnostic counter frozen");

            saved_record = complete_record;

            repeat (3) begin

                @(posedge clk);

                #1;

                verify(complete_record === saved_record,
                       "Fault record retention");

                verify(cpu_halt === 1'b1,
                       "CPU remains halted");

                verify(pc === (reference_cycle * 4),
                       "Faulting PC retained");

            end

        end

    endtask

    task calculate_expected_record;

        begin

            if ((detect_cycle >> EPOCH_BITS) ==
                (validation_cycle >> EPOCH_BITS)) begin

                expected_history = CURRENT;

                expected_window =
                    detect_cycle -
                    ((validation_cycle >> EPOCH_BITS) << EPOCH_BITS);

                expected_valid = 1;

                if (expected_window == 1)
                    expected_status = EXACT_INTERVAL;
                else
                    expected_status = COARSE_INTERVAL;

            end

            else if ((detect_cycle >> EPOCH_BITS) ==
                     ((validation_cycle >> EPOCH_BITS) + 1)) begin

                expected_history = PREVIOUS;

                expected_window =
                    detect_cycle -
                    ((validation_cycle >> EPOCH_BITS) << EPOCH_BITS);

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
                target_register,
                1'b1,
                1'b0,
                expected_history,
                expected_window,
                expected_status,
                expected_valid
            };

        end

    endtask

    task run_control;

        integer c;
        integer control_errors_before;

        begin

            control_errors_before = errors;

            control_alarm = 0;
            control_ok = 0;

            load_program(detect_cycle + 1);

            for (c = 0; c <= detect_cycle; c = c + 1) begin

                #1;

                if ((fault === 1'b1) ||
                    (cpu_halt === 1'b1) ||
                    (diagnostic_fault === 1'b1) ||
                    (record_valid === 1'b1)) begin

                    control_alarm = 1;

                end

                execute_cycle;

            end

            check_register(target_register, 32'd10);
            check_register(destination, 32'd11);

            verify(record_valid === 1'b0,
                   "Control record remains empty");

            verify(diagnostic_fault === 1'b0,
                   "Control diagnostic remains inactive");

            if ((fault === 1'b1) ||
                (cpu_halt === 1'b1) ||
                (diagnostic_fault === 1'b1) ||
                (record_valid === 1'b1)) begin

                control_alarm = 1;

            end

            if (control_alarm)
                false_positives = false_positives + 1;

            if ((errors == control_errors_before) &&
                (control_alarm == 0)) begin

                control_pass = control_pass + 1;
                control_ok = 1;

            end
            else begin

                control_fail = control_fail + 1;
                control_ok = 0;

            end

        end

    endtask

    task run_injection;

        integer c;

        begin

            detected = 0;
            bounded = 0;
            contained = 0;

            protected_writeback = 0;
            silent_corruption = 0;
            early_alarm = 0;
            blocked_at_detection = 0;

            measured_latency = -1;
            measured_window = -1;
            actual_detection = -1;

            lower_bound = -1;
            upper_bound = -1;

            load_program(detect_cycle + 1);

            for (c = 0; c < inject_cycle; c = c + 1)
                execute_cycle;

            check_register(target_register, 32'd10);
            check_register(destination, 32'd10);

            verify(reference_cycle === inject_cycle,
                   "Correct injection cycle");

            inject_register_fault(target_register, target_bit);

            #1;

            verify(
                dut.u_regfile.registers[target_register] ===
                (32'd10 ^ (32'd1 << target_bit)),
                "Successful register bit flip"
            );

            for (c = inject_cycle; c < detect_cycle; c = c + 1) begin

                #1;

                if ((fault === 1'b1) ||
                    (cpu_halt === 1'b1) ||
                    (diagnostic_fault === 1'b1) ||
                    (record_valid === 1'b1)) begin

                    early_alarm = 1;

                end

                execute_cycle;

            end

            if (early_alarm)
                unexpected_alarms = unexpected_alarms + 1;

            verify(reference_cycle === detect_cycle,
                   "Correct detection cycle");

            capture_fault;

            experiments = experiments + 1;

            if (record_valid === 1'b1)
                actual_detection = fault_cycle;

            if ((record_valid === 1'b1) &&
                (diagnostic_fault === 1'b1) &&
                (fault_rs1_error === 1'b1) &&
                (fault_rs1 === target_register) &&
                (fault_cycle === detect_cycle)) begin

                detected = 1;

                detected_faults = detected_faults + 1;

                measured_latency = fault_cycle - inject_cycle;

                total_latency = total_latency + measured_latency;

            end

            verify(detected === 1'b1,
                   "Injected register fault detected");

            if ((cpu_halt === 1'b1) &&
                (blocked_at_detection === 1'b1) &&
                (dut.u_regfile.registers[destination] === 32'd10)) begin

                protected_writeback = 1;

            end
            else begin

                protection_failures = protection_failures + 1;

            end

            verify(protected_writeback === 1'b1,
                   "Corrupted writeback prevented");

            if ((fault === 1'b0) &&
                (cpu_halt === 1'b0) &&
                (diagnostic_fault === 1'b0) &&
                (record_valid === 1'b0) &&
                (early_alarm === 1'b0) &&
                (control_ok === 1'b1) &&
                ((^dut.u_regfile.registers[destination]) !== 1'bx) &&
                (dut.u_regfile.registers[destination] != 32'd11)) begin

                silent_corruption = 1;

                silent_corruptions = silent_corruptions + 1;

            end

            if (detected &&
                (fault_rs1_window_valid === 1'b1) &&
                ((^fault_rs1_window) !== 1'bx) &&
                (fault_rs1_window != 0)) begin

                bounded = 1;

                bounded_results = bounded_results + 1;

                measured_window = fault_rs1_window;

                upper_bound = fault_cycle;
                lower_bound = upper_bound - measured_window;

                total_window = total_window + measured_window;

                if ((fault_cycle >= inject_cycle) &&
                    ((fault_cycle - inject_cycle) < measured_window)) begin

                    contained = 1;

                    containment_pass = containment_pass + 1;

                end
                else begin

                    containment_fail = containment_fail + 1;

                end

                verify(contained === 1'b1,
                       "Temporal containment verification");

                if (fault_rs1_status === EXACT_INTERVAL)
                    exact_results = exact_results + 1;

                if (fault_rs1_status === COARSE_INTERVAL)
                    coarse_results = coarse_results + 1;

                if (fault_rs1_history === CURRENT)
                    current_results = current_results + 1;

                if (fault_rs1_history === PREVIOUS)
                    previous_results = previous_results + 1;

            end

            else if (detected &&
                     (fault_rs1_window_valid === 1'b0) &&
                     (fault_rs1_status === NO_HISTORY)) begin

                unavailable_results = unavailable_results + 1;

            end

            else if (detected) begin

                invalid_records = invalid_records + 1;

            end

            calculate_expected_record;

            verify(rs1_record === expected_rs1_record,
                   "Diagnostic reference model");

            verify(rs2_record === 18'b0,
                   "No unintended RS2 fault");

            verify(fault_pc === (detect_cycle * 4),
                   "Detection PC verification");

        end

    endtask

    initial begin

        checks = 0;
        passed = 0;
        errors = 0;

        experiments = 0;
        detected_faults = 0;

        bounded_results = 0;
        unavailable_results = 0;

        containment_pass = 0;
        containment_fail = 0;

        total_latency = 0;
        total_window = 0;

        false_positives = 0;
        control_pass = 0;
        control_fail = 0;

        exact_results = 0;
        coarse_results = 0;

        current_results = 0;
        previous_results = 0;

        silent_corruptions = 0;
        protection_failures = 0;
        invalid_records = 0;
        unexpected_alarms = 0;

        reference_cycle = 0;

        rst = 1;
        prog_mode = 1;
        prog_we = 0;
        prog_addr = 0;
        prog_data = 0;

        $readmemh(
            "fault_dataset.mem",
            dataset
        );

        for (trial = 0; trial < TOTAL_TRIALS; trial = trial + 1) begin

            if ((^dataset[trial]) === 1'bx) begin

                $display("INVALID OR MISSING DATASET VECTOR %0d",
                         trial + 1);

                $finish;

            end

        end

        csv_file = $fopen(
            "glassbox_campaign_results.csv",
            "w"
        );

        if (csv_file == 0) begin

            $display("ERROR: CSV FILE CREATION FAILED");
            $finish;

        end

        $fdisplay(csv_file,
            "trial,register,bit,write_cycle,validation_cycle,injection_cycle,scheduled_detection,actual_detection,latency,detected,bounded,window,lower_bound,upper_bound,contained,history,status,writeback_protected,silent_corruption,control_pass,false_positive,early_alarm,errors");

        repeat (3)
            @(posedge clk);

        #1;

        $display("========================================");
        $display("GLASSBOX AUTOMATED RESEARCH CAMPAIGN");
        $display("========================================");
        $display("ARCHITECTURE E");
        $display("TOTAL INJECTIONS = %0d", TOTAL_TRIALS);
        $display("TOTAL CONTROLS = %0d", TOTAL_TRIALS);
        $display("========================================");

        for (trial = 0; trial < TOTAL_TRIALS; trial = trial + 1) begin

            target_register = dataset[trial][44:40];
            target_bit = dataset[trial][36:32];

            write_cycle = dataset[trial][31:24];
            validation_cycle = dataset[trial][23:16];
            inject_cycle = dataset[trial][15:8];
            detect_cycle = dataset[trial][7:0];

            if ((dataset[trial][47:45] != 0) ||
                (dataset[trial][39:37] != 0) ||
                (target_register == 0) ||
                (write_cycle >= validation_cycle) ||
                (validation_cycle >= inject_cycle) ||
                (inject_cycle >= detect_cycle) ||
                (detect_cycle > 62)) begin

                $display("INVALID DATASET ENTRY %0d",
                         trial + 1);

                $fclose(csv_file);

                $finish;

            end

            errors_before = errors;

            build_program;

            run_control;

            run_injection;

            trial_errors = errors - errors_before;

            $fdisplay(csv_file,
                "%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%03b,%03b,%0d,%0d,%0d,%0d,%0d,%0d",
                trial + 1,
                target_register,
                target_bit,
                write_cycle,
                validation_cycle,
                inject_cycle,
                detect_cycle,
                actual_detection,
                measured_latency,
                detected,
                bounded,
                measured_window,
                lower_bound,
                upper_bound,
                contained,
                fault_rs1_history,
                fault_rs1_status,
                protected_writeback,
                silent_corruption,
                control_ok,
                control_alarm,
                early_alarm,
                trial_errors
            );

            if (((trial + 1) % 256) == 0) begin

                $display("PROGRESS = %0d / %0d | DETECTED = %0d | BOUNDED = %0d | ERRORS = %0d",
                         trial + 1,
                         TOTAL_TRIALS,
                         detected_faults,
                         bounded_results,
                         errors);

                $fflush(csv_file);

            end

        end

        $fclose(csv_file);

        $display("========================================");
        $display("GLASSBOX RESEARCH CAMPAIGN RESULTS");
        $display("========================================");

        $display("TOTAL EXPERIMENTS       = %0d", experiments);
        $display("DETECTED FAULTS         = %0d", detected_faults);
        $display("BOUNDED RESULTS         = %0d", bounded_results);
        $display("UNAVAILABLE RESULTS     = %0d", unavailable_results);
        $display("EXACT RESULTS           = %0d", exact_results);
        $display("COARSE RESULTS          = %0d", coarse_results);
        $display("CURRENT EPOCH RESULTS   = %0d", current_results);
        $display("PREVIOUS EPOCH RESULTS  = %0d", previous_results);
        $display("CONTAINMENT PASS        = %0d", containment_pass);
        $display("CONTAINMENT FAIL        = %0d", containment_fail);
        $display("CONTROL PASS            = %0d", control_pass);
        $display("CONTROL FAIL            = %0d", control_fail);
        $display("FALSE POSITIVES         = %0d", false_positives);
        $display("SILENT CORRUPTIONS      = %0d", silent_corruptions);
        $display("PROTECTION FAILURES     = %0d", protection_failures);
        $display("INVALID RECORDS         = %0d", invalid_records);
        $display("UNEXPECTED EARLY ALARMS = %0d", unexpected_alarms);
        $display("TOTAL CHECKS            = %0d", checks);
        $display("PASSED CHECKS           = %0d", passed);
        $display("FAILED CHECKS           = %0d", errors);

        $display("========================================");
        $display("RESEARCH PERFORMANCE METRICS");
        $display("========================================");

        if (experiments > 0) begin

            $display("DETECTION COVERAGE = %0.4f%%",
                     100.0 * detected_faults / experiments);

            $display("FALSE POSITIVE RATE = %0.4f%%",
                     100.0 * false_positives / experiments);

            $display("OBSERVED SDC RATE = %0.4f%%",
                     100.0 * silent_corruptions / experiments);

            $display("WRITEBACK PROTECTION RATE = %0.4f%%",
                     100.0 * (experiments - protection_failures)
                     / experiments);

        end

        if (detected_faults > 0) begin

            $display("LOCALIZATION AVAILABILITY = %0.4f%%",
                     100.0 * bounded_results / detected_faults);

            $display("HISTORY EXPIRATION RATE = %0.4f%%",
                     100.0 * unavailable_results / detected_faults);

            $display("AVERAGE DETECTION LATENCY = %0.4f CYCLES",
                     1.0 * total_latency / detected_faults);

        end

        if (bounded_results > 0) begin

            $display("CONTAINMENT ACCURACY = %0.4f%%",
                     100.0 * containment_pass / bounded_results);

            $display("AVERAGE WINDOW WIDTH = %0.4f CYCLES",
                     1.0 * total_window / bounded_results);

            $display("EXACT LOCALIZATION RATE = %0.4f%%",
                     100.0 * exact_results / bounded_results);

        end

        $display("========================================");

        if ((errors == 0) &&
            (experiments == TOTAL_TRIALS) &&
            (detected_faults == TOTAL_TRIALS) &&
            (control_pass == TOTAL_TRIALS) &&
            (containment_fail == 0) &&
            (false_positives == 0) &&
            (silent_corruptions == 0) &&
            (protection_failures == 0) &&
            (invalid_records == 0) &&
            (unexpected_alarms == 0) &&
            ((bounded_results + unavailable_results)
             == TOTAL_TRIALS)) begin

            $display("GLASSBOX FAULT CAMPAIGN PASSED");
            $display("REGISTER FAULT DETECTION VERIFIED");
            $display("TEMPORAL LOCALIZATION VERIFIED");
            $display("TEMPORAL CONTAINMENT VERIFIED");
            $display("WRITEBACK PROTECTION VERIFIED");
            $display("FAULT RETENTION VERIFIED");
            $display("FAULT FREE CONTROLS VERIFIED");
            $display("CSV GENERATION COMPLETED");

        end
        else begin

            $display("GLASSBOX FAULT CAMPAIGN FAILED");

        end

        $display("========================================");

        $finish;

    end

endmodule