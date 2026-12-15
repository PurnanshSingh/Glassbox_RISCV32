`timescale 1ns / 1ps

module programmable_instruction_memory #(
    parameter ADDR_WIDTH = 8,
    parameter INIT_FILE = ""
)(
    input wire clk,

    input wire [31:0] address,

    input wire prog_mode,
    input wire prog_we,
    input wire [31:0] prog_addr,
    input wire [31:0] prog_data,

    output wire [31:0] instruction,

    output wire instruction_access_fault,
    output wire prog_error
);

    localparam MEM_DEPTH = 2**ADDR_WIDTH;

    localparam [31:0] NOP = 32'h00000013;

    reg [31:0] memory [0:MEM_DEPTH-1];

    wire [ADDR_WIDTH-1:0] read_index;
    wire [ADDR_WIDTH-1:0] write_index;

    wire read_out_of_bounds;
    wire write_out_of_bounds;

    wire read_misaligned;
    wire write_misaligned;

    wire valid_write;

    assign read_index = address[ADDR_WIDTH+1:2];

    assign write_index = prog_addr[ADDR_WIDTH+1:2];

    assign read_out_of_bounds =
        |address[31:ADDR_WIDTH+2];

    assign write_out_of_bounds =
        |prog_addr[31:ADDR_WIDTH+2];

    assign read_misaligned =
        |address[1:0];

    assign write_misaligned =
        |prog_addr[1:0];

    assign instruction_access_fault =
        !prog_mode &&
        (read_out_of_bounds || read_misaligned);

    assign prog_error =
        prog_we &&
        (!prog_mode ||
         write_out_of_bounds ||
         write_misaligned);

    assign valid_write =
        prog_mode &&
        prog_we &&
        !write_out_of_bounds &&
        !write_misaligned;

    always @(posedge clk) begin

        if (valid_write)
            memory[write_index] <= prog_data;

    end

    assign instruction =
        (prog_mode || instruction_access_fault) ?
        NOP : memory[read_index];

    `ifndef SYNTHESIS

    initial begin

        if (INIT_FILE != "")
            $readmemh(INIT_FILE, memory);

    end

    `endif

endmodule