`timescale 1ns / 1ps

module program_counter (
    input wire clk,
    input wire rst,
    input wire stall,
    input wire fault,
    input wire [31:0] next_pc,
    output reg [31:0] pc
);

    always @(posedge clk) begin

        if (rst)
            pc <= 32'h00000000;

        else if (fault)
            pc <= pc;

        else if (stall)
            pc <= pc;

        else
            pc <= next_pc;

    end

endmodule