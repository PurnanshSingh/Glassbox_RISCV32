`timescale 1ns / 1ps

module rv32_d_tb #(
    parameter RUN_CAMPAIGN = 1,
    parameter DATASET_FILE = "fault_dataset.mem",
    parameter RESULTS_FILE = "rv32_d_campaign_results.csv"
);
    localparam MODE = 3;
    localparam NAME = "RV32_D";

    `include "rv32_bcd_cases.vh"

    rv32_d #(.EPOCH_BITS(EPOCH_BITS)) dut (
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

    localparam TRIALS = 7936;
    reg [47:0] vectors [0:TRIALS-1];

    task run_campaign;
        integer k, fd, initial_errors;
        reg [47:0] v;
        begin
            initial_errors = errors;
            $readmemh(DATASET_FILE, vectors);
            for (k = 0; k < TRIALS; k = k + 1) begin
                v = vectors[k];
                if ((^v) === 1'bx || v[47:40] < 1 || v[47:40] > 31 ||
                    v[39:32] > 31 || v[31:24] >= v[23:16] ||
                    v[23:16] >= v[15:8] || v[15:8] >= v[7:0] || v[7:0] > 62) begin
                    $display("FAIL RV32_D missing or invalid vector %0d in %0s", k+1, DATASET_FILE);
                    $finish;
                end
            end
            fd = $fopen(RESULTS_FILE, "w");
            if (!fd) begin
                $display("FAIL RV32_D cannot write %0s", RESULTS_FILE);
                $finish;
            end
            $fdisplay(fd, "trial,register,bit,write_cycle,validation_cycle,injection_cycle,scheduled_detection,actual_detection,latency,detected,bounded,window,lower_bound,upper_bound,contained,history,status,writeback_protected,silent_corruption,control_pass,false_positive,early_alarm,errors");
            campaign_detected = 0;
            campaign_bounded = 0;
            campaign_contained = 0;
            campaign_controls = 0;
            for (k = 0; k < TRIALS; k = k + 1) begin
                paired_trial(fd, k+1, vectors[k]);
                if ((k+1) % 1024 == 0 || k+1 == TRIALS) begin
                    $display("RV32_D campaign %0d/%0d errors=%0d", k+1, TRIALS, errors-initial_errors);
                    $fflush(fd);
                end
            end
            $fclose(fd);
            verify(campaign_detected == TRIALS && campaign_controls == TRIALS &&
                   campaign_contained == campaign_bounded, "Campaign totals");
            $display("RV32_D campaign trials=%0d controls=%0d detected=%0d bounded=%0d contained=%0d unavailable=%0d errors=%0d",
                     TRIALS, campaign_controls, campaign_detected, campaign_bounded,
                     campaign_contained, campaign_detected-campaign_bounded, errors-initial_errors);
            $display("RV32_D results %0s", RESULTS_FILE);
        end
    endtask

    task check_variant;
        begin
            clear_image;
            image[0] = 32'h00a00293;
            image[2] = 32'h00128513;
            load_program(2);
            execute_cycle;
            dut.u_core.u_monitor.g_epoch.history[5] =
                dut.u_core.u_monitor.g_epoch.history[5] ^ 2'b10;
            execute_cycle;
            flip(5, 2);
            capture(5, 0);
            verify(!fault_rs1_metadata_error && !fault_rs1_window_valid &&
                   fault_rs1_status == NO_HISTORY, "Unprotected metadata loss");
            if (RUN_CAMPAIGN && errors == 0)
                run_campaign;
        end
    endtask
endmodule
