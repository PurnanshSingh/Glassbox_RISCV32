`timescale 1ns / 1ps

module datapath_mux_tb;

    reg [31:0] rs1_data;
    reg [31:0] rs2_data;
    reg [31:0] immediate;
    reg [31:0] pc;
    reg [31:0] pc_plus4;
    reg [31:0] alu_result;
    reg [31:0] memory_data;

    reg alu_a_pc;
    reg alu_b_imm;
    reg wb_mem;
    reg wb_pc4;

    wire [31:0] alu_a;
    wire [31:0] alu_b;
    wire [31:0] writeback_data;

    integer checks;
    integer errors;

    datapath_mux dut (
        .rs1_data(rs1_data),
        .rs2_data(rs2_data),
        .immediate(immediate),
        .pc(pc),
        .pc_plus4(pc_plus4),
        .alu_result(alu_result),
        .memory_data(memory_data),
        .alu_a_pc(alu_a_pc),
        .alu_b_imm(alu_b_imm),
        .wb_mem(wb_mem),
        .wb_pc4(wb_pc4),
        .alu_a(alu_a),
        .alu_b(alu_b),
        .writeback_data(writeback_data)
    );

    task check_mux;

        input [3:0] control;
        input [31:0] expected_a;
        input [31:0] expected_b;
        input [31:0] expected_wb;

        begin

            {alu_a_pc, alu_b_imm, wb_pc4, wb_mem} = control;

            #10;

            checks = checks + 1;

            if ((alu_a !== expected_a) ||
                (alu_b !== expected_b) ||
                (writeback_data !== expected_wb)) begin

                errors = errors + 1;

                $display("FAIL: Test %0d", checks);

                $display("Control = %b", control);

                $display("ALU A actual=%h expected=%h",
                         alu_a, expected_a);

                $display("ALU B actual=%h expected=%h",
                         alu_b, expected_b);

                $display("Writeback actual=%h expected=%h",
                         writeback_data, expected_wb);

            end

            else begin

                $display("PASS: Test %0d Control=%b A=%h B=%h WB=%h",
                         checks, control, alu_a, alu_b,
                         writeback_data);

            end

        end

    endtask

    task run_tests;

        begin

            check_mux(4'b0000, rs1_data, rs2_data, alu_result);

            check_mux(4'b0001, rs1_data, rs2_data, memory_data);

            check_mux(4'b0010, rs1_data, rs2_data, pc_plus4);

            check_mux(4'b0011, rs1_data, rs2_data, 32'd0);

            check_mux(4'b0100, rs1_data, immediate, alu_result);

            check_mux(4'b0101, rs1_data, immediate, memory_data);

            check_mux(4'b0110, rs1_data, immediate, pc_plus4);

            check_mux(4'b0111, rs1_data, immediate, 32'd0);

            check_mux(4'b1000, pc, rs2_data, alu_result);

            check_mux(4'b1001, pc, rs2_data, memory_data);

            check_mux(4'b1010, pc, rs2_data, pc_plus4);

            check_mux(4'b1011, pc, rs2_data, 32'd0);

            check_mux(4'b1100, pc, immediate, alu_result);

            check_mux(4'b1101, pc, immediate, memory_data);

            check_mux(4'b1110, pc, immediate, pc_plus4);

            check_mux(4'b1111, pc, immediate, 32'd0);

        end

    endtask

    initial begin

        checks = 0;
        errors = 0;

        alu_a_pc = 1'b0;
        alu_b_imm = 1'b0;
        wb_mem = 1'b0;
        wb_pc4 = 1'b0;

        $display("DATASET 1");

        rs1_data = 32'd10;
        rs2_data = 32'd20;
        immediate = 32'd50;
        pc = 32'd100;
        pc_plus4 = 32'd104;
        alu_result = 32'd30;
        memory_data = 32'd500;

        run_tests;

        $display("DATASET 2");

        rs1_data = 32'hFFFFFFFF;
        rs2_data = 32'h80000000;
        immediate = 32'hFFFFFFFC;
        pc = 32'h00001000;
        pc_plus4 = 32'h00001004;
        alu_result = 32'hDEADBEEF;
        memory_data = 32'hCAFEBABE;

        run_tests;

        $display("================================");
        $display("TOTAL TESTS : %0d", checks);
        $display("PASSED      : %0d", checks - errors);
        $display("FAILED      : %0d", errors);
        $display("================================");

        if (errors == 0)
            $display("ALL DATAPATH MUX TESTS PASSED");
        else
            $display("DATAPATH MUX VERIFICATION FAILED");

        $finish;

    end

endmodule