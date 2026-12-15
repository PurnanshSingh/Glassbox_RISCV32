`timescale 1ns / 1ps

module programmable_instruction_memory_tb;

    localparam ADDR_WIDTH = 8;
    localparam MEM_DEPTH = 256;
    localparam NOP = 32'h00000013;

    reg clk;

    reg [31:0] address;

    reg prog_mode;
    reg prog_we;
    reg [31:0] prog_addr;
    reg [31:0] prog_data;

    wire [31:0] instruction;
    wire instruction_access_fault;
    wire prog_error;

    reg [31:0] reference_memory [0:MEM_DEPTH-1];

    integer checks;
    integer errors;
    integer passed;
    integer i;

    reg [31:0] test_data;

    programmable_instruction_memory #(
        .ADDR_WIDTH(ADDR_WIDTH)
    ) dut (
        .clk(clk),
        .address(address),
        .prog_mode(prog_mode),
        .prog_we(prog_we),
        .prog_addr(prog_addr),
        .prog_data(prog_data),
        .instruction(instruction),
        .instruction_access_fault(instruction_access_fault),
        .prog_error(prog_error)
    );

    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    task check_outputs;

        input [31:0] expected_instruction;
        input expected_access_fault;
        input expected_prog_error;

        begin

            #1;

            checks = checks + 1;

            if ((instruction !== expected_instruction) ||
                (instruction_access_fault !== expected_access_fault) ||
                (prog_error !== expected_prog_error)) begin

                errors = errors + 1;

                $display("========================================");
                $display("FAIL CHECK %0d", checks);
                $display("TIME = %0t", $time);
                $display("ADDRESS = %h", address);
                $display("PROGRAM ADDRESS = %h", prog_addr);
                $display("PROGRAM DATA = %h", prog_data);
                $display("PROGRAM MODE = %b", prog_mode);
                $display("WRITE ENABLE = %b", prog_we);

                $display("Instruction actual=%h expected=%h",
                         instruction, expected_instruction);

                $display("Access fault actual=%b expected=%b",
                         instruction_access_fault,
                         expected_access_fault);

                $display("Programming error actual=%b expected=%b",
                         prog_error, expected_prog_error);

                $display("========================================");

            end
            else begin

                passed = passed + 1;

                $display("PASS check=%0d address=%h instruction=%h access_fault=%b prog_error=%b",
                         checks,
                         address,
                         instruction,
                         instruction_access_fault,
                         prog_error);

            end

        end

    endtask

    task write_instruction;

        input [31:0] write_address;
        input [31:0] write_data;

        begin

            @(negedge clk);

            prog_mode = 1;
            prog_we = 1;
            prog_addr = write_address;
            prog_data = write_data;

            check_outputs(NOP, 0, 0);

            @(posedge clk);
            #1;

            reference_memory[write_address[9:2]] = write_data;

            prog_we = 0;

        end

    endtask

    task read_instruction;

        input [31:0] read_address;
        input [31:0] expected_data;

        begin

            @(negedge clk);

            prog_mode = 0;
            prog_we = 0;
            address = read_address;

            check_outputs(expected_data, 0, 0);

        end

    endtask

    task invalid_read;

        input [31:0] invalid_address;

        begin

            @(negedge clk);

            prog_mode = 0;
            prog_we = 0;
            address = invalid_address;

            check_outputs(NOP, 1, 0);

        end

    endtask

    task invalid_write;

        input [31:0] invalid_address;
        input [31:0] invalid_data;

        begin

            @(negedge clk);

            prog_mode = 1;
            prog_we = 1;
            prog_addr = invalid_address;
            prog_data = invalid_data;

            check_outputs(NOP, 0, 1);

            @(posedge clk);
            #1;

            prog_we = 0;

        end

    endtask

    initial begin

        checks = 0;
        errors = 0;
        passed = 0;

        address = 0;

        prog_mode = 0;
        prog_we = 0;
        prog_addr = 0;
        prog_data = 0;

        test_data = 0;

        $display("========================================");
        $display("PROGRAMMABLE INSTRUCTION MEMORY");
        $display("VERIFICATION STARTED");
        $display("========================================");

        $display("TEST 1: PROGRAMMING MODE NOP OUTPUT");

        @(negedge clk);

        prog_mode = 1;
        prog_we = 0;
        address = 0;

        check_outputs(NOP, 0, 0);

        $display("TEST 2: PROGRAM RISC-V INSTRUCTIONS");

        write_instruction(32'h00000000, 32'h00500093);
        write_instruction(32'h00000004, 32'h00A00113);
        write_instruction(32'h00000008, 32'h002081B3);
        write_instruction(32'h0000000C, 32'h40110233);
        write_instruction(32'h00000010, 32'h00302023);
        write_instruction(32'h00000014, 32'h00002283);
        write_instruction(32'h00000018, 32'h0000006F);

        $display("TEST 3: RISC-V PROGRAM READBACK");

        read_instruction(32'h00000000, 32'h00500093);
        read_instruction(32'h00000004, 32'h00A00113);
        read_instruction(32'h00000008, 32'h002081B3);
        read_instruction(32'h0000000C, 32'h40110233);
        read_instruction(32'h00000010, 32'h00302023);
        read_instruction(32'h00000014, 32'h00002283);
        read_instruction(32'h00000018, 32'h0000006F);

        $display("TEST 4: NORMAL MODE WRITE PROTECTION");

        @(negedge clk);

        address = 32'h00000000;

        prog_mode = 0;
        prog_we = 1;
        prog_addr = 32'h00000000;
        prog_data = 32'hDEADBEEF;

        check_outputs(32'h00500093, 0, 1);

        @(posedge clk);
        #1;

        prog_we = 0;

        read_instruction(32'h00000000, 32'h00500093);

        $display("TEST 5: WRITE ENABLE DISABLED");

        @(negedge clk);

        prog_mode = 1;
        prog_we = 0;
        prog_addr = 32'h00000004;
        prog_data = 32'hFFFFFFFF;

        check_outputs(NOP, 0, 0);

        @(posedge clk);
        #1;

        read_instruction(32'h00000004, 32'h00A00113);

        $display("TEST 6: FIRST MEMORY LOCATION");

        write_instruction(32'h00000000, 32'h12345678);
        read_instruction(32'h00000000, 32'h12345678);

        $display("TEST 7: LAST MEMORY LOCATION");

        write_instruction(32'h000003FC, 32'hABCDEF12);
        read_instruction(32'h000003FC, 32'hABCDEF12);

        $display("TEST 8: MISALIGNED READ ADDRESSES");

        invalid_read(32'h00000001);
        invalid_read(32'h00000002);
        invalid_read(32'h00000003);
        invalid_read(32'h00000005);
        invalid_read(32'h00000006);
        invalid_read(32'h00000007);
        invalid_read(32'h000003FD);
        invalid_read(32'h000003FE);
        invalid_read(32'h000003FF);

        $display("TEST 9: OUT OF BOUNDS READ");

        invalid_read(32'h00000400);
        invalid_read(32'h00000404);
        invalid_read(32'h00001000);
        invalid_read(32'h00010000);
        invalid_read(32'h80000000);
        invalid_read(32'hFFFFFFFC);
        invalid_read(32'hFFFFFFFF);

        $display("TEST 10: MISALIGNED WRITE PROTECTION");

        invalid_write(32'h00000001, 32'hAAAAAAAA);
        invalid_write(32'h00000002, 32'hBBBBBBBB);
        invalid_write(32'h00000003, 32'hCCCCCCCC);

        read_instruction(32'h00000000, 32'h12345678);

        invalid_write(32'h000003FD, 32'h11111111);
        invalid_write(32'h000003FE, 32'h22222222);
        invalid_write(32'h000003FF, 32'h33333333);

        read_instruction(32'h000003FC, 32'hABCDEF12);

        $display("TEST 11: OUT OF BOUNDS WRITE PROTECTION");

        invalid_write(32'h00000400, 32'hDEADBEEF);
        invalid_write(32'h00000404, 32'hCAFEBABE);
        invalid_write(32'h80000000, 32'hFFFFFFFF);
        invalid_write(32'hFFFFFFFC, 32'h00000000);

        read_instruction(32'h00000000, 32'h12345678);
        read_instruction(32'h00000004, 32'h00A00113);
        read_instruction(32'h000003FC, 32'hABCDEF12);

        $display("TEST 12: REPROGRAM EXISTING INSTRUCTION");

        write_instruction(32'h00000008, 32'h402081B3);

        read_instruction(32'h00000008, 32'h402081B3);

        write_instruction(32'h00000008, 32'h002081B3);

        read_instruction(32'h00000008, 32'h002081B3);

        $display("TEST 13: SPECIAL DATA PATTERNS");

        write_instruction(32'h00000020, 32'h00000000);
        read_instruction(32'h00000020, 32'h00000000);

        write_instruction(32'h00000020, 32'hFFFFFFFF);
        read_instruction(32'h00000020, 32'hFFFFFFFF);

        write_instruction(32'h00000020, 32'hAAAAAAAA);
        read_instruction(32'h00000020, 32'hAAAAAAAA);

        write_instruction(32'h00000020, 32'h55555555);
        read_instruction(32'h00000020, 32'h55555555);

        write_instruction(32'h00000020, 32'h80000000);
        read_instruction(32'h00000020, 32'h80000000);

        write_instruction(32'h00000020, 32'h00000001);
        read_instruction(32'h00000020, 32'h00000001);

        $display("TEST 14: PROGRAM ALL 256 LOCATIONS");

        for (i = 0; i < MEM_DEPTH; i = i + 1) begin

            test_data = 32'hA5A50000 + i;

            write_instruction(i * 4, test_data);

        end

        $display("TEST 15: READ ALL 256 LOCATIONS");

        for (i = 0; i < MEM_DEPTH; i = i + 1) begin

            read_instruction(i * 4, reference_memory[i]);

        end

        $display("TEST 16: REVERSE ORDER READBACK");

        for (i = MEM_DEPTH - 1; i >= 0; i = i - 1) begin

            read_instruction(i * 4, reference_memory[i]);

        end

        $display("TEST 17: RANDOMIZED PROGRAMMING");

        for (i = 0; i < MEM_DEPTH; i = i + 1) begin

            test_data = $random;

            write_instruction(i * 4, test_data);

        end

        $display("TEST 18: RANDOMIZED DATA READBACK");

        for (i = 0; i < MEM_DEPTH; i = i + 1) begin

            read_instruction(i * 4, reference_memory[i]);

        end

        $display("TEST 19: INDIVIDUAL DATA BIT VERIFICATION");

        for (i = 0; i < 32; i = i + 1) begin

            test_data = 32'h00000001 << i;

            write_instruction(32'h00000040, test_data);

            read_instruction(32'h00000040, test_data);

        end

        $display("TEST 20: PROGRAMMING MODE FETCH SUPPRESSION");

        @(negedge clk);

        prog_mode = 1;
        prog_we = 0;

        address = 32'hFFFFFFFF;

        check_outputs(NOP, 0, 0);

        address = 32'h00000003;

        check_outputs(NOP, 0, 0);

        address = 32'h00000400;

        check_outputs(NOP, 0, 0);

        $display("TEST 21: COMBINED INVALID READ AND WRITE");

        @(negedge clk);

        prog_mode = 0;
        prog_we = 1;

        address = 32'h00000400;
        prog_addr = 32'h00000000;
        prog_data = 32'hDEADBEEF;

        check_outputs(NOP, 1, 1);

        @(posedge clk);
        #1;

        prog_we = 0;

        read_instruction(32'h00000000,
                         reference_memory[0]);

        $display("TEST 22: ASYNCHRONOUS INSTRUCTION FETCH");

        @(negedge clk);

        prog_mode = 0;
        prog_we = 0;

        address = 32'h00000000;
        check_outputs(reference_memory[0], 0, 0);

        address = 32'h00000004;
        check_outputs(reference_memory[1], 0, 0);

        address = 32'h00000008;
        check_outputs(reference_memory[2], 0, 0);

        address = 32'h0000000C;
        check_outputs(reference_memory[3], 0, 0);

        $display("TEST 23: COMPLETE PROGRAM REPLACEMENT");

        write_instruction(32'h00000000, 32'h00100093);
        write_instruction(32'h00000004, 32'h00200113);
        write_instruction(32'h00000008, 32'h00300193);
        write_instruction(32'h0000000C, 32'h00400213);
        write_instruction(32'h00000010, 32'h0000006F);

        read_instruction(32'h00000000, 32'h00100093);
        read_instruction(32'h00000004, 32'h00200113);
        read_instruction(32'h00000008, 32'h00300193);
        read_instruction(32'h0000000C, 32'h00400213);
        read_instruction(32'h00000010, 32'h0000006F);

        $display("TEST 24: FINAL MEMORY INTEGRITY CHECK");

        for (i = 0; i < MEM_DEPTH; i = i + 1) begin

            read_instruction(i * 4, reference_memory[i]);

        end

        $display("========================================");
        $display("PROGRAMMABLE INSTRUCTION MEMORY SUMMARY");
        $display("========================================");

        $display("TOTAL CHECKS  = %0d", checks);
        $display("PASSED CHECKS = %0d", passed);
        $display("FAILED CHECKS = %0d", errors);

        $display("========================================");

        if (errors == 0) begin

            $display("ALL INSTRUCTION MEMORY TESTS PASSED");
            $display("PROGRAMMING MODE VERIFIED");
            $display("INSTRUCTION FETCH VERIFIED");
            $display("WRITE PROTECTION VERIFIED");
            $display("ADDRESS BOUNDARIES VERIFIED");
            $display("MISALIGNMENT DETECTION VERIFIED");
            $display("OUT OF BOUNDS PROTECTION VERIFIED");
            $display("ALL 256 MEMORY LOCATIONS VERIFIED");
            $display("RANDOMIZED DATA VERIFIED");
            $display("ALL 32 DATA BITS VERIFIED");
            $display("ASYNCHRONOUS FETCH VERIFIED");
            $display("PROGRAM REPLACEMENT VERIFIED");
            $display("MEMORY INTEGRITY VERIFIED");

        end
        else begin

            $display("INSTRUCTION MEMORY VERIFICATION FAILED");

            $display("%0d OF %0d CHECKS FAILED",
                     errors, checks);

        end

        $display("========================================");

        $finish;

    end

endmodule