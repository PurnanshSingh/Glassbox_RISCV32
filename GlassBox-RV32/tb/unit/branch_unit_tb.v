`timescale 1ns / 1ps

module branch_unit_tb;

    reg [31:0] instruction;
    reg [31:0] rs1_data;
    reg [31:0] rs2_data;

    wire [6:0] opcode;
    wire [2:0] funct3;
    wire [6:0] funct7;

    wire [3:0] alu_op;
    wire alu_a_pc;
    wire alu_b_imm;
    wire rd_write;
    wire rs1_used;
    wire rs2_used;
    wire illegal_instruction;

    wire mem_read;
    wire mem_write;
    wire [1:0] mem_size;
    wire load_unsigned;
    wire wb_mem;

    wire branch;
    wire jump;
    wire jalr;
    wire wb_pc4;
    wire branch_taken;

    wire [5:0] controls;
    wire [3:0] branch_controls;
    wire [5:0] memory_controls;

    integer checks;
    integer errors;

    localparam BRANCH_CTRL  = 6'b110110;
    localparam JAL_CTRL     = 6'b111000;
    localparam JALR_CTRL    = 6'b011100;
    localparam INVALID_CTRL = 6'b000001;
    localparam ADD_CTRL     = 6'b001110;

    localparam BRANCH_MODE = 4'b1000;
    localparam JAL_MODE    = 4'b0101;
    localparam JALR_MODE   = 4'b0111;
    localparam NO_BRANCH   = 4'b0000;

    assign opcode = instruction[6:0];
    assign funct3 = instruction[14:12];
    assign funct7 = instruction[31:25];

    control_unit controller (
        .opcode(opcode),
        .funct3(funct3),
        .funct7(funct7),
        .alu_op(alu_op),
        .alu_a_pc(alu_a_pc),
        .alu_b_imm(alu_b_imm),
        .rd_write(rd_write),
        .rs1_used(rs1_used),
        .rs2_used(rs2_used),
        .illegal_instruction(illegal_instruction),
        .mem_read(mem_read),
        .mem_write(mem_write),
        .mem_size(mem_size),
        .load_unsigned(load_unsigned),
        .wb_mem(wb_mem),
        .branch(branch),
        .jump(jump),
        .jalr(jalr),
        .wb_pc4(wb_pc4)
    );

    branch_unit comparator (
        .rs1_data(rs1_data),
        .rs2_data(rs2_data),
        .funct3(funct3),
        .branch(branch),
        .branch_taken(branch_taken)
    );

    assign controls = {
        alu_a_pc,
        alu_b_imm,
        rd_write,
        rs1_used,
        rs2_used,
        illegal_instruction
    };

    assign branch_controls = {
        branch,
        jump,
        jalr,
        wb_pc4
    };

    assign memory_controls = {
        mem_read,
        mem_write,
        mem_size,
        load_unsigned,
        wb_mem
    };

    task check_branch;

        input [255:0] test_name;
        input [31:0] inst;
        input [31:0] a;
        input [31:0] b;
        input expected_taken;
        input [5:0] expected_controls;
        input [3:0] expected_branch_controls;

        begin

            instruction = inst;
            rs1_data = a;
            rs2_data = b;

            #10;

            checks = checks + 1;

            if ((branch_taken !== expected_taken) ||
                (controls !== expected_controls) ||
                (branch_controls !== expected_branch_controls) ||
                (memory_controls !== 6'b000000) ||
                (alu_op !== 4'b0000)) begin

                errors = errors + 1;

                $display("FAIL: %0s", test_name);
                $display("Instruction = %h", instruction);
                $display("A = %h B = %h", a, b);

                $display("Branch taken actual=%b expected=%b",
                         branch_taken, expected_taken);

                $display("Controls actual=%b expected=%b",
                         controls, expected_controls);

                $display("Branch controls actual=%b expected=%b",
                         branch_controls, expected_branch_controls);

                $display("Memory controls = %b", memory_controls);
                $display("ALU operation = %b", alu_op);

            end
            else begin

                $display("PASS: %0s A=%h B=%h taken=%b",
                         test_name, a, b, branch_taken);

            end
        end

    endtask

    initial begin

        checks = 0;
        errors = 0;
        instruction = 32'd0;
        rs1_data = 32'd0;
        rs2_data = 32'd0;

        $display("BEQ TESTS");

        check_branch("BEQ TAKEN", 32'h00208463,
                     32'd10, 32'd10, 1'b1,
                     BRANCH_CTRL, BRANCH_MODE);

        check_branch("BEQ NOT TAKEN", 32'h00208463,
                     32'd10, 32'd20, 1'b0,
                     BRANCH_CTRL, BRANCH_MODE);

        $display("BNE TESTS");

        check_branch("BNE TAKEN", 32'h00209463,
                     32'd10, 32'd20, 1'b1,
                     BRANCH_CTRL, BRANCH_MODE);

        check_branch("BNE NOT TAKEN", 32'h00209463,
                     32'd10, 32'd10, 1'b0,
                     BRANCH_CTRL, BRANCH_MODE);

        $display("BLT TESTS");

        check_branch("BLT TAKEN", 32'h0020C463,
                     32'd5, 32'd10, 1'b1,
                     BRANCH_CTRL, BRANCH_MODE);

        check_branch("BLT NOT TAKEN", 32'h0020C463,
                     32'd20, 32'd10, 1'b0,
                     BRANCH_CTRL, BRANCH_MODE);

        check_branch("BLT NEGATIVE", 32'h0020C463,
                     32'hFFFFFFFF, 32'd1, 1'b1,
                     BRANCH_CTRL, BRANCH_MODE);

        check_branch("BLT EQUAL", 32'h0020C463,
                     32'd10, 32'd10, 1'b0,
                     BRANCH_CTRL, BRANCH_MODE);

        $display("BGE TESTS");

        check_branch("BGE TAKEN", 32'h0020D463,
                     32'd20, 32'd10, 1'b1,
                     BRANCH_CTRL, BRANCH_MODE);

        check_branch("BGE NOT TAKEN", 32'h0020D463,
                     32'd5, 32'd10, 1'b0,
                     BRANCH_CTRL, BRANCH_MODE);

        check_branch("BGE EQUAL", 32'h0020D463,
                     32'd10, 32'd10, 1'b1,
                     BRANCH_CTRL, BRANCH_MODE);

        check_branch("BGE NEGATIVE", 32'h0020D463,
                     32'hFFFFFFFF, 32'd1, 1'b0,
                     BRANCH_CTRL, BRANCH_MODE);

        $display("BLTU TESTS");

        check_branch("BLTU TAKEN", 32'h0020E463,
                     32'd5, 32'd10, 1'b1,
                     BRANCH_CTRL, BRANCH_MODE);

        check_branch("BLTU NOT TAKEN", 32'h0020E463,
                     32'd20, 32'd10, 1'b0,
                     BRANCH_CTRL, BRANCH_MODE);

        check_branch("BLTU UNSIGNED", 32'h0020E463,
                     32'hFFFFFFFF, 32'd1, 1'b0,
                     BRANCH_CTRL, BRANCH_MODE);

        check_branch("BLTU EQUAL", 32'h0020E463,
                     32'd10, 32'd10, 1'b0,
                     BRANCH_CTRL, BRANCH_MODE);

        $display("BGEU TESTS");

        check_branch("BGEU TAKEN", 32'h0020F463,
                     32'd20, 32'd10, 1'b1,
                     BRANCH_CTRL, BRANCH_MODE);

        check_branch("BGEU NOT TAKEN", 32'h0020F463,
                     32'd5, 32'd10, 1'b0,
                     BRANCH_CTRL, BRANCH_MODE);

        check_branch("BGEU UNSIGNED", 32'h0020F463,
                     32'hFFFFFFFF, 32'd1, 1'b1,
                     BRANCH_CTRL, BRANCH_MODE);

        check_branch("BGEU EQUAL", 32'h0020F463,
                     32'd10, 32'd10, 1'b1,
                     BRANCH_CTRL, BRANCH_MODE);

        $display("JUMP TESTS");

        check_branch("JAL", 32'h008000EF,
                     32'd0, 32'd0, 1'b0,
                     JAL_CTRL, JAL_MODE);

        check_branch("JALR", 32'h004080E7,
                     32'd100, 32'd0, 1'b0,
                     JALR_CTRL, JALR_MODE);

        $display("INVALID INSTRUCTIONS");

        check_branch("INVALID BRANCH 1", 32'h0020A463,
                     32'd10, 32'd10, 1'b0,
                     INVALID_CTRL, NO_BRANCH);

        check_branch("INVALID BRANCH 2", 32'h0020B463,
                     32'd10, 32'd10, 1'b0,
                     INVALID_CTRL, NO_BRANCH);

        check_branch("INVALID JALR", 32'h004090E7,
                     32'd100, 32'd0, 1'b0,
                     INVALID_CTRL, NO_BRANCH);

        $display("NON BRANCH TEST");

        check_branch("ADD", 32'h002082B3,
                     32'd10, 32'd10, 1'b0,
                     ADD_CTRL, NO_BRANCH);

        $display("================================");
        $display("TOTAL TESTS : %0d", checks);
        $display("PASSED      : %0d", checks - errors);
        $display("FAILED      : %0d", errors);
        $display("================================");

        if (errors == 0)
            $display("ALL BRANCH AND JUMP TESTS PASSED");
        else
            $display("BRANCH VERIFICATION FAILED");

        $finish;

    end

endmodule