module processing_element #(
    parameter int BUS_WIDTH = 16,
    parameter int ACCUMULATOR_WIDTH = 32
) (
    // Input
    input  logic                         clk,      // Clock
    input  logic                         rst_n,     // Active-Low Reset

    input  logic [BUS_WIDTH-1:0]         op_a,     // Next Operand A
    input  logic [BUS_WIDTH-1:0]         op_b,     // Next Operand B
    input  logic [ACCUMULATOR_WIDTH-1:0] in_accumulator, // Store given accumulator value for draining

    input  logic                         clear,    // Clear accumulator only
    input  logic                         drain,    // Start draining results

    // Output
    output logic [BUS_WIDTH-1:0]         out_a,    // Registered Operand A
    output logic [BUS_WIDTH-1:0]         out_b,    // Registered Operand B

    output logic [ACCUMULATOR_WIDTH-1:0] out_accumulator // Output current stored result
);

// Registers
reg [BUS_WIDTH-1 : 0] reg_a, reg_b;                 // Operands that multiplier and adder use
reg [ACCUMULATOR_WIDTH-1 : 0] accumulator;          // Running sum of all previous results
wire [ACCUMULATOR_WIDTH-1 : 0] product;             // Multiplier output: product of both operands
wire [ACCUMULATOR_WIDTH-1 : 0] next_accumulator;    //adder output: multipler_o + accumulator (prev result)

// Combinational Logic
assign product = reg_a * reg_b; // Multiplier
assign next_accumulator = (clear) ? '0 : ( // Accumulate Adder
    (drain) ? in_accumulator : (accumulator + product)
);
assign out_a = reg_a;
assign out_b = reg_b;
assign out_accumulator = accumulator;

// Sequential Logic
always_ff @(posedge clk) begin
    if (!rst_n) begin
        reg_a <= '0;
        reg_b <= '0;
        accumulator <= '0;
    end else begin
        reg_a <= op_a;
        reg_b <= op_b;
        accumulator <= next_accumulator;
    end

end

endmodule