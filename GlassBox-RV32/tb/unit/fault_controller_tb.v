`timescale 1ns / 1ps

module fault_controller_tb;

    reg clk;
    reg rst;

    reg rs1_error;
    reg rs2_error;
    reg rs1_used;
    reg rs2_used;

    reg illegal_instruction;
    reg instruction_access_fault;
    reg instruction_misaligned;

    reg data_access_fault;
    reg data_misaligned;
    reg parity_error;

    reg rd_write;
    reg mem_read;
    reg mem_write;

    wire fault;
    wire [3:0] fault_code;
    wire safe_rd_write;
    wire mem_read_req;
    wire mem_write_req;
    wire fault_latched;
    wire [3:0] saved_fault_code;

    integer checks;
    integer errors;

    localparam NO_FAULT      = 4'b0000;
    localparam INST_ACCESS   = 4'b0001;
    localparam ILLEGAL_INST  = 4'b0010;
    localparam RS1_PARITY    = 4'b0011;
    localparam RS2_PARITY    = 4'b0100;
    localparam INST_MISALIGN = 4'b0101;
    localparam DATA_MISALIGN = 4'b0110;
    localparam DATA_ACCESS   = 4'b0111;
    localparam DATA_PARITY   = 4'b1000;
    localparam MEM_CONFLICT  = 4'b1001;

    fault_controller dut (
        .clk(clk),
        .rst(rst),
        .rs1_error(rs1_error),
        .rs2_error(rs2_error),
        .rs1_used(rs1_used),
        .rs2_used(rs2_used),
        .illegal_instruction(illegal_instruction),
        .instruction_access_fault(instruction_access_fault),
        .instruction_misaligned(instruction_misaligned),
        .data_access_fault(data_access_fault),
        .data_misaligned(data_misaligned),
        .parity_error(parity_error),
        .rd_write(rd_write),
        .mem_read(mem_read),
        .mem_write(mem_write),
        .fault(fault),
        .fault_code(fault_code),
        .safe_rd_write(safe_rd_write),
        .mem_read_req(mem_read_req),
        .mem_write_req(mem_write_req),
        .fault_latched(fault_latched),
        .saved_fault_code(saved_fault_code)
    );

    task clear_inputs;
        begin

            rst = 1'b0;

            rs1_error = 1'b0;
            rs2_error = 1'b0;
            rs1_used = 1'b0;
            rs2_used = 1'b0;

            illegal_instruction = 1'b0;
            instruction_access_fault = 1'b0;
            instruction_misaligned = 1'b0;

            data_access_fault = 1'b0;
            data_misaligned = 1'b0;
            parity_error = 1'b0;

            rd_write = 1'b0;
            mem_read = 1'b0;
            mem_write = 1'b0;

        end
    endtask

    task clock_pulse;
        begin

            #5;
            clk = 1'b1;
            #5;
            clk = 1'b0;

        end
    endtask

    task reset_controller;
        begin

            clear_inputs;
            rst = 1'b1;
            clock_pulse;
            rst = 1'b0;
            #1;

        end
    endtask

    task check_outputs;

        input [319:0] test_name;
        input [3:0] expected_code;
        input expected_rd_write;
        input expected_mem_read;
        input expected_mem_write;
        input expected_latched;
        input [3:0] expected_saved_code;

        begin

            #1;

            checks = checks + 1;

            if ((fault !== (expected_code != NO_FAULT)) ||
                (fault_code !== expected_code) ||
                (safe_rd_write !== expected_rd_write) ||
                (mem_read_req !== expected_mem_read) ||
                (mem_write_req !== expected_mem_write) ||
                (fault_latched !== expected_latched) ||
                (saved_fault_code !== expected_saved_code)) begin

                errors = errors + 1;

                $display("FAIL: %0s", test_name);

                $display("Fault actual=%b expected=%b",
                         fault, (expected_code != NO_FAULT));

                $display("Fault code actual=%b expected=%b",
                         fault_code, expected_code);

                $display("Register write actual=%b expected=%b",
                         safe_rd_write, expected_rd_write);

                $display("Memory read actual=%b expected=%b",
                         mem_read_req, expected_mem_read);

                $display("Memory write actual=%b expected=%b",
                         mem_write_req, expected_mem_write);

                $display("Latched actual=%b expected=%b",
                         fault_latched, expected_latched);

                $display("Saved code actual=%b expected=%b",
                         saved_fault_code, expected_saved_code);

            end

            else begin

                $display("PASS: %0s Fault=%b Code=%b Latched=%b",
                         test_name, fault, fault_code,
                         fault_latched);

            end

        end

    endtask

    initial begin

        clk = 1'b0;
        checks = 0;
        errors = 0;

        reset_controller;

        $display("NORMAL OPERATION TESTS");

        check_outputs("RESET",
                      NO_FAULT, 0, 0, 0, 0, NO_FAULT);

        clear_inputs;
        rd_write = 1'b1;

        check_outputs("NORMAL REGISTER WRITE",
                      NO_FAULT, 1, 0, 0, 0, NO_FAULT);

        clear_inputs;
        mem_read = 1'b1;
        rd_write = 1'b1;

        check_outputs("NORMAL LOAD",
                      NO_FAULT, 1, 1, 0, 0, NO_FAULT);

        clear_inputs;
        mem_write = 1'b1;

        check_outputs("NORMAL STORE",
                      NO_FAULT, 0, 0, 1, 0, NO_FAULT);

        $display("REGISTER PARITY TESTS");

        clear_inputs;
        rs1_used = 1'b1;
        rs1_error = 1'b1;
        rd_write = 1'b1;

        check_outputs("RS1 PARITY ERROR",
                      RS1_PARITY, 0, 0, 0, 0, NO_FAULT);

        clear_inputs;
        rs2_used = 1'b1;
        rs2_error = 1'b1;
        rd_write = 1'b1;

        check_outputs("RS2 PARITY ERROR",
                      RS2_PARITY, 0, 0, 0, 0, NO_FAULT);

        clear_inputs;
        rs1_error = 1'b1;
        rs1_used = 1'b0;
        rd_write = 1'b1;

        check_outputs("UNUSED RS1 ERROR",
                      NO_FAULT, 1, 0, 0, 0, NO_FAULT);

        clear_inputs;
        rs2_error = 1'b1;
        rs2_used = 1'b0;
        rd_write = 1'b1;

        check_outputs("UNUSED RS2 ERROR",
                      NO_FAULT, 1, 0, 0, 0, NO_FAULT);

        clear_inputs;
        rs1_error = 1'b1;
        rs2_error = 1'b1;
        rd_write = 1'b1;

        check_outputs("BOTH REGISTERS UNUSED",
                      NO_FAULT, 1, 0, 0, 0, NO_FAULT);

        $display("INSTRUCTION FAULT TESTS");

        clear_inputs;
        instruction_access_fault = 1'b1;
        rd_write = 1'b1;

        check_outputs("INSTRUCTION ACCESS FAULT",
                      INST_ACCESS, 0, 0, 0, 0, NO_FAULT);

        clear_inputs;
        illegal_instruction = 1'b1;
        rd_write = 1'b1;

        check_outputs("ILLEGAL INSTRUCTION",
                      ILLEGAL_INST, 0, 0, 0, 0, NO_FAULT);

        clear_inputs;
        instruction_misaligned = 1'b1;
        rd_write = 1'b1;

        check_outputs("INSTRUCTION MISALIGNMENT",
                      INST_MISALIGN, 0, 0, 0, 0, NO_FAULT);

        $display("DATA MEMORY FAULT TESTS");

        clear_inputs;
        data_misaligned = 1'b1;
        mem_read = 1'b1;
        rd_write = 1'b1;

        check_outputs("MISALIGNED LOAD",
                      DATA_MISALIGN, 0, 1, 0, 0, NO_FAULT);

        clear_inputs;
        data_access_fault = 1'b1;
        mem_read = 1'b1;
        rd_write = 1'b1;

        check_outputs("DATA ACCESS FAULT",
                      DATA_ACCESS, 0, 1, 0, 0, NO_FAULT);

        clear_inputs;
        parity_error = 1'b1;
        mem_read = 1'b1;
        rd_write = 1'b1;

        check_outputs("DATA PARITY ERROR",
                      DATA_PARITY, 0, 1, 0, 0, NO_FAULT);

        clear_inputs;
        mem_read = 1'b1;
        mem_write = 1'b1;
        rd_write = 1'b1;

        check_outputs("MEMORY CONFLICT",
                      MEM_CONFLICT, 0, 0, 0, 0, NO_FAULT);

        $display("MEMORY PROTECTION TESTS");

        clear_inputs;
        rs1_used = 1'b1;
        rs1_error = 1'b1;
        mem_write = 1'b1;

        check_outputs("CORRUPTED STORE ADDRESS",
                      RS1_PARITY, 0, 0, 0, 0, NO_FAULT);

        clear_inputs;
        rs2_used = 1'b1;
        rs2_error = 1'b1;
        mem_write = 1'b1;

        check_outputs("CORRUPTED STORE DATA",
                      RS2_PARITY, 0, 0, 0, 0, NO_FAULT);

        clear_inputs;
        rs1_used = 1'b1;
        rs1_error = 1'b1;
        mem_read = 1'b1;
        rd_write = 1'b1;

        check_outputs("CORRUPTED LOAD ADDRESS",
                      RS1_PARITY, 0, 0, 0, 0, NO_FAULT);

        clear_inputs;
        illegal_instruction = 1'b1;
        mem_write = 1'b1;

        check_outputs("ILLEGAL STORE BLOCKED",
                      ILLEGAL_INST, 0, 0, 0, 0, NO_FAULT);

        $display("FAULT PRIORITY TESTS");

        clear_inputs;
        rs1_used = 1'b1;
        rs2_used = 1'b1;
        rs1_error = 1'b1;
        rs2_error = 1'b1;

        check_outputs("RS1 PRIORITY OVER RS2",
                      RS1_PARITY, 0, 0, 0, 0, NO_FAULT);

        clear_inputs;
        illegal_instruction = 1'b1;
        rs1_used = 1'b1;
        rs1_error = 1'b1;

        check_outputs("ILLEGAL PRIORITY OVER RS1",
                      ILLEGAL_INST, 0, 0, 0, 0, NO_FAULT);

        clear_inputs;
        instruction_access_fault = 1'b1;
        illegal_instruction = 1'b1;
        rs1_used = 1'b1;
        rs1_error = 1'b1;
        parity_error = 1'b1;

        check_outputs("HIGHEST PRIORITY FAULT",
                      INST_ACCESS, 0, 0, 0, 0, NO_FAULT);

        clear_inputs;
        data_misaligned = 1'b1;
        data_access_fault = 1'b1;
        parity_error = 1'b1;

        check_outputs("DATA FAULT PRIORITY",
                      DATA_MISALIGN, 0, 0, 0, 0, NO_FAULT);

        $display("STICKY FAULT TESTS");

        clear_inputs;
        rs1_used = 1'b1;
        rs1_error = 1'b1;
        rd_write = 1'b1;

        check_outputs("FAULT BEFORE CLOCK",
                      RS1_PARITY, 0, 0, 0, 0, NO_FAULT);

        clock_pulse;

        check_outputs("FAULT AFTER CLOCK",
                      RS1_PARITY, 0, 0, 0, 1, RS1_PARITY);

        clear_inputs;

        check_outputs("FAULT RETENTION",
                      RS1_PARITY, 0, 0, 0, 1, RS1_PARITY);

        rd_write = 1'b1;

        check_outputs("LATCHED REGISTER BLOCK",
                      RS1_PARITY, 0, 0, 0, 1, RS1_PARITY);

        clear_inputs;
        mem_write = 1'b1;

        check_outputs("LATCHED STORE BLOCK",
                      RS1_PARITY, 0, 0, 0, 1, RS1_PARITY);

        clear_inputs;
        mem_read = 1'b1;

        check_outputs("LATCHED LOAD BLOCK",
                      RS1_PARITY, 0, 0, 0, 1, RS1_PARITY);

        clear_inputs;
        instruction_access_fault = 1'b1;

        clock_pulse;

        check_outputs("FIRST FAULT PRESERVED",
                      RS1_PARITY, 0, 0, 0, 1, RS1_PARITY);

        $display("RESET RECOVERY TESTS");

        reset_controller;

        check_outputs("FAULT CLEARED",
                      NO_FAULT, 0, 0, 0, 0, NO_FAULT);

        rd_write = 1'b1;

        check_outputs("REGISTER WRITE RECOVERY",
                      NO_FAULT, 1, 0, 0, 0, NO_FAULT);

        clear_inputs;
        mem_write = 1'b1;

        check_outputs("MEMORY WRITE RECOVERY",
                      NO_FAULT, 0, 0, 1, 0, NO_FAULT);

        $display("DATA PARITY LATCH TEST");

        clear_inputs;
        mem_read = 1'b1;
        rd_write = 1'b1;
        parity_error = 1'b1;

        clock_pulse;

        clear_inputs;

        check_outputs("DATA PARITY RETAINED",
                      DATA_PARITY, 0, 0, 0, 1, DATA_PARITY);

        reset_controller;

        check_outputs("FINAL RESET",
                      NO_FAULT, 0, 0, 0, 0, NO_FAULT);

        $display("================================");
        $display("TOTAL TESTS : %0d", checks);
        $display("PASSED      : %0d", checks - errors);
        $display("FAILED      : %0d", errors);
        $display("================================");

        if (errors == 0)
            $display("ALL FAULT CONTROLLER TESTS PASSED");
        else
            $display("FAULT CONTROLLER VERIFICATION FAILED");

        $finish;

    end

endmodule