`timescale 1ns / 1ps

module rv32_bcd_monitor #(
    parameter MODE = 1,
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

    output wire [(MODE == 3 ? EPOCH_BITS : 31):0] fault_rs1_window,
    output wire [(MODE == 3 ? EPOCH_BITS : 31):0] fault_rs2_window,

    output wire [2:0] fault_rs1_status,
    output wire [2:0] fault_rs2_status,

    output wire fault_rs1_window_valid,
    output wire fault_rs2_window_valid
);

    localparam LAST_WRITE = 1;
    localparam COMPRESSED = 3;
    localparam RECORD_BITS = MODE == COMPRESSED ? EPOCH_BITS : 31;
    localparam [2:0] UNKNOWN = 3'b000;
    localparam [2:0] PREVIOUS = 3'b011;
    localparam [2:0] CURRENT = 3'b101;
    localparam [2:0] OLDER = 3'b110;

    reg [31:0] cycle_count;
    wire [EPOCH_BITS-1:0] phase;
    wire [RECORD_BITS-1:0] saved_phase;
    wire [2:0] rs1_history, rs2_history;
    wire [RECORD_BITS:0] rs1_window_cycles, rs2_window_cycles;
    wire [2:0] rs1_localization_status, rs2_localization_status;
    wire rs1_window_valid, rs2_window_valid;
    wire rs1_active, rs2_active;
    wire rs1_fault_detected, rs2_fault_detected;
    wire running, advance;
    wire [31:1] refresh;

    assign running = enable && !rst && !record_valid;
    assign rs1_active = running && rs1_used && rs1 != 0;
    assign rs2_active = running && rs2_used && rs2 != 0;
    assign rs1_fault_detected = rs1_active && rs1_error;
    assign rs2_fault_detected = rs2_active && rs2_error;
    assign diagnostic_fault = record_valid || rs1_fault_detected || rs2_fault_detected;
    assign advance = running && !diagnostic_fault;

    assign phase = cycle_count[EPOCH_BITS-1:0];
    assign fault_cycle = record_valid ? cycle_count : 32'd0;
    assign fault_phase = saved_phase[EPOCH_BITS-1:0];

    always @(posedge clk) begin
        if (rst)
            cycle_count <= 32'd0;
        else if (advance)
            cycle_count <= cycle_count + 32'd1;
    end

    genvar index;
    generate
        for (index = 1; index <= 31; index = index + 1) begin : g_refresh
            assign refresh[index] = (rd_write && rd == index) ||
                (MODE != LAST_WRITE && ((rs1_active && !rs1_error && rs1 == index) ||
                                        (rs2_active && !rs2_error && rs2 == index)));
        end

        if (MODE == COMPRESSED) begin : g_epoch
            reg [1:0] history [1:31];
            integer i;

            function [2:0] expand;
                input [1:0] state;
                begin
                    expand = state[1] ? CURRENT : state[0] ? PREVIOUS : UNKNOWN;
                end
            endfunction

            always @(posedge clk) begin
                if (rst) begin
                    for (i = 1; i <= 31; i = i + 1)
                        history[i] <= 2'b00;
                end
                else if (advance) begin
                    for (i = 1; i <= 31; i = i + 1) begin
                        if (&phase)
                            history[i] <= {1'b0, refresh[i] || history[i][1]};
                        else if (refresh[i])
                            history[i] <= 2'b10;
                    end
                end
            end

            assign rs1_history = rs1_active ? expand(history[rs1]) : UNKNOWN;
            assign rs2_history = rs2_active ? expand(history[rs2]) : UNKNOWN;

            temporal_localizer #(
                .EPOCH_BITS(EPOCH_BITS)
            ) u_rs1_localizer (
                .phase(phase),
                .history(rs1_history),
                .fault_detected(rs1_fault_detected),
                .metadata_error(1'b0),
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
                .metadata_error(1'b0),
                .window_cycles(rs2_window_cycles),
                .localization_status(rs2_localization_status),
                .window_valid(rs2_window_valid)
            );
        end
        else begin : g_timestamp
            reg [31:0] stamp [1:31];
            reg [31:1] valid;
            integer i;

            function [2:0] bucket;
                input [31:0] now_cycle;
                input [31:0] evidence;
                begin
                    if ((now_cycle >> EPOCH_BITS) == (evidence >> EPOCH_BITS))
                        bucket = CURRENT;
                    else if ((now_cycle >> EPOCH_BITS) == (evidence >> EPOCH_BITS) + 1)
                        bucket = PREVIOUS;
                    else
                        bucket = OLDER;
                end
            endfunction

            function [2:0] status;
                input detected;
                input known;
                input [31:0] width;
                begin
                    status = !detected ? 3'b000 : !known ? 3'b011 :
                             width == 1 ? 3'b001 : 3'b010;
                end
            endfunction

            always @(posedge clk) begin
                if (rst || (advance && (&cycle_count)))
                    valid <= 31'b0;
                else if (advance) begin
                    valid <= valid | refresh;
                    for (i = 1; i <= 31; i = i + 1)
                        if (refresh[i])
                            stamp[i] <= cycle_count;
                end
            end

            assign rs1_window_valid = rs1_fault_detected && valid[rs1];
            assign rs2_window_valid = rs2_fault_detected && valid[rs2];
            assign rs1_history = rs1_window_valid ? bucket(cycle_count, stamp[rs1]) : UNKNOWN;
            assign rs2_history = rs2_window_valid ? bucket(cycle_count, stamp[rs2]) : UNKNOWN;
            assign rs1_window_cycles = rs1_window_valid ? cycle_count - stamp[rs1] : 32'd0;
            assign rs2_window_cycles = rs2_window_valid ? cycle_count - stamp[rs2] : 32'd0;
            assign rs1_localization_status = status(rs1_fault_detected, rs1_window_valid, rs1_window_cycles);
            assign rs2_localization_status = status(rs2_fault_detected, rs2_window_valid, rs2_window_cycles);
        end
    endgenerate

    fault_recorder #(
        .EPOCH_BITS(RECORD_BITS)
    ) u_fault_recorder (
        .clk(clk),
        .rst(rst),
        .pc(pc),
        .instruction(instruction),
        .phase(cycle_count[RECORD_BITS-1:0]),
        .rs1(rs1),
        .rs2(rs2),
        .rs1_used(rs1_active),
        .rs2_used(rs2_active),
        .rs1_error(rs1_fault_detected),
        .rs2_error(rs2_fault_detected),
        .rs1_metadata_error(1'b0),
        .rs2_metadata_error(1'b0),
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
        .fault_phase(saved_phase),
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
