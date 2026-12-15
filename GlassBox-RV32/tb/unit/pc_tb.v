`timescale 1ns / 1ps

module pc_tb;

    reg clk;
    reg rst;
    reg stall;
    reg fault;

    reg [31:0] alu_result;
    reg branch_taken;
    reg jump;
    reg jalr;

    wire [31:0] pc;
    wire [31:0] next_pc;
    wire [31:0] pc_plus4;
    wire instruction_misaligned;

    integer checks;
    integer errors;

    program_counter pc_register (
        .clk(clk),
        .rst(rst),
        .stall(stall),
        .fault(fault),
        .next_pc(next_pc),
        .pc(pc)
    );

    next_pc_logic pc_logic (
        .pc(pc),
        .alu_result(alu_result),
        .branch_taken(branch_taken),
        .jump(jump),
        .jalr(jalr),
        .next_pc(next_pc),
        .instruction_misaligned(instruction_misaligned),
        .pc_plus4(pc_plus4)
    );

    initial clk = 1'b0;

    always #5 clk = ~clk;

    task check_pc;

        input [255:0] test_name;
        input [31:0] target;
        input branch_in;
        input jump_in;
        input jalr_in;
        input stall_in;
        input fault_in;
        input reset_in;
        input [31:0] expected_pc;
        input expected_error;

        begin

            @(negedge clk);

            alu_result = target;
            branch_taken = branch_in;
            jump = jump_in;
            jalr = jalr_in;
            stall = stall_in;
            fault = fault_in;
            rst = reset_in;

            #1;

            checks = checks + 1;

            if (instruction_misaligned !== expected_error) begin
                errors = errors + 1;
                $display("FAIL: %0s alignment error", test_name);
                $display("Actual=%b Expected=%b",
                         instruction_misaligned, expected_error);
            end

            @(posedge clk);
            #1;

            if (pc !== expected_pc) begin

                errors = errors + 1;

                $display("FAIL: %0s", test_name);
                $display("Actual PC=%h Expected PC=%h",
                         pc, expected_pc);

            end

            else if (instruction_misaligned === expected_error) begin

                $display("PASS: %0s PC=%h", test_name, pc);

            end

        end

    endtask

    initial begin

        checks = 0;
        errors = 0;

        rst = 1'b1;
        stall = 1'b0;
        fault = 1'b0;

        alu_result = 32'd0;
        branch_taken = 1'b0;
        jump = 1'b0;
        jalr = 1'b0;

        @(posedge clk);
        #1;

        check_pc("RESET",
                 32'd0, 0, 0, 0, 0, 0, 1, 32'd0, 0);

        check_pc("NORMAL EXECUTION 1",
                 32'd0, 0, 0, 0, 0, 0, 0, 32'd4, 0);

        check_pc("NORMAL EXECUTION 2",
                 32'd0, 0, 0, 0, 0, 0, 0, 32'd8, 0);

        check_pc("BRANCH TAKEN",
                 32'd40, 1, 0, 0, 0, 0, 0, 32'd40, 0);

        check_pc("BRANCH NOT TAKEN",
                 32'd80, 0, 0, 0, 0, 0, 0, 32'd44, 0);

        check_pc("JAL",
                 32'd100, 0, 1, 0, 0, 0, 0, 32'd100, 0);

        check_pc("JALR",
                 32'd200, 0, 1, 1, 0, 0, 0, 32'd200, 0);

        check_pc("JALR CLEAR LSB",
                 32'd301, 0, 1, 1, 0, 0, 0, 32'd300, 0);

        check_pc("STALL",
                 32'd0, 0, 0, 0, 1, 0, 0, 32'd300, 0);

        check_pc("FAULT DETECTED",
                 32'd0, 0, 0, 0, 0, 1, 0, 32'd300, 0);

        check_pc("FAULT DURING JUMP",
                 32'd400, 0, 1, 0, 0, 1, 0, 32'd300, 0);

        check_pc("MISALIGNED BRANCH",
                 32'd102, 1, 0, 0, 0, 0, 0, 32'd300, 1);

        check_pc("MISALIGNED JAL",
                 32'd202, 0, 1, 0, 0, 0, 0, 32'd300, 1);

        check_pc("MISALIGNED JALR",
                 32'd303, 0, 1, 1, 0, 0, 0, 32'd300, 1);

        check_pc("BACKWARD BRANCH",
                 32'd20, 1, 0, 0, 0, 0, 0, 32'd20, 0);

        check_pc("RESUME EXECUTION",
                 32'd0, 0, 0, 0, 0, 0, 0, 32'd24, 0);

        check_pc("RESET PRIORITY",
                 32'd500, 0, 1, 0, 1, 1, 1, 32'd0, 0);

        $display("================================");
        $display("TOTAL TESTS : %0d", checks);
        $display("ERRORS      : %0d", errors);
        $display("================================");

        if (errors == 0)
            $display("ALL PC TESTS PASSED");
        else
            $display("PC VERIFICATION FAILED");

        $finish;

    end

endmodule