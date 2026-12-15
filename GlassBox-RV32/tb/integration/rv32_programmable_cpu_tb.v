`timescale 1ns / 1ps

module rv32_programmable_cpu_tb;

    reg clk;
    reg rst;

    reg prog_mode;
    reg prog_we;

    reg [31:0] prog_addr;
    reg [31:0] prog_data;

    wire prog_error;

    wire [31:0] pc;
    wire [31:0] instruction;
    wire [31:0] alu_result;
    wire [31:0] writeback_data;

    wire fault;
    wire [3:0] fault_code;
    wire cpu_halt;
    wire [3:0] diagnostic_code;

    wire ecall;
    wire ebreak;

    integer checks;
    integer passed;
    integer errors;
    integer i;

    reg [3:0] saved_fault_code;

    rv32_programmable_cpu #(
        .IMEM_ADDR_WIDTH(8)
    ) dut (
        .clk(clk),
        .rst(rst),
        .prog_mode(prog_mode),
        .prog_we(prog_we),
        .prog_addr(prog_addr),
        .prog_data(prog_data),
        .prog_error(prog_error),
        .pc(pc),
        .instruction(instruction),
        .alu_result(alu_result),
        .writeback_data(writeback_data),
        .fault(fault),
        .fault_code(fault_code),
        .cpu_halt(cpu_halt),
        .diagnostic_code(diagnostic_code),
        .ecall(ecall),
        .ebreak(ebreak)
    );

    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    task verify;

        input condition;
        input [8*100-1:0] test_name;

        begin

            checks = checks + 1;

            if (condition !== 1'b1) begin

                errors = errors + 1;

                $display("========================================");
                $display("FAIL CHECK %0d", checks);
                $display("TEST = %0s", test_name);
                $display("TIME = %0t", $time);
                $display("PC = %h", pc);
                $display("INSTRUCTION = %h", instruction);
                $display("ALU RESULT = %h", alu_result);
                $display("WRITEBACK DATA = %h", writeback_data);
                $display("FAULT = %b", fault);
                $display("FAULT CODE = %b", fault_code);
                $display("CPU HALT = %b", cpu_halt);
                $display("DIAGNOSTIC CODE = %b", diagnostic_code);
                $display("========================================");

            end
            else begin

                passed = passed + 1;

                $display("PASS check=%0d %0s", checks, test_name);

            end

        end

    endtask

    task begin_programming;

        begin

            @(negedge clk);

            rst = 0;
            prog_mode = 1;
            prog_we = 0;
            prog_addr = 0;
            prog_data = 0;

            @(posedge clk);
            #1;

            verify(pc === 32'd0,
                   "PC reset during programming");

            verify(instruction === 32'h00000013,
                   "NOP during programming");

            verify(cpu_halt === 1'b0,
                   "CPU halt inactive during programming");

            verify(diagnostic_code === 4'b0000,
                   "Diagnostic code reset");

            verify(prog_error === 1'b0,
                   "Programming mode enabled");

            verify(dut.execution_enable === 1'b0,
                   "Execution disabled during programming");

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

            #1;

            verify(prog_error === 1'b0,
                   "Valid programming address");

            @(posedge clk);
            #1;

            verify(pc === 32'd0,
                   "PC remains zero during programming");

            verify(instruction === 32'h00000013,
                   "Instruction fetch suppressed");

            prog_we = 0;

        end

    endtask

    task start_execution;

        begin

            @(negedge clk);

            rst = 0;
            prog_mode = 0;
            prog_we = 0;
            prog_addr = 0;
            prog_data = 0;

            #1;

            verify(pc === 32'd0,
                   "Execution starts at address zero");

            verify(prog_error === 1'b0,
                   "Programming error inactive");

            verify(dut.execution_enable === 1'b1,
                   "Execution enabled");

        end

    endtask

    task execute_instruction;

        input [31:0] expected_pc;
        input [31:0] expected_next_pc;

        begin

            verify(pc === expected_pc,
                   "Correct instruction address");

            verify(fault === 1'b0,
                   "No unexpected processor fault");

            verify(cpu_halt === 1'b0,
                   "Processor executing normally");

            $display("EXEC PC=%h INSTR=%h ALU=%h WB=%h",
                     pc,
                     instruction,
                     alu_result,
                     writeback_data);

            @(posedge clk);
            #1;

            verify(pc === expected_next_pc,
                   "Correct next PC");

        end

    endtask

    task check_register;

        input [4:0] register_address;
        input [31:0] expected_value;

        begin

            verify(
                dut.u_regfile.registers[register_address]
                === expected_value,
                "Register value verification"
            );

            $display("x%0d actual=%h expected=%h",
                     register_address,
                     dut.u_regfile.registers[register_address],
                     expected_value);

        end

    endtask

    task check_memory;

        input [7:0] memory_index;
        input [31:0] expected_value;

        begin

            verify(
                dut.u_dmem.memory[memory_index]
                === expected_value,
                "Data memory verification"
            );

            $display("MEM[%0d] actual=%h expected=%h",
                     memory_index,
                     dut.u_dmem.memory[memory_index],
                     expected_value);

        end

    endtask

    task reset_processor;

        begin

            @(negedge clk);

            rst = 1;
            prog_mode = 0;
            prog_we = 0;

            @(posedge clk);
            #1;

            verify(pc === 32'd0,
                   "Processor reset PC");

            verify(cpu_halt === 1'b0,
                   "Processor halt cleared");

            verify(diagnostic_code === 4'b0000,
                   "Diagnostic code cleared");

            @(negedge clk);

            rst = 0;

            #1;

        end

    endtask

    task check_fault_retention;

        input [31:0] expected_fault_pc;

        begin

            @(posedge clk);
            #1;

            verify(fault === 1'b1,
                   "Processor fault asserted");

            verify(cpu_halt === 1'b1,
                   "CPU halted");

            verify(pc === expected_fault_pc,
                   "Faulting PC retained");

            verify((^fault_code) !== 1'bx,
                   "Fault code contains known bits");

            verify(fault_code != 4'b0000,
                   "Nonzero fault code");

            verify(diagnostic_code === fault_code,
                   "Diagnostic code matches fault code");

            saved_fault_code = fault_code;

            repeat (5) begin

                @(posedge clk);
                #1;

                verify(pc === expected_fault_pc,
                       "PC remains frozen");

                verify(cpu_halt === 1'b1,
                       "CPU halt retained");

                verify(fault === 1'b1,
                       "Fault retained");

                verify(fault_code === saved_fault_code,
                       "Original fault code retained");

            end

        end

    endtask

    initial begin

        checks = 0;
        passed = 0;
        errors = 0;

        rst = 1;

        prog_mode = 0;
        prog_we = 0;
        prog_addr = 0;
        prog_data = 0;

        saved_fault_code = 0;

        repeat (3)
            @(posedge clk);

        #1;

        $display("========================================");
        $display("RV32 PROGRAMMABLE CPU VERIFICATION");
        $display("========================================");

        $display("TEST 1: INITIAL RESET");

        verify(pc === 32'd0,
               "Initial PC reset");

        verify(cpu_halt === 1'b0,
               "Initial halt cleared");

        verify(diagnostic_code === 4'b0000,
               "Initial diagnostic reset");

        $display("TEST 2: PROGRAM ARITHMETIC INSTRUCTIONS");

        begin_programming;

        write_instruction(32'h00000000, 32'h00500093);
        write_instruction(32'h00000004, 32'h00A00113);
        write_instruction(32'h00000008, 32'h002081B3);
        write_instruction(32'h0000000C, 32'h40110233);
        write_instruction(32'h00000010, 32'h0020F2B3);
        write_instruction(32'h00000014, 32'h0020E333);
        write_instruction(32'h00000018, 32'h0020C3B3);
        write_instruction(32'h0000001C, 32'h00302023);
        write_instruction(32'h00000020, 32'h00002403);
        write_instruction(32'h00000024, 32'h0000006F);

        start_execution;

        $display("TEST 3: ADDI INSTRUCTIONS");

        verify(instruction === 32'h00500093,
               "First programmed instruction fetched");

        execute_instruction(0, 4);

        check_register(1, 5);

        execute_instruction(4, 8);

        check_register(2, 10);

        $display("TEST 4: REGISTER ARITHMETIC");

        execute_instruction(8, 12);

        check_register(3, 15);

        execute_instruction(12, 16);

        check_register(4, 5);

        $display("TEST 5: LOGICAL INSTRUCTIONS");

        execute_instruction(16, 20);

        check_register(5, 0);

        execute_instruction(20, 24);

        check_register(6, 15);

        execute_instruction(24, 28);

        check_register(7, 15);

        $display("TEST 6: STORE AND LOAD");

        execute_instruction(28, 32);

        check_memory(0, 15);

        execute_instruction(32, 36);

        check_register(8, 15);

        $display("TEST 7: JAL INFINITE LOOP");

        repeat (5)
            execute_instruction(36, 36);

        $display("TEST 8: NORMAL MODE WRITE PROTECTION");

        @(negedge clk);

        prog_mode = 0;
        prog_we = 1;

        prog_addr = 32'h00000000;
        prog_data = 32'hFFFFFFFF;

        #1;

        verify(prog_error === 1'b1,
               "Unauthorized programming rejected");

        @(posedge clk);
        #1;

        prog_we = 0;

        reset_processor;

        verify(instruction === 32'h00500093,
               "Original instruction preserved");

        $display("TEST 9: PROGRAM PERSISTENCE AFTER RESET");

        execute_instruction(0, 4);

        check_register(1, 5);

        execute_instruction(4, 8);

        check_register(2, 10);

        $display("TEST 10: PROGRAM REPLACEMENT");

        begin_programming;

        write_instruction(32'h00000000, 32'h00300093);
        write_instruction(32'h00000004, 32'h00000113);
        write_instruction(32'h00000008, 32'h00110113);
        write_instruction(32'h0000000C, 32'hFE111EE3);
        write_instruction(32'h00000010, 32'h008001EF);
        write_instruction(32'h00000014, 32'hFFFFFFFF);
        write_instruction(32'h00000018, 32'h00C18267);
        write_instruction(32'h0000001C, 32'hFFFFFFFF);
        write_instruction(32'h00000020, 32'h0000006F);

        start_execution;

        verify(instruction === 32'h00300093,
               "Replacement program fetched");

        execute_instruction(0, 4);

        check_register(1, 3);

        execute_instruction(4, 8);

        check_register(2, 0);

        $display("TEST 11: BRANCH TAKEN AND NOT TAKEN");

        execute_instruction(8, 12);

        check_register(2, 1);

        execute_instruction(12, 8);

        execute_instruction(8, 12);

        check_register(2, 2);

        execute_instruction(12, 8);

        execute_instruction(8, 12);

        check_register(2, 3);

        execute_instruction(12, 16);

        $display("TEST 12: JAL AND LINK REGISTER");

        execute_instruction(16, 24);

        check_register(3, 20);

        $display("TEST 13: JALR AND LINK REGISTER");

        execute_instruction(24, 32);

        check_register(4, 28);

        repeat (3)
            execute_instruction(32, 32);

        $display("TEST 14: X0 REGISTER PROTECTION");

        begin_programming;

        write_instruction(32'h00000000, 32'h00700013);
        write_instruction(32'h00000004, 32'h00100093);
        write_instruction(32'h00000008, 32'h0000006F);

        start_execution;

        execute_instruction(0, 4);

        execute_instruction(4, 8);

        check_register(1, 1);

        $display("TEST 15: NEGATIVE IMMEDIATE");

        begin_programming;

        write_instruction(32'h00000000, 32'hFFF00093);
        write_instruction(32'h00000004, 32'h00108113);
        write_instruction(32'h00000008, 32'h0000006F);

        start_execution;

        execute_instruction(0, 4);

        check_register(1, 32'hFFFFFFFF);

        execute_instruction(4, 8);

        check_register(2, 32'h00000000);

        $display("TEST 16: ILLEGAL INSTRUCTION DETECTION");

        begin_programming;

        write_instruction(32'h00000000, 32'h00500093);
        write_instruction(32'h00000004, 32'h00000000);
        write_instruction(32'h00000008, 32'h00900113);

        start_execution;

        execute_instruction(0, 4);

        check_register(1, 5);

        check_fault_retention(32'h00000004);

        $display("TEST 17: RECOVERY THROUGH REPROGRAMMING");

        begin_programming;

        write_instruction(32'h00000000, 32'h00C00093);
        write_instruction(32'h00000004, 32'h0000006F);

        start_execution;

        execute_instruction(0, 4);

        check_register(1, 12);

        verify(fault === 1'b0,
               "Fault cleared after reprogramming");

        verify(cpu_halt === 1'b0,
               "CPU resumed after reprogramming");

        $display("TEST 18: REGISTER FILE FAULT INJECTION");

        begin_programming;

        write_instruction(32'h00000000, 32'h00900293);
        write_instruction(32'h00000004, 32'h00700313);
        write_instruction(32'h00000008, 32'h00128313);
        write_instruction(32'h0000000C, 32'h0000006F);

        start_execution;

        execute_instruction(0, 4);

        check_register(5, 9);

        execute_instruction(4, 8);

        check_register(6, 7);

        @(negedge clk);

        dut.u_regfile.registers[5] =
            dut.u_regfile.registers[5] ^ 32'h00000001;

        #1;

        verify(dut.rs1_error === 1'b1,
               "Injected register parity error detected");

        check_fault_retention(32'h00000008);

        check_register(6, 7);

        $display("TEST 19: DATA MEMORY FAULT INJECTION");

        begin_programming;

        write_instruction(32'h00000000, 32'h02A00093);
        write_instruction(32'h00000004, 32'h00102023);
        write_instruction(32'h00000008, 32'h00700113);
        write_instruction(32'h0000000C, 32'h00002103);
        write_instruction(32'h00000010, 32'h0000006F);

        start_execution;

        execute_instruction(0, 4);

        check_register(1, 42);

        execute_instruction(4, 8);

        check_memory(0, 42);

        execute_instruction(8, 12);

        check_register(2, 7);

        @(negedge clk);

        dut.u_dmem.memory[0] =
            dut.u_dmem.memory[0] ^ 32'h00000001;

        #1;

        verify(dut.parity_error === 1'b1,
               "Injected data memory parity error detected");

        check_fault_retention(32'h0000000C);

        check_register(2, 7);

        $display("TEST 20: ECALL INSTRUCTION");

        begin_programming;

        write_instruction(32'h00000000, 32'h00500093);
        write_instruction(32'h00000004, 32'h00000073);
        write_instruction(32'h00000008, 32'h00900113);

        start_execution;

        execute_instruction(0, 4);

        check_register(1, 5);

        verify(ecall === 1'b1,
               "ECALL detected");

        verify(ebreak === 1'b0,
               "EBREAK inactive during ECALL");

        verify(cpu_halt === 1'b1,
               "ECALL halts processor");

        repeat (3) begin

            @(posedge clk);
            #1;

            verify(pc === 32'h00000004,
                   "ECALL PC retained");

        end

        $display("TEST 21: EBREAK INSTRUCTION");

        begin_programming;

        write_instruction(32'h00000000, 32'h00100073);
        write_instruction(32'h00000004, 32'h00500093);

        start_execution;

        verify(ebreak === 1'b1,
               "EBREAK detected");

        verify(ecall === 1'b0,
               "ECALL inactive during EBREAK");

        verify(cpu_halt === 1'b1,
               "EBREAK halts processor");

        repeat (3) begin

            @(posedge clk);
            #1;

            verify(pc === 32'h00000000,
                   "EBREAK PC retained");

        end

        $display("TEST 22: MISALIGNED DATA ACCESS");

        begin_programming;

        write_instruction(32'h00000000, 32'h00202083);
        write_instruction(32'h00000004, 32'h0000006F);

        start_execution;

        check_fault_retention(32'h00000000);

        $display("TEST 23: OUT OF BOUNDS DATA ACCESS");

        begin_programming;

        write_instruction(32'h00000000, 32'h40002083);
        write_instruction(32'h00000004, 32'h0000006F);

        start_execution;

        check_fault_retention(32'h00000000);

        $display("TEST 24: INVALID PROGRAMMING ADDRESS");

        begin_programming;

        write_instruction(32'h00000000, 32'h00500093);
        write_instruction(32'h00000004, 32'h0000006F);

        @(negedge clk);

        prog_we = 1;
        prog_addr = 32'h00000400;
        prog_data = 32'hFFFFFFFF;

        #1;

        verify(prog_error === 1'b1,
               "Out of bounds programming rejected");

        @(posedge clk);
        #1;

        prog_we = 0;

        @(negedge clk);

        prog_we = 1;
        prog_addr = 32'h00000001;
        prog_data = 32'hFFFFFFFF;

        #1;

        verify(prog_error === 1'b1,
               "Misaligned programming rejected");

        @(posedge clk);
        #1;

        prog_we = 0;

        start_execution;

        verify(instruction === 32'h00500093,
               "Invalid writes preserve original program");

        execute_instruction(0, 4);

        check_register(1, 5);

        $display("TEST 25: FINAL NORMAL EXECUTION");

        begin_programming;

        write_instruction(32'h00000000, 32'h06400093);
        write_instruction(32'h00000004, 32'h03200113);
        write_instruction(32'h00000008, 32'h002081B3);
        write_instruction(32'h0000000C, 32'h00302023);
        write_instruction(32'h00000010, 32'h00002203);
        write_instruction(32'h00000014, 32'h0000006F);

        start_execution;

        execute_instruction(0, 4);
        execute_instruction(4, 8);
        execute_instruction(8, 12);
        execute_instruction(12, 16);
        execute_instruction(16, 20);

        check_register(1, 100);
        check_register(2, 50);
        check_register(3, 150);
        check_register(4, 150);

        check_memory(0, 150);

        repeat (10)
            execute_instruction(20, 20);

        verify(fault === 1'b0,
               "Final execution fault free");

        verify(cpu_halt === 1'b0,
               "Final CPU state healthy");

        $display("========================================");
        $display("RV32 PROGRAMMABLE CPU TEST SUMMARY");
        $display("========================================");

        $display("TOTAL CHECKS  = %0d", checks);
        $display("PASSED CHECKS = %0d", passed);
        $display("FAILED CHECKS = %0d", errors);

        $display("========================================");

        if (errors == 0) begin

            $display("ALL PROGRAMMABLE CPU TESTS PASSED");
            $display("PROGRAMMING INTERFACE VERIFIED");
            $display("PROGRAM REPLACEMENT VERIFIED");
            $display("PROGRAM PERSISTENCE VERIFIED");
            $display("ARITHMETIC EXECUTION VERIFIED");
            $display("LOGICAL EXECUTION VERIFIED");
            $display("REGISTER FILE VERIFIED");
            $display("DATA MEMORY VERIFIED");
            $display("BRANCH EXECUTION VERIFIED");
            $display("JAL AND JALR VERIFIED");
            $display("X0 PROTECTION VERIFIED");
            $display("ILLEGAL INSTRUCTION HANDLING VERIFIED");
            $display("REGISTER FAULT PROTECTION VERIFIED");
            $display("MEMORY FAULT PROTECTION VERIFIED");
            $display("FAULT RETENTION VERIFIED");
            $display("SYSTEM INSTRUCTIONS VERIFIED");
            $display("ADDRESS PROTECTION VERIFIED");
            $display("RESET RECOVERY VERIFIED");

        end
        else begin

            $display("PROGRAMMABLE CPU VERIFICATION FAILED");

            $display("%0d OF %0d CHECKS FAILED",
                     errors, checks);

        end

        $display("========================================");

        $finish;

    end

endmodule