module top_module #(
   parameter int BUS_WIDTH = 16,
   parameter int ACCUMULATOR_WIDTH = 32,
   parameter int INSTR_WIDTH = 32,
   parameter int ADDR_WIDTH = 10,
   parameter int ROWS = 4,
   parameter int COLS = 4,

    localparam int DATA_IN = ROWS * BUS_WIDTH,         // 64-bit
    localparam int DATA_OUT = COLS * ACCUMULATOR_WIDTH  // 128-bit
) (
    input  logic clk,
    input  logic rst_n,

    // Write data memory A
    input  logic enA,
    input  logic [ADDR_WIDTH-1 : 0] addrA,
    input  logic [DATA_IN-1 : 0]    dataA, // Adjusted to row-width (64-bit)

    // Write data memory B
    input  logic enB,
    input  logic [ADDR_WIDTH-1 : 0] addrB,
    input  logic [DATA_IN-1 : 0]    dataB, // Adjusted to col-width (64-bit)

    // Write instruction memory I 
    input  logic enI,
    input  logic [ADDR_WIDTH-1 : 0] addrI,
    input  logic [INSTR_WIDTH-1 : 0] dataI, // Adjusted to instruction-width (32-bit)

    // Read result memory O
    input  logic [ADDR_WIDTH-1 : 0] addrO,
    output logic [COLS-1 : 0] [ACCUMULATOR_WIDTH-1 : 0] dataO, // Packed 32-bit outputs

    // Signals
    input  logic ap_start,
    output logic ap_done
);

    // =========================================================
    // 1. Internal Wires (Controller <-> Memories <-> Array)
    // =========================================================
    
    // Controller to Memories (Port B)
    logic [ADDR_WIDTH-1:0]  ctrl_instr_addr, ctrl_a_addr, ctrl_b_addr, ctrl_o_addr;
    logic [INSTR_WIDTH-1:0] ram_instr_out;
    logic [DATA_IN-1:0]     ram_a_out, ram_b_out;
    logic [DATA_OUT-1:0]    ctrl_o_data;
    logic                   ctrl_instr_en, ctrl_we_o;

    // Controller to Systolic Array
    logic clear, drain;
    logic [ROWS-1:0][BUS_WIDTH-1:0] op_a_vector;
    logic [COLS-1:0][BUS_WIDTH-1:0] op_b_vector;
    
    // Systolic Array to Controller and Host
    logic [DATA_OUT-1:0] array_out_vector;
    logic [DATA_OUT-1:0] ram_o_out;


    // =========================================================
    // 2. Memory Instances (Dual-Port RAMs)
    // =========================================================

    // Instruction Memory (Mem I)
    dual_port_ram #(.DATA_WIDTH(INSTR_WIDTH), .ADDR_WIDTH(ADDR_WIDTH), .INIT_FILE("rtl/instr.mem")) mem_i (
        .clk(clk),
        .en_a(1'b1), .we_a(enI), .addr_a(addrI), .din_a(dataI), .dout_a(),
        .en_b(1'b1), .we_b(1'b0), .addr_b(ctrl_instr_addr), .din_b(32'b0), .dout_b(ram_instr_out)
    );

    // Matrix A Memory (Mem A)
    dual_port_ram #(.DATA_WIDTH(DATA_IN), .ADDR_WIDTH(ADDR_WIDTH), .INIT_FILE("rtl/matrix_A.mem")) mem_a (
        .clk(clk),
        .en_a(1'b1), .we_a(enA), .addr_a(addrA), .din_a(dataA), .dout_a(),
        .en_b(1'b1), .we_b(1'b0), .addr_b(ctrl_a_addr), .din_b(64'b0), .dout_b(ram_a_out)
    );

    // Matrix B Memory (Mem B)
    dual_port_ram #(.DATA_WIDTH(DATA_IN), .ADDR_WIDTH(ADDR_WIDTH), .INIT_FILE("rtl/matrix_b.mem")) mem_b (
        .clk(clk),
        .en_a(1'b1), .we_a(enB), .addr_a(addrB), .din_a(dataB), .dout_a(),
        .en_b(1'b1), .we_b(1'b0), .addr_b(ctrl_b_addr), .din_b(64'b0), .dout_b(ram_b_out)
    );

    // Output Memory (Mem O)
    dual_port_ram #(.DATA_WIDTH(DATA_OUT), .ADDR_WIDTH(ADDR_WIDTH), .INIT_FILE("NONE")) mem_o (
        .clk(clk),
        .en_a(1'b1), .we_a(1'b0), .addr_a(addrO), .din_a(128'b0), .dout_a(ram_o_out),
        .en_b(1'b1), .we_b(ctrl_we_o), .addr_b(ctrl_o_addr), .din_b(ctrl_o_data), .dout_b()
    );

    // Unpack the flat 128-bit memory output to your requested 2D dataO array
    assign dataO = ram_o_out;


    // =========================================================
    // 3. Controller Instance
    // =========================================================
    controller #(
        .BUS_WIDTH(BUS_WIDTH),
        .ACCUMULATOR_WIDTH(ACCUMULATOR_WIDTH),
        .INSTR_WIDTH(INSTR_WIDTH),
        .ADDR_WIDTH(ADDR_WIDTH),
        .ROWS(ROWS),
        .COLS(COLS)
    ) ctrl_inst (
        .clk(clk),
        .rst_n(rst_n),
        .ap_start(ap_start),
        .ap_done(ap_done),
        
        .instr_addr(ctrl_instr_addr),
        .instr(ram_instr_out),
        .instr_en(ctrl_instr_en),
        
        .addr_a(ctrl_a_addr),
        .data_a(ram_a_out),
        
        .addr_b(ctrl_b_addr),
        .data_b(ram_b_out),
        
        .addr_o(ctrl_o_addr),
        .data_o(ctrl_o_data),
        .we_o(ctrl_we_o),
        
        .clear(clear),
        .drain(drain),
        .op_a_vector(op_a_vector),
        .op_b_vector(op_b_vector),
        .array_out(array_out_vector)
    );


    // =========================================================
    // 4. Systolic Array Instance
    // =========================================================
    systolic_array #(
        .BUS_WIDTH(BUS_WIDTH),
        .ACCUMULATOR_WIDTH(ACCUMULATOR_WIDTH),
        .ROWS(ROWS),
        .COLS(COLS)
    ) array_inst (
        .clk(clk),
        .rst_n(rst_n),
        .clear(clear),
        .drain(drain),
        .op_a_vector(op_a_vector),
        .op_b_vector(op_b_vector),
        .out_data(array_out_vector)
    );

endmodule