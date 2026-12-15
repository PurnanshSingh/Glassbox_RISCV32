`timescale 1ns / 1ps

module rv32_c_tb;
    localparam MODE = 2;
    localparam NAME = "RV32_C";

    `include "rv32_bcd_cases.vh"

    rv32_c #(.EPOCH_BITS(EPOCH_BITS)) dut (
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

    task check_variant;
        begin
            clear_image;
            image[0] = 32'h00a00293;
            image[2] = 32'h00128513;
            load_program(2);
            execute_cycle;
            dut.u_core.u_monitor.cycle_count = 32'hffffffff;
            execute_cycle;
            flip(5, 2);
            tick;
            verify(record_valid && fault_cycle == 0 && !fault_rs1_window_valid &&
                   fault_rs1_status == NO_HISTORY, "Stale timestamp invalidated at wrap");
        end
    endtask
endmodule
