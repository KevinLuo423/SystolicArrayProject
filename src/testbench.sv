`timescale 1ns/1ps

module testbench;

    // =========================================================
    // 1. Parameters & Signals
    // =========================================================
    parameter int BUS_WIDTH         = 16;
    parameter int ACCUMULATOR_WIDTH = 32;
    parameter int INSTR_WIDTH       = 32;
    parameter int ADDR_WIDTH        = 10;
    parameter int ROWS       = 4;
    parameter int COLS       = 4;
    
    localparam int DATA_IN          = 4 * BUS_WIDTH;
    localparam int DATA_OUT         = 4 * ACCUMULATOR_WIDTH;

    logic clk = 0;
    logic rst_n;

    // Host write pins tied to 0 since we use .mem files now
    logic enA = 0, enB = 0, enI = 0;
    logic [ADDR_WIDTH-1:0] addrA = 0, addrB = 0, addrI = 0;
    logic [DATA_IN-1:0]    dataA = 0, dataB = 0;
    logic [INSTR_WIDTH-1:0] dataI = 0;
    
    logic [ADDR_WIDTH-1:0] addrO;
    logic [COLS-1:0][ACCUMULATOR_WIDTH-1:0] dataO;
    logic ap_start, ap_done;

    // =========================================================
    // 2. DUT Instantiation (Files Loaded Here)
    // =========================================================
    top_module #(
        .BUS_WIDTH(BUS_WIDTH),
        .ACCUMULATOR_WIDTH(ACCUMULATOR_WIDTH),
        .INSTR_WIDTH(INSTR_WIDTH),
        .ADDR_WIDTH(ADDR_WIDTH),
        .ROWS(ROWS),
        .COLS(COLS)
    ) dut (.*); // The .* wildcard cleanly connects all identically named pins!

    // =========================================================
    // 3. Clock Generation (100 MHz)
    // =========================================================
    always #5 clk = ~clk;

    // =========================================================
    // 4. DV Read Task & Monitor
    // =========================================================
    task read_result_row(input [ADDR_WIDTH-1:0] addr);
        addrO = addr;
        @(posedge clk); // Allow memory read latency
        @(posedge clk); // Wait for data to appear on dataO
        $display("   Row %0d: [ %8d, %8d, %8d, %8d ]", 
                 addr, dataO[0], dataO[1], dataO[2], dataO[3]);
    endtask

    always @(posedge clk) begin
        if (rst_n) begin
            $display("T=%0t | State: %s | K_cnt: %0d | Instr: %0d | Instr_Addr: %0d | ap_done: %b", 
                     $time, dut.ctrl_inst.state.name(), dut.ctrl_inst.compute_counter, 
                     dut.ctrl_inst.instr, dut.ctrl_inst.instr_addr, ap_done);
        end
    end

    // =========================================================
    // 5. Main Test Sequence
    // =========================================================
    initial begin
        rst_n = 0; ap_start = 0; addrO = 0;

        $display("\n==================================================");
        $display("   4x4 Memory-Interfaced Systolic Array Test");
        $display("==================================================\n");

        // Release Reset
        repeat(5) @(posedge clk);
        rst_n = 1;

        $display("[+] Memory implicitly loaded from .mem files at T=0.");

        repeat(3) @(posedge clk);

        $display("[+] Asserting ap_start. Hardware execution running...");
        @(posedge clk);
        ap_start = 1;
        @(posedge clk);
        ap_start = 0;

        // Block execution until the accelerator finishes ALL jobs
        wait(ap_done == 1'b1);
        $display("[+] Execution Complete! ap_done asserted.");
        
        $display("\n==================================================");
        $display("   Result Matrix O - Job 1 (K=4)");
        $display("==================================================");
        for (int i = 0; i < 4; i++) begin
            read_result_row(i);
        end
        
        $display("\n==================================================");
        $display("   Result Matrix O - Job 2 (K=8)");
        $display("==================================================");
        for (int i = 4; i < 8; i++) begin
            read_result_row(i);
        end
        
        $display("\n[+] Verification Finished.\n");
        $writememh("result_matrix.mem", dut.mem_o.ram);
        $display("[+] Full Output RAM written to result_matrix.mem");
        
        $finish;
    end

endmodule