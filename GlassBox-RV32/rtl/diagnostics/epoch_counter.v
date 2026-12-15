`timescale 1ns / 1ps

module epoch_counter #(
    parameter EPOCH_BITS = 3
)(
    input wire clk,
    input wire rst,
    input wire enable,

    output reg [EPOCH_BITS-1:0] phase,
    output wire epoch_end
);

    localparam [EPOCH_BITS-1:0] LAST_PHASE =
        {EPOCH_BITS{1'b1}};

    always @(posedge clk) begin
        if (rst)
            phase <= {EPOCH_BITS{1'b0}};
        else if (enable) begin
            if (phase == LAST_PHASE)
                phase <= {EPOCH_BITS{1'b0}};
            else
                phase <= phase + 1'b1;
        end
    end

    assign epoch_end = enable && !rst &&
                       (phase == LAST_PHASE);

endmodule