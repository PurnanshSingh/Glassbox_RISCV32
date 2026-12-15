`timescale 1ns / 1ps

module glassbox_engine #(
    parameter EPOCH_BITS = 3
)(
    input wire clk,
    input wire rst,
    input wire enable,

    input wire [31:0] pc,
    input wire [31:0] instruction,

    input wire [4:0] rs1,
    input wire [4:0] rs2,
    input wire [4:0] rd,

    input wire rs1_used,
    input wire rs2_used,

    input wire rs1_error,
    input wire rs2_error,

    input wire rd_write,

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

    wire [EPOCH_BITS-1:0] phase;
    wire epoch_end;

    wire [2:0] rs1_history;
    wire [2:0] rs2_history;

    wire rs1_metadata_error;
    wire rs2_metadata_error;

    wire [EPOCH_BITS:0] rs1_window_cycles;
    wire [EPOCH_BITS:0] rs2_window_cycles;

    wire [2:0] rs1_localization_status;
    wire [2:0] rs2_localization_status;

    wire rs1_window_valid;
    wire rs2_window_valid;

    wire rs1_active;
    wire rs2_active;

    wire rs1_fault_detected;
    wire rs2_fault_detected;

    wire rs1_metadata_fault;
    wire rs2_metadata_fault;

    wire capture_pending;
    wire engine_enable;

    reg [31:0] cycle_count;

    assign rs1_active = enable &&
                        !rst &&
                        !record_valid &&
                        rs1_used &&
                        (rs1 != 5'd0);

    assign rs2_active = enable &&
                        !rst &&
                        !record_valid &&
                        rs2_used &&
                        (rs2 != 5'd0);

    assign rs1_fault_detected = rs1_active &&
                                rs1_error;

    assign rs2_fault_detected = rs2_active &&
                                rs2_error;

    assign rs1_metadata_fault = rs1_active &&
                                rs1_metadata_error;

    assign rs2_metadata_fault = rs2_active &&
                                rs2_metadata_error;

    assign capture_pending = rs1_fault_detected ||
                             rs2_fault_detected ||
                             rs1_metadata_fault ||
                             rs2_metadata_fault;

    assign diagnostic_fault = capture_pending ||
                              record_valid;

    assign engine_enable = enable &&
                           !record_valid &&
                           !capture_pending;

    assign fault_cycle = record_valid ?
                         cycle_count : 32'b0;

    always @(posedge clk) begin

        if (rst)
            cycle_count <= 32'b0;

        else if (engine_enable)
            cycle_count <= cycle_count + 32'd1;

    end

    epoch_counter #(
        .EPOCH_BITS(EPOCH_BITS)
    ) u_epoch_counter (
        .clk(clk),
        .rst(rst),
        .enable(engine_enable),
        .phase(phase),
        .epoch_end(epoch_end)
    );

    integrity_history u_integrity_history (
        .clk(clk),
        .rst(rst),
        .enable(engine_enable),
        .epoch_end(epoch_end),
        .rs1(rs1),
        .rs2(rs2),
        .rd(rd),
        .rs1_used(rs1_active),
        .rs2_used(rs2_active),
        .rs1_error(rs1_error),
        .rs2_error(rs2_error),
        .rd_write(rd_write),
        .rs1_history(rs1_history),
        .rs2_history(rs2_history),
        .rs1_metadata_error(rs1_metadata_error),
        .rs2_metadata_error(rs2_metadata_error)
    );

    temporal_localizer #(
        .EPOCH_BITS(EPOCH_BITS)
    ) u_rs1_localizer (
        .phase(phase),
        .history(rs1_history),
        .fault_detected(rs1_fault_detected),
        .metadata_error(rs1_metadata_fault),
        .window_cycles(rs1_window_cycles),
        .localization_status(rs1_localization_status),
        .window_valid(rs1_window_valid)
    );

    temporal_localizer #(
        .EPOCH_BITS(EPOCH_BITS)
    ) u_rs2_localizer (
        .phase(phase),
        .history(rs2_history),
        .fault_detected(rs2_fault_detected),
        .metadata_error(rs2_metadata_fault),
        .window_cycles(rs2_window_cycles),
        .localization_status(rs2_localization_status),
        .window_valid(rs2_window_valid)
    );

    fault_recorder #(
        .EPOCH_BITS(EPOCH_BITS)
    ) u_fault_recorder (
        .clk(clk),
        .rst(rst),
        .pc(pc),
        .instruction(instruction),
        .phase(phase),
        .rs1(rs1),
        .rs2(rs2),
        .rs1_used(rs1_active),
        .rs2_used(rs2_active),
        .rs1_error(rs1_fault_detected),
        .rs2_error(rs2_fault_detected),
        .rs1_metadata_error(rs1_metadata_fault),
        .rs2_metadata_error(rs2_metadata_fault),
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

endmodule