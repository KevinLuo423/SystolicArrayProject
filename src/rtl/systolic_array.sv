module systolic_array #(
    parameter int BUS_WIDTH = 16,
    parameter int ACCUMULATOR_WIDTH = 32,
    parameter int ROWS = 4,
    parameter int COLS = 4
) (
    input logic clk,            // Clock
    input logic rst_n,          // Active-Low Reset

    input logic clear,          // Wipe accumulators of PES
    input logic drain,          // Start shifting results out the array

    input logic [ROWS-1 : 0] [BUS_WIDTH-1 : 0] op_a_vector, // Vector Input to Rows
    input logic [COLS-1 : 0] [BUS_WIDTH-1 : 0] op_b_vector, // Vector Input to Columns

    // Output:
    // Systolically propogate data out the bottom row of systolic array (drain)
    output logic [COLS-1 : 0] [ACCUMULATOR_WIDTH-1 : 0] out_data
);

    // Row Wires from the input at the left of the SysArr to the output at the right
    wire [BUS_WIDTH-1 : 0] row_wire [ROWS-1 : 0] [COLS : 0];
    // Column Wires from the input at the top of SysArr to the output at the bottom
    wire [BUS_WIDTH-1 : 0] col_wire [ROWS : 0] [COLS-1 : 0];
    // Accumulator output wires are like Column Wires since we propogate outputs down
    wire [ACCUMULATOR_WIDTH-1 : 0] acc_wire [ROWS : 0] [COLS-1 : 0];

    generate
        // Tie row inputs to first set of row wires
        for (genvar i = 0; i < ROWS; i++) begin : init_row_wires
            assign row_wire[i][0] = op_a_vector[i];
        end : init_row_wires

        // Tie col inputs to first set of col wires
        for (genvar j = 0; j < COLS; j++) begin : init_col_wires
            assign col_wire[0][j] = op_b_vector[j];
        end : init_col_wires

        // Init first set of acc wires to 0 for drains
        // Tie last set of acc wires to out data
        for (genvar k = 0; k < COLS; k++) begin : init_acc_wires
            assign acc_wire[0][k] = '0;
            assign out_data[k] = acc_wire[ROWS][k];
        end : init_acc_wires
    endgenerate

    generate
        for (genvar r = 0; r < ROWS; r++) begin : rows_in
            for (genvar c = 0; c < COLS; c++) begin : cols_in
                processing_element #(
                    .BUS_WIDTH(BUS_WIDTH),
                    .ACCUMULATOR_WIDTH(ACCUMULATOR_WIDTH)
                ) PE_inst (
                    // Input
                    .clk(clk),              // Clock
                    .rst_n(rst_n),          // Active-Low Reset

                    .op_a(row_wire[r][c]),     // Next Operand A
                    .op_b(col_wire[r][c]),     // Next Operand B
                    .in_accumulator(acc_wire[r][c]),     // Take accumulator data if draining data

                    .clear(clear),          // Clear accumulator only
                    .drain(drain),          // Pass accumulator data down

                    // Output
                    .out_a(row_wire[r][c+1]),  // Registered Operand A
                    .out_b(col_wire[r+1][c]),  // Registered Operand B
     
                    .out_accumulator(acc_wire[r+1][c]) // Current stored result
                );
            end : cols_in
        end : rows_in
    endgenerate



endmodule