`timescale 1ns/1ps

module controller_tb;

    // 1. Parameters
    parameter int BUS_WIDTH         = 16;
    parameter int ACCUMULATOR_WIDTH = 32;
    parameter int INSTR_WIDTH       = 32;
    parameter int ADDR_WIDTH        = 10;
    parameter int ROWS              = 4;
    parameter int COLS              = 4;

    localparam int DATA_IN  = ROWS * BUS_WIDTH;
    localparam int DATA_OUT = COLS * ACCUMULATOR_WIDTH;

    // 2. Signals
    logic clk = 0;
    logic rst_n;
    logic ap_start;
    logic ap_done;

    logic [ADDR_WIDTH-1:0]  instr_addr;
    logic [INSTR_WIDTH-1:0] instr;
    logic                   instr_en;

    logic [ADDR_WIDTH-1:0] addr_a;
    logic [DATA_IN-1:0]    data_a;

    logic [ADDR_WIDTH-1:0] addr_b;
    logic [DATA_IN-1:0]    data_b;

    logic [ADDR_WIDTH-1:0] addr_o;
    logic [DATA_OUT-1:0]   data_o;
    logic                  we_o;

    logic clear;
    logic drain;

    logic [ROWS-1:0][BUS_WIDTH-1:0] op_a_vector;
    logic [COLS-1:0][BUS_WIDTH-1:0] op_b_vector;
    logic [DATA_OUT-1:0]            array_out;

    // 3. Instantiate the DUT
    controller #(
        .BUS_WIDTH(BUS_WIDTH),
        .ACCUMULATOR_WIDTH(ACCUMULATOR_WIDTH),
        .INSTR_WIDTH(INSTR_WIDTH),
        .ADDR_WIDTH(ADDR_WIDTH),
        .ROWS(ROWS),
        .COLS(COLS)
    ) dut (.*); // .* automatically connects signals with matching names

    // 4. Clock Generation (100 MHz)
    always #5 clk = ~clk;

    // 5. Mock Memory Blocks (Combinational)
    // Instruction Memory: Sequence is [K=4, K=8, K=0 (End)]
    always_comb begin
        if (instr_addr == 0)      instr = 32'd4;
        else if (instr_addr == 1) instr = 32'd8;
        else                      instr = 32'd0;
    end

    // Data Memory A & B: Feed recognizable patterns based on the address
    // We will feed hex values so they are easy to track in the staircase
    always_comb begin
        // Format: {Row3, Row2, Row1, Row0}
        // Addr 0 -> {3000, 2000, 1000, 0000}
        // Addr 1 -> {3001, 2001, 1001, 0001}
        data_a = { 
            16'h3000 + addr_a, 
            16'h2000 + addr_a, 
            16'h1000 + addr_a, 
            16'h0000 + addr_a 
        };
        
        // Format: {Col3, Col2, Col1, Col0}
        data_b = { 
            16'hC000 + addr_b, 
            16'hB000 + addr_b, 
            16'hA000 + addr_b, 
            16'h9000 + addr_b 
        };
    end

    // Mock Array Output (Just to ensure data_o gets it)
    assign array_out = 128'hDEADBEEF_CAFEBABE_01234567_89ABCDEF;


    // 6. Stimulus & Main Test Sequence
    initial begin
        // Initialize
        rst_n    = 0;
        ap_start = 0;

        $display("\n=========================================");
        $display("--- Starting Controller FSM Test ---");
        $display("=========================================\n");

        // Release reset
        repeat(2) @(posedge clk);
        rst_n = 1;

        // Pulse ap_start
        @(posedge clk);
        ap_start = 1;
        @(posedge clk);
        ap_start = 0;

        // Wait for execution to finish
        wait(ap_done == 1);
        
        $display("\n=========================================");
        $display("--- Test Complete: ap_done asserted ---");
        $display("=========================================\n");
        $finish;
    end

    // 7. Cycle-by-Cycle Monitor
    // This will print the state and the Skew Vectors on the falling edge
    always @(negedge clk) begin
        if (rst_n) begin
            // Convert state enum to a readable string for the terminal
            string state_name;
            case (dut.state)
                0: state_name = "IDLE   ";
                1: state_name = "FETCH  ";
                2: state_name = "DECODE ";
                3: state_name = "EXECUTE";
                4: state_name = "WAIT   ";
                5: state_name = "DRAIN  ";
                6: state_name = "DONE   ";
                default: state_name = "UNKNOWN";
            endcase

            $display("T=%0t | %s | clr:%b drn:%b | we_o:%b | Addr (I:%0d A:%0d O:%0d) | Skewed A: [R3:%h, R2:%h, R1:%h, R0:%h]", 
                $time, 
                state_name, 
                clear, 
                drain, 
                we_o,
                instr_addr, 
                addr_a, 
                addr_o,
                op_a_vector[3], 
                op_a_vector[2], 
                op_a_vector[1], 
                op_a_vector[0]
            );
        end
    end

endmodule