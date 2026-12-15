`timescale 1ns / 1ps

module data_memory (
    input wire clk,
    input wire rst,

    input wire [31:0] address,
    input wire [31:0] write_data,

    input wire mem_read,
    input wire mem_write,
    input wire [1:0] mem_size,
    input wire load_unsigned,

    output reg [31:0] read_data,
    output reg data_misaligned,
    output reg data_access_fault,
    output reg parity_error
);

    reg [31:0] memory [0:255];
    reg [3:0] parity [0:255];

    wire [7:0] word_index;
    wire [1:0] byte_offset;

    wire [31:0] memory_word;
    wire [3:0] stored_parity;
    wire [3:0] calculated_parity;
    wire [3:0] parity_mismatch;

    reg [3:0] byte_enable;
    reg [31:0] shifted_data;

    reg [7:0] selected_byte;
    reg [15:0] selected_halfword;

    integer i;

    assign word_index = address[9:2];
    assign byte_offset = address[1:0];

    assign memory_word = memory[word_index];
    assign stored_parity = parity[word_index];

    assign calculated_parity[0] = ^memory_word[7:0];
    assign calculated_parity[1] = ^memory_word[15:8];
    assign calculated_parity[2] = ^memory_word[23:16];
    assign calculated_parity[3] = ^memory_word[31:24];

    assign parity_mismatch =
        calculated_parity ^ stored_parity;

    initial begin
        for (i = 0; i < 256; i = i + 1) begin
            memory[i] = 32'b0;
            parity[i] = 4'b0000;
        end
    end

    always @(*) begin

        data_access_fault = 1'b0;
        data_misaligned = 1'b0;

        if (!rst && (mem_read || mem_write)) begin

            if (address[31:10] != 22'b0)
                data_access_fault = 1'b1;

            if (mem_read && mem_write)
                data_access_fault = 1'b1;

            case (mem_size)

                2'b00: begin
                    data_misaligned = 1'b0;
                end

                2'b01: begin
                    if (address[0] != 1'b0)
                        data_misaligned = 1'b1;
                end

                2'b10: begin
                    if (address[1:0] != 2'b00)
                        data_misaligned = 1'b1;
                end

                default: begin
                    data_access_fault = 1'b1;
                end

            endcase

        end

    end

    always @(*) begin

        byte_enable = 4'b0000;
        shifted_data = 32'b0;

        case (mem_size)

            2'b00: begin

                case (byte_offset)

                    2'b00: begin
                        byte_enable = 4'b0001;
                        shifted_data = {24'b0, write_data[7:0]};
                    end

                    2'b01: begin
                        byte_enable = 4'b0010;
                        shifted_data = {16'b0, write_data[7:0], 8'b0};
                    end

                    2'b10: begin
                        byte_enable = 4'b0100;
                        shifted_data = {8'b0, write_data[7:0], 16'b0};
                    end

                    2'b11: begin
                        byte_enable = 4'b1000;
                        shifted_data = {write_data[7:0], 24'b0};
                    end

                endcase

            end

            2'b01: begin

                if (address[1] == 1'b0) begin
                    byte_enable = 4'b0011;
                    shifted_data = {16'b0, write_data[15:0]};
                end

                else begin
                    byte_enable = 4'b1100;
                    shifted_data = {write_data[15:0], 16'b0};
                end

            end

            2'b10: begin
                byte_enable = 4'b1111;
                shifted_data = write_data;
            end

            default: begin
                byte_enable = 4'b0000;
                shifted_data = 32'b0;
            end

        endcase

    end

    always @(posedge clk) begin

        if (!rst && mem_write &&
            !data_access_fault && !data_misaligned) begin

            if (byte_enable[0]) begin
                memory[word_index][7:0] <= shifted_data[7:0];
                parity[word_index][0] <= ^shifted_data[7:0];
            end

            if (byte_enable[1]) begin
                memory[word_index][15:8] <= shifted_data[15:8];
                parity[word_index][1] <= ^shifted_data[15:8];
            end

            if (byte_enable[2]) begin
                memory[word_index][23:16] <= shifted_data[23:16];
                parity[word_index][2] <= ^shifted_data[23:16];
            end

            if (byte_enable[3]) begin
                memory[word_index][31:24] <= shifted_data[31:24];
                parity[word_index][3] <= ^shifted_data[31:24];
            end

        end

    end

    always @(*) begin

        selected_byte = 8'b0;
        selected_halfword = 16'b0;

        case (byte_offset)

            2'b00: selected_byte = memory_word[7:0];
            2'b01: selected_byte = memory_word[15:8];
            2'b10: selected_byte = memory_word[23:16];
            2'b11: selected_byte = memory_word[31:24];

        endcase

        if (address[1] == 1'b0)
            selected_halfword = memory_word[15:0];
        else
            selected_halfword = memory_word[31:16];

    end

    always @(*) begin

        read_data = 32'b0;
        parity_error = 1'b0;

        if (!rst && mem_read &&
            !data_access_fault && !data_misaligned) begin

            parity_error = |(parity_mismatch & byte_enable);

            if (!parity_error) begin

                case (mem_size)

                    2'b00: begin

                        if (load_unsigned)
                            read_data = {24'b0, selected_byte};
                        else
                            read_data = {
                                {24{selected_byte[7]}},
                                selected_byte
                            };

                    end

                    2'b01: begin

                        if (load_unsigned)
                            read_data = {16'b0, selected_halfword};
                        else
                            read_data = {
                                {16{selected_halfword[15]}},
                                selected_halfword
                            };

                    end

                    2'b10: begin
                        read_data = memory_word;
                    end

                    default: begin
                        read_data = 32'b0;
                    end

                endcase

            end

        end

    end

endmodule