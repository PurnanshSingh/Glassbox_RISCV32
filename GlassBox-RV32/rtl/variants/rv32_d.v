`timescale 1ns / 1ps

module rv32_d #(
    parameter IMEM_ADDR_WIDTH = 8,
    parameter EPOCH_BITS = 3,
    parameter INIT_FILE = ""
)(
    input wire clk,
    input wire rst,

    input wire prog_mode,
    input wire prog_we,
    input wire [31:0] prog_addr,
    input wire [31:0] prog_data,

    output wire prog_error,

    output wire [31:0] pc,
    output wire [31:0] instruction,
    output wire [31:0] alu_result,
    output wire [31:0] writeback_data,

    output wire fault,
    output wire [3:0] fault_code,
    output wire cpu_halt,
    output wire [3:0] diagnostic_code,

    output wire ecall,
    output wire ebreak,

    output wire diagnostic_fault,
    output wire record_valid,

    output wire [31:0] fault_cycle,
    output wire [31:0] fault_pc,
    output wire [31:0] fault_instruction,

    output wire [EPOCH_BITS-1:0] fault_phase,

    output wire [4:0] fault_rs1,
    output wire [4:0] fault_rs2,

    output wire fault_rs1_error,
    output wire fault_rs2_error,

    output wire fault_rs1_metadata_error,
    output wire fault_rs2_metadata_error,

    output wire [2:0] fault_rs1_history,
    output wire [2:0] fault_rs2_history,

    output wire [EPOCH_BITS:0] fault_rs1_window,
    output wire [EPOCH_BITS:0] fault_rs2_window,

    output wire [2:0] fault_rs1_status,
    output wire [2:0] fault_rs2_status,

    output wire fault_rs1_window_valid,
    output wire fault_rs2_window_valid
);

    rv32_bcd_core #(
        .MODE(3),
        .IMEM_ADDR_WIDTH(IMEM_ADDR_WIDTH),
        .EPOCH_BITS(EPOCH_BITS),
        .INIT_FILE(INIT_FILE)
    ) u_core (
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

endmodule
