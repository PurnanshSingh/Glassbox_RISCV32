
`timescale 1ns / 1ps

module fault_recorder #(
    parameter EPOCH_BITS = 3
)(
    input wire clk,
    input wire rst,

    input wire [31:0] pc,
    input wire [31:0] instruction,

    input wire [EPOCH_BITS-1:0] phase,

    input wire [4:0] rs1,
    input wire [4:0] rs2,

    input wire rs1_used,
    input wire rs2_used,

    input wire rs1_error,
    input wire rs2_error,

    input wire rs1_metadata_error,
    input wire rs2_metadata_error,

    input wire [2:0] rs1_history,
    input wire [2:0] rs2_history,

    input wire [EPOCH_BITS:0] rs1_window_cycles,
    input wire [EPOCH_BITS:0] rs2_window_cycles,

    input wire [2:0] rs1_localization_status,
    input wire [2:0] rs2_localization_status,

    input wire rs1_window_valid,
    input wire rs2_window_valid,

    output reg record_valid,

    output reg [31:0] fault_pc,
    output reg [31:0] fault_instruction,

    output reg [EPOCH_BITS-1:0] fault_phase,

    output reg [4:0] fault_rs1,
    output reg [4:0] fault_rs2,

    output reg fault_rs1_error,
    output reg fault_rs2_error,

    output reg fault_rs1_metadata_error,
    output reg fault_rs2_metadata_error,

    output reg [2:0] fault_rs1_history,
    output reg [2:0] fault_rs2_history,

    output reg [EPOCH_BITS:0] fault_rs1_window,
    output reg [EPOCH_BITS:0] fault_rs2_window,

    output reg [2:0] fault_rs1_status,
    output reg [2:0] fault_rs2_status,

    output reg fault_rs1_window_valid,
    output reg fault_rs2_window_valid
);

    wire rs1_fault;
    wire rs2_fault;
    wire capture_fault;

    assign rs1_fault = rs1_used &&
                       (rs1 != 5'd0) &&
                       (rs1_error || rs1_metadata_error);

    assign rs2_fault = rs2_used &&
                       (rs2 != 5'd0) &&
                       (rs2_error || rs2_metadata_error);

    assign capture_fault = rs1_fault || rs2_fault;

    always @(posedge clk) begin

        if (rst) begin

            record_valid <= 1'b0;

            fault_pc <= 32'b0;
            fault_instruction <= 32'b0;

            fault_phase <= {EPOCH_BITS{1'b0}};

            fault_rs1 <= 5'b0;
            fault_rs2 <= 5'b0;

            fault_rs1_error <= 1'b0;
            fault_rs2_error <= 1'b0;

            fault_rs1_metadata_error <= 1'b0;
            fault_rs2_metadata_error <= 1'b0;

            fault_rs1_history <= 3'b000;
            fault_rs2_history <= 3'b000;

            fault_rs1_window <= {(EPOCH_BITS+1){1'b0}};
            fault_rs2_window <= {(EPOCH_BITS+1){1'b0}};

            fault_rs1_status <= 3'b000;
            fault_rs2_status <= 3'b000;

            fault_rs1_window_valid <= 1'b0;
            fault_rs2_window_valid <= 1'b0;

        end
        else if (!record_valid && capture_fault) begin

            record_valid <= 1'b1;

            fault_pc <= pc;
            fault_instruction <= instruction;

            fault_phase <= phase;

            if (rs1_fault) begin

                fault_rs1 <= rs1;

                fault_rs1_error <= rs1_error;

                fault_rs1_metadata_error <= rs1_metadata_error;

                fault_rs1_history <= rs1_history;

                fault_rs1_window <= rs1_window_cycles;

                fault_rs1_status <= rs1_localization_status;

                fault_rs1_window_valid <= rs1_window_valid &&
                                          !rs1_metadata_error;

            end

            if (rs2_fault) begin

                fault_rs2 <= rs2;

                fault_rs2_error <= rs2_error;

                fault_rs2_metadata_error <= rs2_metadata_error;

                fault_rs2_history <= rs2_history;

                fault_rs2_window <= rs2_window_cycles;

                fault_rs2_status <= rs2_localization_status;

                fault_rs2_window_valid <= rs2_window_valid &&
                                          !rs2_metadata_error;

            end

        end

    end

endmodule