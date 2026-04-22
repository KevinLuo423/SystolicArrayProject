module dual_port_ram #(
    parameter int DATA_WIDTH = 64,
    parameter int ADDR_WIDTH = 10,
    parameter int DEPTH      = 1024,
    parameter INIT_FILE      = "NONE"
) (
    input logic clk,
    // Port A
    input logic [ADDR_WIDTH-1 : 0]  addr_a,
    input logic                     en_a,
    input logic                     we_a,
    input logic [DATA_WIDTH-1 : 0]  din_a,
    output logic [DATA_WIDTH-1 : 0] dout_a,
    // Port B
    input logic [ADDR_WIDTH-1 : 0]  addr_b,
    input logic                     en_b,
    input logic                     we_b,
    input logic [DATA_WIDTH-1 : 0]  din_b,
    output logic [DATA_WIDTH-1 : 0] dout_b
);

    // Memory Array
    logic [DATA_WIDTH-1:0] ram [0:DEPTH-1];

    // Init mem
    initial begin
        for (int i = 0; i < DEPTH; i++) ram[i] = '0;
        
        // Use standard inequality check against our default
        if (INIT_FILE != "NONE") begin
            $display("Loading RAM from %s", INIT_FILE);
            $readmemh(INIT_FILE, ram); 
        end 
    end

    // Port A Logic
    always_ff @(posedge clk) begin
        if (en_a) begin
            if (we_a) ram[addr_a] <= din_a;
            dout_a <= ram[addr_a];
        end
    end
    
    // Port B Logic
    always_ff @(posedge clk) begin
        if (en_b) begin
            if (we_b) ram[addr_b] <= din_b;
            dout_b <= ram[addr_b];
        end
    end

endmodule