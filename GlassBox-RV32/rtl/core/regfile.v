module regfile (
    input wire clk,
    input wire rst,              // synchronous, active high

    input wire [4:0] rs1_addr,
    output reg [31:0] rs1_data,
    output reg rs1_error,

    input wire [4:0] rs2_addr,
    output reg [31:0] rs2_data,
    output reg rs2_error,

    input wire rd_write,
    input wire [4:0] rd_addr,
    input wire [31:0] rd_data
);

    // x0 is not stored. The array contains x1 through x31.
    reg [31:0] registers [1:31];
    reg parity [1:31];

    integer i;

    // Write data and its parity on the rising clock edge.
    always @(posedge clk) begin
        if (rst) begin
            for (i = 1; i < 32; i = i + 1) begin
                registers[i] <= 32'b0;
                parity[i] <= 1'b0;
            end
        end
        else if (rd_write && (rd_addr != 5'd0)) begin
            registers[rd_addr] <= rd_data;
            parity[rd_addr] <= ^rd_data;
        end
    end

    // Reads happen immediately; parity is checked on each read.
    always @(*) begin
        rs1_data = 32'b0;
        rs1_error = 1'b0;

        if (rs1_addr != 5'd0) begin
            rs1_data = registers[rs1_addr];
            rs1_error = ((^registers[rs1_addr]) != parity[rs1_addr]);
        end

        rs2_data = 32'b0;
        rs2_error = 1'b0;

        if (rs2_addr != 5'd0) begin
            rs2_data = registers[rs2_addr];
            rs2_error = ((^registers[rs2_addr]) != parity[rs2_addr]);
        end
    end

endmodule