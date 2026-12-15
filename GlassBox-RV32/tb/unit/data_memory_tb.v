`timescale 1ns / 1ps

module data_memory_tb;

    reg clk;
    reg rst;

    reg [31:0] address;
    reg [31:0] write_data;

    reg mem_read;
    reg mem_write;
    reg [1:0] mem_size;
    reg load_unsigned;

    wire [31:0] read_data;
    wire data_misaligned;
    wire data_access_fault;
    wire parity_error;

    integer checks;
    integer errors;

    localparam BYTE_SIZE = 2'b00;
    localparam HALF_SIZE = 2'b01;
    localparam WORD_SIZE = 2'b10;

    data_memory dut (
        .clk(clk),
        .rst(rst),
        .address(address),
        .write_data(write_data),
        .mem_read(mem_read),
        .mem_write(mem_write),
        .mem_size(mem_size),
        .load_unsigned(load_unsigned),
        .read_data(read_data),
        .data_misaligned(data_misaligned),
        .data_access_fault(data_access_fault),
        .parity_error(parity_error)
    );

    initial clk = 1'b0;

    always #5 clk = ~clk;

    task write_memory;

        input [31:0] addr;
        input [31:0] data;
        input [1:0] size;
        input expected_misaligned;
        input expected_fault;

        begin

            @(negedge clk);

            address = addr;
            write_data = data;
            mem_size = size;
            mem_write = 1'b1;
            mem_read = 1'b0;
            load_unsigned = 1'b0;

            #1;

            checks = checks + 1;

            if ((data_misaligned !== expected_misaligned) ||
                (data_access_fault !== expected_fault) ||
                (parity_error !== 1'b0)) begin

                errors = errors + 1;

                $display("FAIL WRITE: Address=%h Data=%h",
                         address, data);

                $display("Misaligned=%b Expected=%b",
                         data_misaligned, expected_misaligned);

                $display("Access fault=%b Expected=%b",
                         data_access_fault, expected_fault);

            end

            else begin

                $display("PASS WRITE CONTROL: Address=%h Data=%h",
                         address, data);

            end

            @(posedge clk);
            #1;

            mem_write = 1'b0;

        end

    endtask

    task read_memory;

        input [31:0] addr;
        input [1:0] size;
        input unsigned_load;
        input [31:0] expected_data;
        input expected_misaligned;
        input expected_fault;
        input expected_parity;

        begin

            @(negedge clk);

            address = addr;
            mem_size = size;
            load_unsigned = unsigned_load;
            mem_read = 1'b1;
            mem_write = 1'b0;

            #1;

            checks = checks + 1;

            if ((read_data !== expected_data) ||
                (data_misaligned !== expected_misaligned) ||
                (data_access_fault !== expected_fault) ||
                (parity_error !== expected_parity)) begin

                errors = errors + 1;

                $display("FAIL READ: Address=%h", address);

                $display("Data=%h Expected=%h",
                         read_data, expected_data);

                $display("Misaligned=%b Expected=%b",
                         data_misaligned, expected_misaligned);

                $display("Access fault=%b Expected=%b",
                         data_access_fault, expected_fault);

                $display("Parity error=%b Expected=%b",
                         parity_error, expected_parity);

            end

            else begin

                $display("PASS READ: Address=%h Data=%h Parity=%b",
                         address, read_data, parity_error);

            end

            mem_read = 1'b0;

        end

    endtask

    initial begin

        checks = 0;
        errors = 0;

        rst = 1'b1;
        address = 32'd0;
        write_data = 32'd0;
        mem_read = 1'b0;
        mem_write = 1'b0;
        mem_size = WORD_SIZE;
        load_unsigned = 1'b0;

        repeat (2) @(posedge clk);
        #1;

        rst = 1'b0;

        $display("INITIAL MEMORY TEST");

        read_memory(32'd0, WORD_SIZE, 0,
                    32'h00000000, 0, 0, 0);

        $display("WORD WRITE AND READ");

        write_memory(32'd0, 32'hAABBCCDD,
                     WORD_SIZE, 0, 0);

        read_memory(32'd0, WORD_SIZE, 0,
                    32'hAABBCCDD, 0, 0, 0);

        $display("UNSIGNED BYTE LOADS");

        read_memory(32'd0, BYTE_SIZE, 1,
                    32'h000000DD, 0, 0, 0);

        read_memory(32'd1, BYTE_SIZE, 1,
                    32'h000000CC, 0, 0, 0);

        read_memory(32'd2, BYTE_SIZE, 1,
                    32'h000000BB, 0, 0, 0);

        read_memory(32'd3, BYTE_SIZE, 1,
                    32'h000000AA, 0, 0, 0);

        $display("SIGNED BYTE LOADS");

        read_memory(32'd0, BYTE_SIZE, 0,
                    32'hFFFFFFDD, 0, 0, 0);

        read_memory(32'd1, BYTE_SIZE, 0,
                    32'hFFFFFFCC, 0, 0, 0);

        read_memory(32'd2, BYTE_SIZE, 0,
                    32'hFFFFFFBB, 0, 0, 0);

        read_memory(32'd3, BYTE_SIZE, 0,
                    32'hFFFFFFAA, 0, 0, 0);

        $display("HALFWORD LOADS");

        read_memory(32'd0, HALF_SIZE, 1,
                    32'h0000CCDD, 0, 0, 0);

        read_memory(32'd2, HALF_SIZE, 1,
                    32'h0000AABB, 0, 0, 0);

        read_memory(32'd0, HALF_SIZE, 0,
                    32'hFFFFCCDD, 0, 0, 0);

        read_memory(32'd2, HALF_SIZE, 0,
                    32'hFFFFAABB, 0, 0, 0);

        $display("BYTE STORE TESTS");

        write_memory(32'd0, 32'h00000011,
                     BYTE_SIZE, 0, 0);

        read_memory(32'd0, WORD_SIZE, 0,
                    32'hAABBCC11, 0, 0, 0);

        write_memory(32'd1, 32'h00000022,
                     BYTE_SIZE, 0, 0);

        read_memory(32'd0, WORD_SIZE, 0,
                    32'hAABB2211, 0, 0, 0);

        write_memory(32'd2, 32'h00000033,
                     BYTE_SIZE, 0, 0);

        read_memory(32'd0, WORD_SIZE, 0,
                    32'hAA332211, 0, 0, 0);

        write_memory(32'd3, 32'h00000044,
                     BYTE_SIZE, 0, 0);

        read_memory(32'd0, WORD_SIZE, 0,
                    32'h44332211, 0, 0, 0);

        $display("HALFWORD STORE TESTS");

        write_memory(32'd0, 32'h00001234,
                     HALF_SIZE, 0, 0);

        read_memory(32'd0, WORD_SIZE, 0,
                    32'h44331234, 0, 0, 0);

        write_memory(32'd2, 32'h00005678,
                     HALF_SIZE, 0, 0);

        read_memory(32'd0, WORD_SIZE, 0,
                    32'h56781234, 0, 0, 0);

        $display("POSITIVE SIGN EXTENSION");

        read_memory(32'd0, BYTE_SIZE, 0,
                    32'h00000034, 0, 0, 0);

        read_memory(32'd2, HALF_SIZE, 0,
                    32'h00005678, 0, 0, 0);

        $display("MISALIGNED READ TESTS");

        read_memory(32'd1, HALF_SIZE, 0,
                    32'd0, 1, 0, 0);

        read_memory(32'd2, WORD_SIZE, 0,
                    32'd0, 1, 0, 0);

        read_memory(32'd3, WORD_SIZE, 0,
                    32'd0, 1, 0, 0);

        $display("MISALIGNED WRITE TESTS");

        write_memory(32'd1, 32'hFFFFFFFF,
                     HALF_SIZE, 1, 0);

        write_memory(32'd2, 32'hFFFFFFFF,
                     WORD_SIZE, 1, 0);

        read_memory(32'd0, WORD_SIZE, 0,
                    32'h56781234, 0, 0, 0);

        $display("MEMORY BOUNDARY TESTS");

        write_memory(32'd1020, 32'hDEADBEEF,
                     WORD_SIZE, 0, 0);

        read_memory(32'd1020, WORD_SIZE, 0,
                    32'hDEADBEEF, 0, 0, 0);

        read_memory(32'd1023, BYTE_SIZE, 1,
                    32'h000000DE, 0, 0, 0);

        read_memory(32'd1024, WORD_SIZE, 0,
                    32'd0, 0, 1, 0);

        write_memory(32'd1024, 32'hFFFFFFFF,
                     WORD_SIZE, 0, 1);

        read_memory(32'd0, WORD_SIZE, 0,
                    32'h56781234, 0, 0, 0);

        $display("INVALID MEMORY SIZE");

        read_memory(32'd0, 2'b11, 0,
                    32'd0, 0, 1, 0);

        write_memory(32'd0, 32'hFFFFFFFF,
                     2'b11, 0, 1);

        read_memory(32'd0, WORD_SIZE, 0,
                    32'h56781234, 0, 0, 0);

        $display("SINGLE BIT FAULT INJECTION");

        write_memory(32'd16, 32'h12345678,
                     WORD_SIZE, 0, 0);

        read_memory(32'd16, WORD_SIZE, 0,
                    32'h12345678, 0, 0, 0);

        @(negedge clk);

        dut.memory[4] = dut.memory[4] ^ 32'h00000001;

        read_memory(32'd16, WORD_SIZE, 0,
                    32'd0, 0, 0, 1);

        read_memory(32'd16, BYTE_SIZE, 1,
                    32'd0, 0, 0, 1);

        read_memory(32'd17, BYTE_SIZE, 1,
                    32'h00000056, 0, 0, 0);

        $display("DOUBLE BIT SAME BYTE");

        @(negedge clk);

        dut.memory[4] = dut.memory[4] ^ 32'h00000002;

        read_memory(32'd16, WORD_SIZE, 0,
                    32'h1234567B, 0, 0, 0);

        $display("DOUBLE BIT DIFFERENT BYTES");

        write_memory(32'd16, 32'h12345678,
                     WORD_SIZE, 0, 0);

        @(negedge clk);

        dut.memory[4] = dut.memory[4] ^ 32'h00000101;

        read_memory(32'd16, WORD_SIZE, 0,
                    32'd0, 0, 0, 1);

        read_memory(32'd16, HALF_SIZE, 0,
                    32'd0, 0, 0, 1);

        read_memory(32'd18, HALF_SIZE, 1,
                    32'h00001234, 0, 0, 0);

        $display("PARITY BIT CORRUPTION");

        write_memory(32'd16, 32'h12345678,
                     WORD_SIZE, 0, 0);

        @(negedge clk);

        dut.parity[4] = dut.parity[4] ^ 4'b0001;

        read_memory(32'd16, WORD_SIZE, 0,
                    32'd0, 0, 0, 1);

        $display("FAULT RECOVERY");

        write_memory(32'd16, 32'hCAFEBABE,
                     WORD_SIZE, 0, 0);

        read_memory(32'd16, WORD_SIZE, 0,
                    32'hCAFEBABE, 0, 0, 0);

        $display("SIMULTANEOUS READ WRITE");

        @(negedge clk);

        address = 32'd16;
        write_data = 32'hFFFFFFFF;
        mem_read = 1'b1;
        mem_write = 1'b1;
        mem_size = WORD_SIZE;

        #1;

        checks = checks + 1;

        if ((data_access_fault !== 1'b1) ||
            (read_data !== 32'd0)) begin

            errors = errors + 1;
            $display("FAIL: ACCESS CONFLICT");

        end

        else begin

            $display("PASS: ACCESS CONFLICT");

        end

        @(posedge clk);
        #1;

        mem_read = 1'b0;
        mem_write = 1'b0;

        read_memory(32'd16, WORD_SIZE, 0,
                    32'hCAFEBABE, 0, 0, 0);

        $display("RESET PROTECTION");

        @(negedge clk);

        rst = 1'b1;

        write_memory(32'd16, 32'hFFFFFFFF,
                     WORD_SIZE, 0, 0);

        read_memory(32'd16, WORD_SIZE, 0,
                    32'd0, 0, 0, 0);

        rst = 1'b0;

        read_memory(32'd16, WORD_SIZE, 0,
                    32'hCAFEBABE, 0, 0, 0);

        $display("================================");
        $display("TOTAL TESTS : %0d", checks);
        $display("PASSED      : %0d", checks - errors);
        $display("FAILED      : %0d", errors);
        $display("================================");

        if (errors == 0)
            $display("ALL DATA MEMORY TESTS PASSED");
        else
            $display("DATA MEMORY VERIFICATION FAILED");

        $finish;

    end

endmodule