`timescale 1ns / 1ps

module temporal_localizer #(
    parameter EPOCH_BITS = 3
)(
    input wire [EPOCH_BITS-1:0] phase,

    input wire [2:0] history,
    input wire fault_detected,
    input wire metadata_error,

    output reg [EPOCH_BITS:0] window_cycles,
    output reg [2:0] localization_status,
    output reg window_valid
);

    localparam UNKNOWN  = 3'b000;
    localparam PREVIOUS = 3'b011;
    localparam CURRENT  = 3'b101;

    localparam NO_FAULT        = 3'b000;
    localparam EXACT_INTERVAL  = 3'b001;
    localparam COARSE_INTERVAL = 3'b010;
    localparam NO_HISTORY      = 3'b011;
    localparam METADATA_FAULT  = 3'b100;
    localparam INVALID_HISTORY = 3'b101;

    localparam [EPOCH_BITS:0] EPOCH_LENGTH =
        {1'b1, {EPOCH_BITS{1'b0}}};

    always @(*) begin

        window_cycles = {(EPOCH_BITS+1){1'b0}};
        localization_status = NO_FAULT;
        window_valid = 1'b0;

        if (metadata_error) begin

            localization_status = METADATA_FAULT;

        end
        else if (fault_detected) begin

            case (history)

                CURRENT: begin

                    if (phase == 0) begin

                        localization_status = INVALID_HISTORY;

                    end
                    else begin

                        window_cycles = {1'b0, phase};
                        window_valid = 1'b1;

                        if (phase == 1)
                            localization_status = EXACT_INTERVAL;
                        else
                            localization_status = COARSE_INTERVAL;

                    end

                end

                PREVIOUS: begin

                    window_cycles = EPOCH_LENGTH +
                                    {1'b0, phase};

                    localization_status = COARSE_INTERVAL;
                    window_valid = 1'b1;

                end

                UNKNOWN: begin

                    localization_status = NO_HISTORY;

                end

                default: begin

                    localization_status = INVALID_HISTORY;

                end

            endcase

        end

    end

endmodule