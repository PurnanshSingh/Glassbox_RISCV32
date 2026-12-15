`timescale 1ns / 1ps

module integrity_history (
    input wire clk,
    input wire rst,
    input wire enable,

    input wire epoch_end,

    input wire [4:0] rs1,
    input wire [4:0] rs2,
    input wire [4:0] rd,

    input wire rs1_used,
    input wire rs2_used,

    input wire rs1_error,
    input wire rs2_error,

    input wire rd_write,

    output wire [2:0] rs1_history,
    output wire [2:0] rs2_history,

    output wire rs1_metadata_error,
    output wire rs2_metadata_error
);

    localparam UNKNOWN  = 3'b000;
    localparam PREVIOUS = 3'b011;
    localparam CURRENT  = 3'b101;

    reg [2:0] history [1:31];

    wire rs1_validated;
    wire rs2_validated;
    wire rd_validated;

    integer i;

    assign rs1_validated = rs1_used &&
                           !rs1_error &&
                           (rs1 != 5'd0);

    assign rs2_validated = rs2_used &&
                           !rs2_error &&
                           (rs2 != 5'd0);

    assign rd_validated = rd_write &&
                          (rd != 5'd0);

    assign rs1_history = (rs1 == 5'd0) ?
                         UNKNOWN : history[rs1];

    assign rs2_history = (rs2 == 5'd0) ?
                         UNKNOWN : history[rs2];

    assign rs1_metadata_error =
        (rs1_history != UNKNOWN) &&
        (rs1_history != PREVIOUS) &&
        (rs1_history != CURRENT);

    assign rs2_metadata_error =
        (rs2_history != UNKNOWN) &&
        (rs2_history != PREVIOUS) &&
        (rs2_history != CURRENT);

    always @(posedge clk) begin

        if (rst) begin

            for (i = 1; i < 32; i = i + 1)
                history[i] <= UNKNOWN;

        end
        else if (enable) begin

            for (i = 1; i < 32; i = i + 1) begin

                case (history[i])

                    UNKNOWN,
                    PREVIOUS,
                    CURRENT: begin

                        if ((rs1_validated && (rs1 == i[4:0])) ||
                            (rs2_validated && (rs2 == i[4:0])) ||
                            (rd_validated && (rd == i[4:0]))) begin

                            if (epoch_end)
                                history[i] <= PREVIOUS;
                            else
                                history[i] <= CURRENT;

                        end
                        else if (epoch_end) begin

                            case (history[i])

                                CURRENT:
                                    history[i] <= PREVIOUS;

                                PREVIOUS:
                                    history[i] <= UNKNOWN;

                                default:
                                    history[i] <= UNKNOWN;

                            endcase

                        end

                    end

                    default: begin
                        history[i] <= history[i];
                    end

                endcase

            end

        end

    end

endmodule