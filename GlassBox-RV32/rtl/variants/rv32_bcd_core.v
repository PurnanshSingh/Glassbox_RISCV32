`timescale 1ns / 1ps

module rv32_bcd_core #(
    parameter MODE = 1,
    parameter IMEM_ADDR_WIDTH = 8,
    parameter EPOCH_BITS = 3,
    parameter INIT_FILE = ""
)(
    input wire clk,
    input wire rst,

    input wire prog_mode,
    input wire prog_we,
    input wire [31:0] prog_addr,
    input wire [31:0] prog_data,

    output wire prog_error,

    output wire [31:0] pc,
    output wire [31:0] instruction,
    output wire [31:0] alu_result,
    output wire [31:0] writeback_data,

    output wire fault,
    output wire [3:0] fault_code,
    output wire cpu_halt,
    output wire [3:0] diagnostic_code,

    output wire ecall,
    output wire ebreak,

    output wire diagnostic_fault,
    output wire record_valid,

    output wire [31:0] fault_cycle,
    output wire [31:0] fault_pc,
    output wire [31:0] fault_instruction,

    output wire [EPOCH_BITS-1:0] fault_phase,

    output wire [4:0] fault_rs1,
    output wire [4:0] fault_rs2,

    output wire fault_rs1_error,
    output wire fault_rs2_error,

    output wire fault_rs1_metadata_error,
    output wire fault_rs2_metadata_error,

    output wire [2:0] fault_rs1_history,
    output wire [2:0] fault_rs2_history,

    output wire [(MODE == 3 ? EPOCH_BITS : 31):0] fault_rs1_window,
    output wire [(MODE == 3 ? EPOCH_BITS : 31):0] fault_rs2_window,

    output wire [2:0] fault_rs1_status,
    output wire [2:0] fault_rs2_status,

    output wire fault_rs1_window_valid,
    output wire fault_rs2_window_valid
);

    wire core_rst;
    wire execution_enable;
    wire monitor_enable;

    wire [31:0] next_pc;
    wire [31:0] pc_plus4;

    wire [6:0] opcode;
    wire [4:0] rd;
    wire [2:0] funct3;
    wire [4:0] rs1;
    wire [4:0] rs2;
    wire [6:0] funct7;

    wire [31:0] rs1_data;
    wire [31:0] rs2_data;

    wire rs1_error;
    wire rs2_error;

    wire [31:0] immediate;

    wire [3:0] alu_op;
    wire [31:0] alu_a;
    wire [31:0] alu_b;
    wire zero;

    wire alu_a_pc;
    wire alu_b_imm;
    wire rd_write;

    wire rs1_used;
    wire rs2_used;

    wire illegal_instruction;
    wire final_illegal_instruction;

    wire mem_read;
    wire mem_write;
    wire [1:0] mem_size;
    wire load_unsigned;
    wire wb_mem;

    wire [31:0] memory_data;

    wire branch;
    wire branch_taken;
    wire jump;
    wire jalr;
    wire wb_pc4;

    wire instruction_access_fault;
    wire instruction_misaligned;

    wire data_access_fault;
    wire data_misaligned;
    wire parity_error;

    wire safe_rd_write;
    wire mem_read_req;
    wire mem_write_req;

    wire protected_rd_write;
    wire protected_mem_read;
    wire protected_mem_write;

    wire monitored_rs1_used;
    wire monitored_rs2_used;

    wire fault_latched;
    wire [3:0] saved_fault_code;

    wire fence;
    wire system_valid;
    wire system_exception;
    wire [3:0] exception_code;

    assign core_rst = rst || prog_mode;

    assign execution_enable = !core_rst;

    assign final_illegal_instruction =
        illegal_instruction && !system_valid;

    assign monitor_enable =
        execution_enable &&
        !fault_latched &&
        !system_exception;

    assign monitored_rs1_used =
        rs1_used &&
        !final_illegal_instruction &&
        !instruction_access_fault;

    assign monitored_rs2_used =
        rs2_used &&
        !final_illegal_instruction &&
        !instruction_access_fault;

    assign cpu_halt =
        execution_enable &&
        (fault || system_exception || diagnostic_fault);

    assign diagnostic_code =
        core_rst ? 4'b0000 :
        fault ? fault_code :
        exception_code;

    assign protected_rd_write =
        safe_rd_write &&
        execution_enable &&
        !diagnostic_fault &&
        !system_exception &&
        (rd != 5'd0);

    assign protected_mem_read =
        mem_read_req &&
        execution_enable &&
        !diagnostic_fault &&
        !system_exception;

    assign protected_mem_write =
        mem_write_req &&
        execution_enable &&
        !diagnostic_fault &&
        !system_exception;

    program_counter u_pc (
        .clk(clk),
        .rst(core_rst),
        .stall(1'b0),
        .fault(cpu_halt),
        .next_pc(next_pc),
        .pc(pc)
    );

    programmable_instruction_memory #(
        .ADDR_WIDTH(IMEM_ADDR_WIDTH),
        .INIT_FILE(INIT_FILE)
    ) u_imem (
        .clk(clk),
        .address(pc),
        .prog_mode(prog_mode),
        .prog_we(prog_we),
        .prog_addr(prog_addr),
        .prog_data(prog_data),
        .instruction(instruction),
        .instruction_access_fault(instruction_access_fault),
        .prog_error(prog_error)
    );

    instruction_fields u_fields (
        .instruction(instruction),
        .opcode(opcode),
        .rd(rd),
        .funct3(funct3),
        .rs1(rs1),
        .rs2(rs2),
        .funct7(funct7)
    );

    control_unit u_control (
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

    system_unit u_system (
        .instruction(instruction),
        .fence(fence),
        .ecall(ecall),
        .ebreak(ebreak),
        .system_valid(system_valid),
        .system_exception(system_exception),
        .exception_code(exception_code)
    );

    regfile u_regfile (
        .clk(clk),
        .rst(core_rst),

        .rs1_addr(rs1),
        .rs1_data(rs1_data),
        .rs1_error(rs1_error),

        .rs2_addr(rs2),
        .rs2_data(rs2_data),
        .rs2_error(rs2_error),

        .rd_write(protected_rd_write),
        .rd_addr(rd),
        .rd_data(writeback_data)
    );

    imm_gen u_imm_gen (
        .instruction(instruction),
        .immediate(immediate)
    );

    datapath_mux u_mux (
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

    alu32 u_alu (
        .A(alu_a),
        .B(alu_b),
        .opcode(alu_op),
        .result(alu_result),
        .zero(zero)
    );

    branch_unit u_branch (
        .rs1_data(rs1_data),
        .rs2_data(rs2_data),
        .funct3(funct3),
        .branch(branch),
        .branch_taken(branch_taken)
    );

    next_pc_logic u_next_pc (
        .pc(pc),
        .alu_result(alu_result),
        .branch_taken(branch_taken),
        .jump(jump),
        .jalr(jalr),
        .next_pc(next_pc),
        .instruction_misaligned(instruction_misaligned),
        .pc_plus4(pc_plus4)
    );

    data_memory u_dmem (
        .clk(clk),
        .rst(core_rst),

        .address(alu_result),
        .write_data(rs2_data),

        .mem_read(protected_mem_read),
        .mem_write(protected_mem_write),
        .mem_size(mem_size),
        .load_unsigned(load_unsigned),

        .read_data(memory_data),
        .data_misaligned(data_misaligned),
        .data_access_fault(data_access_fault),
        .parity_error(parity_error)
    );

    fault_controller u_fault (
        .clk(clk),
        .rst(core_rst),

        .rs1_error(rs1_error),
        .rs2_error(rs2_error),
        .rs1_used(rs1_used),
        .rs2_used(rs2_used),

        .illegal_instruction(final_illegal_instruction),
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

    rv32_bcd_monitor #(
        .MODE(MODE),
        .EPOCH_BITS(EPOCH_BITS)
    ) u_monitor (
        .clk(clk),
        .rst(core_rst),
        .enable(monitor_enable),

        .pc(pc),
        .instruction(instruction),

        .rs1(rs1),
        .rs2(rs2),
        .rd(rd),

        .rs1_used(monitored_rs1_used),
        .rs2_used(monitored_rs2_used),

        .rs1_error(rs1_error),
        .rs2_error(rs2_error),

        .rd_write(protected_rd_write),

        .diagnostic_fault(diagnostic_fault),
        .record_valid(record_valid),

        .fault_cycle(fault_cycle),
        .fault_pc(fault_pc),
        .fault_instruction(fault_instruction),

        .fault_phase(fault_phase),

        .fault_rs1(fault_rs1),
        .fault_rs2(fault_rs2),

        .fault_rs1_error(fault_rs1_error),
        .fault_rs2_error(fault_rs2_error),

        .fault_rs1_metadata_error(fault_rs1_metadata_error),
        .fault_rs2_metadata_error(fault_rs2_metadata_error),

        .fault_rs1_history(fault_rs1_history),
        .fault_rs2_history(fault_rs2_history),

        .fault_rs1_window(fault_rs1_window),
        .fault_rs2_window(fault_rs2_window),

        .fault_rs1_status(fault_rs1_status),
        .fault_rs2_status(fault_rs2_status),

        .fault_rs1_window_valid(fault_rs1_window_valid),
        .fault_rs2_window_valid(fault_rs2_window_valid)
    );

endmodule
