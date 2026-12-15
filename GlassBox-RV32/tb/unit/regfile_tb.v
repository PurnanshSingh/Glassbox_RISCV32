`timescale 1ns / 1ps

module regfile_tb;

    reg clk;
    reg rst;
    reg [4:0] rs1_addr;
    reg [4:0] rs2_addr;
    wire [31:0] rs1_data;
    wire [31:0] rs2_data;
    wire rs1_error;
    wire rs2_error;
    reg rd_write;
    reg [4:0] rd_addr;
    reg [31:0] rd_data;

    integer checks;
    integer errors;

    regfile dut (
        .clk(clk),
        .rst(rst),
        .rs1_addr(rs1_addr),
        .rs1_data(rs1_data),
        .rs1_error(rs1_error),
        .rs2_addr(rs2_addr),
        .rs2_data(rs2_data),
        .rs2_error(rs2_error),
        .rd_write(rd_write),
        .rd_addr(rd_addr),
        .rd_data(rd_data)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    task write_register;
        input [4:0] address;
        input [31:0] value;
        begin
            @(negedge clk);
            rd_write = 1'b1;
            rd_addr = address;
            rd_data = value;

            @(posedge clk);
            #1;
            rd_write = 1'b0;
        end
    endtask

    task check_reads;
        input [4:0] address1;
        input [4:0] address2;
        input [31:0] expected1;
        input [31:0] expected2;
        input expected_error1;
        input expected_error2;
        begin
            rs1_addr = address1;
            rs2_addr = address2;
            #1;

            checks = checks + 1;

            if ((rs1_data !== expected1) ||
                (rs2_data !== expected2) ||
                (rs1_error !== expected_error1) ||
                (rs2_error !== expected_error2)) begin

                errors = errors + 1;
                $display("FAIL check %0d", checks);

                $display(
                    "Port 1: x%0d data=%h expected=%h error=%b expected=%b",
                    address1, rs1_data, expected1,
                    rs1_error, expected_error1
                );

                $display(
                    "Port 2: x%0d data=%h expected=%h error=%b expected=%b",
                    address2, rs2_data, expected2,
                    rs2_error, expected_error2
                );
            end
            else begin
                $display("PASS check %0d", checks);
            end
        end
    endtask

    initial begin
        checks = 0;
        errors = 0;
        rst = 1'b1;
        rd_write = 1'b0;
        rd_addr = 5'd0;
        rd_data = 32'd0;
        rs1_addr = 5'd0;
        rs2_addr = 5'd0;

        @(posedge clk);
        #1;
        rst = 1'b0;

        check_reads(5'd1, 5'd31,
                    32'd0, 32'd0, 1'b0, 1'b0);

        check_reads(5'd0, 5'd0,
                    32'd0, 32'd0, 1'b0, 1'b0);

        write_register(5'd3, 32'h00000005);
        write_register(5'd7, 32'hFFFFFFFF);

        check_reads(5'd3, 5'd7,
                    32'h00000005, 32'hFFFFFFFF, 1'b0, 1'b0);

        check_reads(5'd3, 5'd3,
                    32'h00000005, 32'h00000005, 1'b0, 1'b0);

        write_register(5'd0, 32'hFFFFFFFF);

        check_reads(5'd0, 5'd7,
                    32'd0, 32'hFFFFFFFF, 1'b0, 1'b0);

        @(negedge clk);
        rd_write = 1'b0;
        rd_addr = 5'd3;
        rd_data = 32'h12345678;

        @(posedge clk);
        #1;

        check_reads(5'd3, 5'd7,
                    32'h00000005, 32'hFFFFFFFF, 1'b0, 1'b0);

        @(negedge clk);
        dut.registers[3] = dut.registers[3] ^ 32'h00000001;

        check_reads(5'd3, 5'd7,
                    32'h00000004, 32'hFFFFFFFF, 1'b1, 1'b0);

        check_reads(5'd7, 5'd3,
                    32'hFFFFFFFF, 32'h00000004, 1'b0, 1'b1);

        @(negedge clk);
        dut.registers[3] = dut.registers[3] ^ 32'h00000002;

        check_reads(5'd3, 5'd7,
                    32'h00000006, 32'hFFFFFFFF, 1'b0, 1'b0);

        write_register(5'd3, 32'h00000001);

        check_reads(5'd3, 5'd7,
                    32'h00000001, 32'hFFFFFFFF, 1'b0, 1'b0);

        @(negedge clk);
        rst = 1'b1;

        @(posedge clk);
        #1;
        rst = 1'b0;

        check_reads(5'd3, 5'd7,
                    32'd0, 32'd0, 1'b0, 1'b0);

        if (errors == 0)
            $display("All %0d register-file checks passed.", checks);
        else
            $display("FAILED: %0d of %0d checks failed.",
                     errors, checks);

        $finish;
    end

endmodule