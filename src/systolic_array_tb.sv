// Testbench for the 4x4 Systolic Array
// Multiply a 4x4 matrix of all 1s by another 4x4 matrix of all 1s
// Expected: Every output should be 4 (since each dot product is 1*1 + 1*1 + 1*1 + 1*1 = 4)

`timescale 1ns/1ps

module systolic_array_tb;

    // 1. Parameters & Signals
    parameter int BUS_WIDTH = 16;
    parameter int ACCUMULATOR_WIDTH = 32;
    parameter int ROWS = 4;
    parameter int COLS = 4;

    logic clk = 0;
    logic rst_n;
    logic clear;
    logic drain;

    // Using unpacked format for the testbench signals makes assignment easier
    logic [ROWS-1:0][BUS_WIDTH-1:0] op_a_vector; 
    logic [COLS-1:0][BUS_WIDTH-1:0] op_b_vector;
    
    // The output comes out as a full row of 32-bit accumulators
    logic [COLS-1:0][ACCUMULATOR_WIDTH-1:0] out_data;

    // 2. Instantiate the Design Under Test (DUT)
    systolic_array #(
        .BUS_WIDTH(BUS_WIDTH),
        .ACCUMULATOR_WIDTH(ACCUMULATOR_WIDTH),
        .ROWS(ROWS),
        .COLS(COLS)
    ) dut (
        .clk(clk),
        .rst_n(rst_n),
        .clear(clear),
        .drain(drain),
        .op_a_vector(op_a_vector),
        .op_b_vector(op_b_vector),
        .out_data(out_data)
    );

    // 3. Clock Generation (10ns period -> 100MHz)
    always #5 clk = ~clk;

    // 4. Stimulus Block
    initial begin
        // Initialize everything to 0
        rst_n = 0;
        clear = 0;
        drain = 0;
        for (int i=0; i<ROWS; i++) op_a_vector[i] = 0;
        for (int i=0; i<COLS; i++) op_b_vector[i] = 0;

        $display("\n========================================");
        $display("--- Starting 4x4 Systolic Array Test ---");
        $display("========================================");
        
        repeat(2) @(posedge clk);
        rst_n = 1;
        $display("T=%0t | Reset De-asserted", $time);

        // ---------------------------------------------------------
        // PHASE 1: Feed the Skewed Data (Matrix of 1s)
        // ---------------------------------------------------------
        $display("\n--- Phase 1: Feeding Skewed Inputs ---");
        
        // Cycle 1: Row 0 / Col 0 enter
        @(negedge clk);
        op_a_vector[0] = 1; op_b_vector[0] = 1;
        
        // Cycle 2: Row 1 / Col 1 enter
        @(negedge clk);
        op_a_vector[1] = 1; op_b_vector[1] = 1;

        // Cycle 3: Row 2 / Col 2 enter
        @(negedge clk);
        op_a_vector[2] = 1; op_b_vector[2] = 1;

        // Cycle 4: Row 3 / Col 3 enter (All inputs are now streaming 1s)
        @(negedge clk);
        op_a_vector[3] = 1; op_b_vector[3] = 1;

        // Cycle 5: Row 0 / Col 0 finish (Pad with 0s)
        @(negedge clk);
        op_a_vector[0] = 0; op_b_vector[0] = 0;

        // Cycle 6: Row 1 / Col 1 finish
        @(negedge clk);
        op_a_vector[1] = 0; op_b_vector[1] = 0;

        // Cycle 7: Row 2 / Col 2 finish
        @(negedge clk);
        op_a_vector[2] = 0; op_b_vector[2] = 0;

        // Cycle 8: Row 3 / Col 3 finish (Matrix is fully inside the grid)
        @(negedge clk);
        op_a_vector[3] = 0; op_b_vector[3] = 0;


        // ---------------------------------------------------------
        // PHASE 2: Wait for Pipeline to Flush
        // ---------------------------------------------------------
        $display("T=%0t | Data fed. Waiting for math to propagate...", $time);
        // It takes a few cycles for the last calculation to reach PE[3][3]
        repeat(50) @(negedge clk);


        // ---------------------------------------------------------
        // PHASE 3: Drain the Results
        // ---------------------------------------------------------
        $display("\n--- Phase 3: Draining Results ---");
        @(negedge clk);
        drain = 1; // Turn the columns into shift registers
        
        // Drain Cycle 1 (Outputs Row 3 of the matrix)
        $display("T=%0t | Drain Row 3 Out: [%d, %d, %d, %d] (Expected: 4,4,4,4)", $time, out_data[0], out_data[1], out_data[2], out_data[3]);

        // Drain Cycle 2 (Outputs Row 2 of the matrix)
        @(negedge clk);
        $display("T=%0t | Drain Row 2 Out: [%d, %d, %d, %d] (Expected: 4,4,4,4)", $time, out_data[0], out_data[1], out_data[2], out_data[3]);

        // Drain Cycle 3 (Outputs Row 1 of the matrix)
        @(negedge clk);
        $display("T=%0t | Drain Row 1 Out: [%d, %d, %d, %d] (Expected: 4,4,4,4)", $time, out_data[0], out_data[1], out_data[2], out_data[3]);

        // Drain Cycle 4 (Outputs Row 0 of the matrix)
        @(negedge clk);
        $display("T=%0t | Drain Row 0 Out: [%d, %d, %d, %d] (Expected: 4,4,4,4)", $time, out_data[0], out_data[1], out_data[2], out_data[3]);
        

        drain = 0; // Stop draining

        $display("\n========================================");
        $display("--- Test Complete ---");
        $display("========================================\n");
        $finish;
    end

endmodule