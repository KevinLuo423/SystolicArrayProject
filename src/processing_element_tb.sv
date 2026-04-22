`timescale 1ns/1ps

module processing_element_tb;

    // 1. Parameters & Signals
    parameter int BUS_WIDTH = 16;
    parameter int ACCUMULATOR_WIDTH = 32;

    logic clk = 0;
    logic rst_n;
    logic [BUS_WIDTH-1:0] op_a, op_b;
    logic clear;

    wire [BUS_WIDTH-1:0] out_a, out_b;
    wire [ACCUMULATOR_WIDTH-1:0] out_accumulator;

    logic drain;
    logic signed [ACCUMULATOR_WIDTH-1:0] in_accumulator;

    // 2. Instantiate the Design Under Test (DUT)
    processing_element #(
        .BUS_WIDTH(BUS_WIDTH),
        .ACCUMULATOR_WIDTH(ACCUMULATOR_WIDTH)
    ) dut (
        .clk(clk),
        .rst_n(rst_n),
        .op_a(op_a),
        .op_b(op_b),
        .in_accumulator(in_accumulator), 
        .clear(clear),
        .drain(drain),                   
        .out_a(out_a),
        .out_b(out_b),
        .out_accumulator(out_accumulator)
    );

    // 3. Clock Generation (10ns period -> 100MHz)
    always #5 clk = ~clk;

    // 4. Stimulus Block
    initial begin
        // Initialize
        rst_n = 0;
        clear = 0;
        op_a = 0;
        op_b = 0;

        drain = 0;
        in_accumulator = 0;

        // Reset the system
        $display("\n--- Starting Sanity Check ---");
        repeat(2) @(posedge clk);
        rst_n = 1;
        $display("T=%0t | Reset De-asserted", $time);

        // Cycle 0: Feed 5, 5
        @(negedge clk);
        op_a = 5; op_b = 5;
        $display("T=%0t | Feed A: %d, B: %d | Acc: %d (Expected 0)", $time, op_a, op_b, out_accumulator);

        // Cycle 1: Feed 12, 3 (5*5 should be calculating now)
        @(negedge clk);
        op_a = 12; op_b = 3;
        $display("T=%0t | Feed A: %d, B: %d | Acc: %d (Expected 0)", $time, op_a, op_b, out_accumulator);

        // Cycle 2: Feed 15, 4 (25 should appear in accumulator)
        @(negedge clk);
        op_a = 15; op_b = 4;
        $display("T=%0t | Feed A: %d, B: %d | Acc: %d (Expected 25)", $time, op_a, op_b, out_accumulator);

        // Cycle 3: Check Result (25 + 36 = 61)
        @(negedge clk);
        $display("T=%0t | Final Check             | Acc: %d (Expected 61)", $time, out_accumulator);

        // Test the Clear signal
        clear = 1;
        @(negedge clk);
        clear = 0;
        $display("T=%0t | Clear Pulsed            | Acc: %d (Expected 0)", $time, out_accumulator);

        $display("--- Test Complete ---\n");
        $finish;
    end

endmodule