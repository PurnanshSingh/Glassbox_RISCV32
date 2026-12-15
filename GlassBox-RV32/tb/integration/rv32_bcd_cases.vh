    localparam EPOCH_BITS = 3;

    localparam UNKNOWN  = 3'b000;
    localparam PREVIOUS = 3'b011;
    localparam CURRENT  = 3'b101;

    localparam NO_FAULT        = 3'b000;
    localparam EXACT_INTERVAL  = 3'b001;
    localparam COARSE_INTERVAL = 3'b010;
    localparam NO_HISTORY      = 3'b011;
    localparam OLDER = 3'b110;
    localparam WIDTH = MODE == 3 ? EPOCH_BITS+1 : 32;

    localparam NOP = 32'h00000013;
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

    wire [WIDTH-1:0] fault_rs1_window;
    wire [WIDTH-1:0] fault_rs2_window;

    wire [2:0] fault_rs1_status;
    wire [2:0] fault_rs2_status;

    wire fault_rs1_window_valid;
    wire fault_rs2_window_valid;

    reg [31:0] image [0:63];
    integer checks, errors, cycle;
    integer experiments, detected, bounded, contained;
    integer i, j;

    wire [31:0] window1 = fault_rs1_window;
    wire [31:0] window2 = fault_rs2_window;
    wire [191:0] snapshot = {
        record_valid, fault_cycle, fault_pc, fault_instruction, fault_phase,
        fault_rs1, fault_rs1_error, fault_rs1_metadata_error, fault_rs1_history,
        window1, fault_rs1_status, fault_rs1_window_valid,
        fault_rs2, fault_rs2_error, fault_rs2_metadata_error, fault_rs2_history,
        window2, fault_rs2_status, fault_rs2_window_valid
    };
    reg [191:0] saved;

    task verify;
        input condition;
        input [639:0] label;
        begin
            checks = checks + 1;
            if (condition !== 1'b1) begin
                errors = errors + 1;
                $display("FAIL %s %0s cycle=%0d pc=%h instr=%h windows=%0d,%0d",
                         NAME, label, cycle, pc, instruction, window1, window2);
            end
        end
    endtask

    task tick;
        begin
            #4 clk = 1;
            #5 clk = 0;
            #1;
        end
    endtask

    task clear_image;
        integer k;
        begin
            for (k = 0; k < 64; k = k+1)
                image[k] = NOP;
        end
    endtask

    task load_program;
        input integer last;
        integer k;
        begin
            cycle = 0;
            prog_mode = 1;
            prog_we = 1;
            for (k = 0; k <= last; k = k+1) begin
                prog_addr = k * 4;
                prog_data = image[k];
                tick;
                verify(!prog_error, "Programming port accepted word");
            end
            prog_we = 0;
            prog_mode = 0;
            #1;
            verify(pc == 0 && !record_valid && snapshot == 0, "Clean program restart");
        end
    endtask

    task execute_cycle;
        begin
            #1;
            verify(!cpu_halt && !fault && !diagnostic_fault && !record_valid, "Clean execution");
            verify(pc == cycle*4 && instruction == image[cycle], "Instruction fetch");
            tick;
            cycle = cycle + 1;
        end
    endtask

    task flip;
        input [4:0] addr;
        input integer bit_index;
        begin
            dut.u_core.u_regfile.registers[addr] =
                dut.u_core.u_regfile.registers[addr] ^ (32'd1 << bit_index);
            #1;
        end
    endtask

    task capture;
        input [4:0] src1;
        input [4:0] src2;
        begin
            #1;
            verify(cpu_halt && fault && diagnostic_fault && !record_valid, "Fault before capture");
            verify(fault_code == (src1 != 0 ? 4'd3 : 4'd4), "Fault priority");
            verify(!dut.u_core.protected_rd_write && !dut.u_core.protected_mem_write,
                   "Block writeback and stores");
            tick;
            verify(record_valid && diagnostic_fault && cpu_halt, "Diagnostic record captured");
            verify(fault_cycle == cycle && fault_phase == cycle[2:0], "Fault timing");
            verify(fault_pc == cycle*4 && pc == fault_pc && fault_instruction == image[cycle],
                   "Faulting PC and instruction");
            verify(fault_rs1 == src1 && fault_rs2 == src2 &&
                   fault_rs1_error == (src1 != 0) && fault_rs2_error == (src2 != 0),
                   "Source identification");
            verify(!fault_rs1_metadata_error && !fault_rs2_metadata_error, "No metadata alarm");
            if (!src1)
                verify(!fault_rs1_window_valid && window1 == 0 && fault_rs1_status == NO_FAULT &&
                       fault_rs1_history == UNKNOWN, "RS1 record empty");
            if (!src2)
                verify(!fault_rs2_window_valid && window2 == 0 && fault_rs2_status == NO_FAULT &&
                       fault_rs2_history == UNKNOWN, "RS2 record empty");
        end
    endtask

    task check_interval;
        input integer port_num;
        input integer last_write;
        input integer last_checked;
        integer evidence, age;
        reg [31:0] expected;
        reg [2:0] history, status;
        reg available;
        begin
            evidence = MODE == 1 ? last_write : last_checked;
            age = cycle / 8 - evidence / 8;
            available = evidence >= 0 && (MODE != 3 || age < 2);
            history = !available ? UNKNOWN : age == 0 ? CURRENT : age == 1 ? PREVIOUS : OLDER;
            expected = !available ? 0 : cycle - (MODE == 3 ? (evidence / 8)*8 : evidence);
            status = !available ? NO_HISTORY : expected == 1 ? EXACT_INTERVAL : COARSE_INTERVAL;
            if (port_num == 1)
                verify({fault_rs1_window_valid, window1, fault_rs1_status, fault_rs1_history} ==
                       {available, expected, status, history}, "RS1 localization");
            else
                verify({fault_rs2_window_valid, window2, fault_rs2_status, fault_rs2_history} ==
                       {available, expected, status, history}, "RS2 localization");
        end
    endtask

    integer campaign_detected, campaign_bounded, campaign_contained, campaign_controls;
    wire alarm = fault || cpu_halt || diagnostic_fault || record_valid;

    task paired_trial;
        input integer fd;
        input integer trial_id;
        input [47:0] vector;
        integer start_errors, wc, vc, ic, dc;
        integer actual, latency, width, lower, upper;
        reg [4:0] src, pos, dst;
        reg control_ok, false_alarm, early, blocked, guarded, sdc;
        reg hit, valid, inside_window;
        reg [31:0] golden;
        begin
            start_errors = errors;
            src = vector[44:40];
            pos = vector[36:32];
            dst = src == 31 ? 30 : 31;
            wc = vector[31:24];
            vc = vector[23:16];
            ic = vector[15:8];
            dc = vector[7:0];

            clear_image;
            image[wc] = {12'd10, 5'd0, 3'b000, src, 7'b0010011};
            image[vc] = {12'd0, src, 3'b000, dst, 7'b0010011};
            image[dc] = {12'd1, src, 3'b000, dst, 7'b0010011};
            image[dc+1] = LOOP;

            load_program(dc+1);
            false_alarm = 0;
            while (cycle <= dc) begin
                if (alarm === 1'b1)
                    false_alarm = 1;
                execute_cycle;
            end
            if (alarm === 1'b1)
                false_alarm = 1;
            golden = dut.u_core.u_regfile.registers[dst];
            verify(!alarm && golden == 11 && dut.u_core.u_regfile.registers[src] == 10,
                   "Fault-free program result");
            control_ok = errors == start_errors && !false_alarm;

            load_program(dc+1);
            repeat (ic) execute_cycle;
            verify(dut.u_core.u_regfile.registers[src] == 10 &&
                   dut.u_core.u_regfile.registers[dst] == 10 &&
                   dut.u_core.u_monitor.cycle_count == ic, "Injection preconditions");
            flip(src, pos);
            verify(dut.u_core.u_regfile.registers[src] == (32'd10 ^ (32'd1 << pos)) &&
                   dut.u_core.u_regfile.parity[src] == (^32'd10), "Data-only bit flip");
            early = 0;
            while (cycle < dc) begin
                if (alarm === 1'b1)
                    early = 1;
                execute_cycle;
            end
            blocked = (cpu_halt === 1'b1) &&
                      (dut.u_core.protected_rd_write === 1'b0) &&
                      (dut.u_core.protected_mem_write === 1'b0);
            capture(src, 0);
            check_interval(1, wc, vc);
            actual = -1;
            if (record_valid === 1'b1)
                actual = fault_cycle;
            hit = (record_valid === 1'b1) && (diagnostic_fault === 1'b1) &&
                  (fault_rs1_error === 1'b1) && (fault_rs1 === src) && (fault_cycle === dc);
            guarded = blocked && (cpu_halt === 1'b1) &&
                      (dut.u_core.u_regfile.registers[dst] === 32'd10);
            sdc = control_ok && !early && (alarm === 1'b0) &&
                  ((^dut.u_core.u_regfile.registers[dst]) !== 1'bx) &&
                  (dut.u_core.u_regfile.registers[dst] != golden);
            verify(hit && guarded && !early && !sdc, "Detection and writeback protection");
            saved = snapshot;
            repeat (3) begin
                tick;
                verify(cpu_halt && snapshot == saved && pc == dc*4, "Stable first fault");
            end

            latency = hit ? actual-ic : -1;
            valid = hit && (fault_rs1_window_valid === 1'b1) &&
                    ((^window1) !== 1'bx) && window1 != 0;
            width = valid ? window1 : -1;
            upper = valid ? actual : -1;
            lower = valid ? actual-width : -1;
            inside_window = valid && ic > lower && ic <= upper;
            verify(!valid || inside_window, "Temporal containment");
            if (!valid)
                verify(hit && !fault_rs1_window_valid && fault_rs1_status == NO_HISTORY,
                       "Explicit expired history");

            campaign_controls = campaign_controls + control_ok;
            campaign_detected = campaign_detected + hit;
            campaign_bounded = campaign_bounded + valid;
            campaign_contained = campaign_contained + inside_window;
            $fdisplay(fd, "%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%03b,%03b,%0d,%0d,%0d,%0d,%0d,%0d",
                      trial_id, src, pos, wc, vc, ic, dc, actual, latency, hit, valid,
                      width, lower, upper, inside_window, fault_rs1_history, fault_rs1_status,
                      guarded, sdc, control_ok, false_alarm, early, errors-start_errors);
        end
    endtask

    initial begin
        clk = 0;
        rst = 1;
        prog_mode = 0;
        prog_we = 0;
        prog_addr = 0;
        prog_data = 0;
        cycle = 0;
        checks = 0;
        errors = 0;
        experiments = 0;
        detected = 0;
        bounded = 0;
        contained = 0;
        tick;
        verify(pc == 0 && !cpu_halt && snapshot == 0, "Reset");
        rst = 0;

        clear_image;
        image[0] = 32'h00500093;
        image[1] = 32'h00a00113;
        image[2] = 32'h002081b3;
        image[3] = 32'h00302023;
        image[4] = 32'h00002203;
        image[5] = LOOP;
        load_program(5);
        repeat (5) execute_cycle;
        repeat (10) begin
            tick;
            verify(pc == 20 && !cpu_halt && !record_valid, "JAL loop");
        end
        verify(dut.u_core.u_regfile.registers[3] == 15 && dut.u_core.u_dmem.memory[0] == 15 &&
               dut.u_core.u_regfile.registers[4] == 15, "ADD, SW and LW results");

        clear_image;
        image[0] = 32'h00a00293;
        image[1] = 32'h00700513;
        image[12] = 32'h00028393;
        image[19] = 32'h00500093;
        image[21] = 32'h00128513;
        load_program(21);
        repeat (18) execute_cycle;
        flip(5, 3);
        repeat (3) execute_cycle;
        capture(5, 0);
        check_interval(1, 0, 12);
        verify(dut.u_core.u_regfile.registers[10] == 7, "Writeback suppressed");
        verify(dut.u_core.u_regfile.registers[1] == 5, "Unused RS2 ignored");
        $display("%s write=0 checked=12 flip=18 detection=%0d window=%0d", NAME, fault_cycle, window1);
        saved = snapshot;
        flip(5, 3);
        repeat (32) begin
            tick;
            verify(snapshot == saved && pc == 84 && cpu_halt, "First record retained");
        end

        clear_image;
        image[0] = 32'h00a00293;
        image[1] = 32'h00900313;
        image[7] = 32'h005003b3;
        image[8] = 32'h00628533;
        load_program(8);
        repeat (8) execute_cycle;
        flip(5, 31);
        flip(6, 0);
        capture(5, 6);
        check_interval(1, 0, 7);
        check_interval(2, 1, 1);

        clear_image;
        image[0] = 32'h00a00293;
        image[1] = 32'h00502023;
        image[2] = 32'h01500293;
        image[3] = 32'h00502023;
        load_program(3);
        repeat (3) execute_cycle;
        flip(5, 0);
        capture(0, 5);
        check_interval(2, 2, 2);
        verify(dut.u_core.u_dmem.memory[0] == 10, "Bad store data blocked");

        clear_image;
        image[0] = 32'h00a00293;
        image[1] = 32'h00000313;
        image[2] = 32'h00532023;
        load_program(2);
        repeat (2) execute_cycle;
        flip(6, 2);
        capture(6, 0);
        check_interval(1, 1, 1);
        verify(dut.u_core.u_dmem.memory[1] == 0, "Bad store address blocked");

        clear_image;
        image[0] = 32'h00128513;
        load_program(0);
        flip(5, 0);
        capture(5, 0);
        check_interval(1, -1, -1);

        clear_image;
        image[0] = 32'h00a00293;
        image[40] = 32'h00128513;
        load_program(40);
        repeat (40) execute_cycle;
        flip(5, 23);
        capture(5, 0);
        check_interval(1, 0, 0);

        clear_image;
        image[0] = 32'h02a00093;
        image[1] = 32'h00102023;
        image[2] = 32'h00700113;
        image[3] = 32'h00002103;
        load_program(3);
        repeat (3) execute_cycle;
        dut.u_core.u_dmem.memory[0] = dut.u_core.u_dmem.memory[0] ^ 32'd1;
        tick;
        verify(cpu_halt && fault_code == 8 && !record_valid && !diagnostic_fault &&
               dut.u_core.u_regfile.registers[2] == 7, "Memory parity fault isolated");

        image[0] = 32'h00000000;
        load_program(0);
        tick;
        verify(fault && fault_code == 2 && !record_valid, "Illegal instruction isolated");
        image[0] = 32'h00000073;
        load_program(0);
        tick;
        verify(ecall && cpu_halt && !record_valid, "ECALL isolated");
        image[0] = 32'h00100073;
        load_program(0);
        tick;
        verify(ebreak && cpu_halt && !record_valid, "EBREAK isolated");

        clear_image;
        image[0] = 32'h00a00293;
        image[1] = 32'h00b00313;
        image[15] = 32'h006283b3;
        image[16] = 32'h00500013;
        image[17] = 32'h00628533;
        load_program(17);
        repeat (17) execute_cycle;
        flip(5, 10);
        flip(6, 20);
        capture(5, 6);
        check_interval(1, 0, 15);
        check_interval(2, 1, 15);
        verify(dut.u_core.u_regfile.registers[7] == 21, "Both source reads at epoch boundary");

        clear_image;
        image[0] = 32'h00a00293;
        image[9] = 32'h01400293;
        image[11] = 32'h00128513;
        load_program(11);
        execute_cycle;
        flip(5, 10);
        repeat (10) execute_cycle;
        verify(dut.u_core.u_regfile.registers[5] == 20, "Clean overwrite replaces latent error");
        flip(5, 2);
        capture(5, 0);
        check_interval(1, 9, 9);

        for (i = 1; i <= 31; i = i + 1) begin
            clear_image;
            image[0] = {12'd10, 5'd0, 3'd0, i[4:0], 7'b0010011};
            image[1] = {12'd1, i[4:0], 3'd0, 5'd10, 7'b0010011};
            load_program(1);
            execute_cycle;
            flip(i, 0);
            capture(i, 0);
            check_interval(1, 0, 0);
        end

        for (i = 0; i < 32; i = i+1) begin
            clear_image;
            image[0] = 32'h00a00293;
            image[1] = 32'h00528533;
            load_program(1);
            execute_cycle;
            flip(5, i);
            capture(5, 5);
            check_interval(1, 0, 0);
            check_interval(2, 0, 0);
        end

        for (i = 1; i <= 16; i = i+1) begin
            for (j = 1; j <= i; j = j+1) begin
                clear_image;
                image[0] = 32'h00a00293;
                image[i] = 32'h00128513;
                image[i+1] = LOOP;
                load_program(i+1);
                repeat (j) execute_cycle;
                flip(5, 3);
                repeat (i-j) execute_cycle;
                capture(5, 0);
                check_interval(1, 0, 0);
                experiments = experiments + 1;
                if (record_valid && fault_rs1_error && fault_rs1 == 5 && fault_cycle == i)
                    detected = detected + 1;
                if (fault_rs1_window_valid) begin
                    bounded = bounded + 1;
                    if (fault_cycle >= j && fault_cycle - j < window1)
                        contained = contained + 1;
                end
            end
        end

        verify(experiments == 136 && detected == 136, "Detection count");
        verify(bounded == (MODE == 3 ? 120 : 136) && contained == bounded, "Window containment");
        check_variant;
        rst = 1;
        tick;
        verify(!cpu_halt && !record_valid && !fault && snapshot == 0, "Reset after fault");
        rst = 0;
        clear_image;
        image[0] = 32'h00500093;
        image[1] = LOOP;
        load_program(1);
        execute_cycle;
        verify(dut.u_core.u_regfile.registers[1] == 5 && !cpu_halt, "CPU recovered");
        $display("%s experiments=%0d detected=%0d bounded=%0d contained=%0d unavailable=%0d",
                 NAME, experiments, detected, bounded, contained, experiments-bounded);
        if (errors == 0)
            $display("PASS %s checks=%0d", NAME, checks);
        else
            $display("FAIL %s checks=%0d errors=%0d", NAME, checks, errors);
        $finish;
    end
