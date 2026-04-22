module controller #(
    parameter int BUS_WIDTH = 16,
    parameter int ACCUMULATOR_WIDTH = 32,
    parameter int INSTR_WIDTH = 32,
    parameter int ADDR_WIDTH = 10,
    parameter int ROWS = 4,
    parameter int COLS = 4,

    localparam int DATA_IN = ROWS * BUS_WIDTH,
    localparam int DATA_OUT = COLS * ACCUMULATOR_WIDTH,
    localparam int DIMENSION = 4
) (
    input  logic clk,
    input  logic rst_n,

    input  logic ap_start, // Signal when execution starts
    output logic ap_done, // Signal when execution is done

    output logic [ADDR_WIDTH-1:0] instr_addr,
    input  logic [INSTR_WIDTH-1:0] instr,
    output logic instr_en,
    
    output logic [ADDR_WIDTH-1:0] addr_a,
    input  logic [DATA_IN-1:0] data_a,

    output logic [ADDR_WIDTH-1:0] addr_b,
    input  logic [DATA_IN-1:0] data_b,

    output logic [ADDR_WIDTH-1:0] addr_o,
    output logic [DATA_OUT-1:0] data_o,
    output logic we_o,

    output logic clear,
    output logic drain,

    output logic [ROWS-1:0] [BUS_WIDTH-1:0] op_a_vector, // Skewed inputs to the systolic array rows
    output logic [COLS-1:0] [BUS_WIDTH-1:0] op_b_vector, // Skewed inputs to the systolic array columns

    input  logic [DATA_OUT-1:0] array_out
);

    typedef enum logic [2:0] {
        S_IDLE,
        S_FETCH,
        S_DECODE,
        S_EXECUTE,
        S_WAIT,
        S_DRAIN,
        S_DONE
    } state_t;

    state_t state, next_state;

    logic [INSTR_WIDTH-1:0] matrix_size;
    logic [BUS_WIDTH-1:0] compute_counter;
    logic [3:0] wait_counter;
    logic [3:0] drain_counter;
    logic [ADDR_WIDTH-1:0] curr_instr_addr;

    logic [BUS_WIDTH-1:0] a_skew [0:DIMENSION-1][0:DIMENSION-1];
    logic [BUS_WIDTH-1:0] b_skew [0:DIMENSION-1][0:DIMENSION-1];

    always_ff @(posedge clk) begin
        // RESET SKEWS
        if (!rst_n || state == S_IDLE || state == S_FETCH) begin
            // Clear all buffers
            for (int i = 0; i < DIMENSION; i++) begin
                for (int j = 0; j < DIMENSION; j++) begin
                    a_skew[i][j] <= '0;
                    b_skew[i][j] <= '0;
                end
            end

        // SKEW SHIFTING LOGIC
        end else begin
            for (int i = 0; i < DIMENSION; i++) begin
                // Shifting in data from memory to back stage
                if (state == S_EXECUTE) begin
                    a_skew[i][0] <= data_a[(i*BUS_WIDTH) +: BUS_WIDTH]; 
                    b_skew[i][0] <= data_b[(i*BUS_WIDTH) +: BUS_WIDTH]; 
                end else begin
                    // Flush zeros cleanly
                    a_skew[i][0] <= '0;
                    b_skew[i][0] <= '0;
                end

                for (int stage = 1; stage < DIMENSION; stage++) begin
                    if (stage <= i) begin
                        a_skew[i][stage] <= a_skew[i][stage-1];
                        b_skew[i][stage] <= b_skew[i][stage-1];
                    end
                end
            end
        end
    end

    // Connect last stage of each buffer directly to sysarray inputs
    for (genvar i = 0; i < DIMENSION; i++) begin : connect_outputs
        assign op_a_vector[i] = a_skew[i][i];
        assign op_b_vector[i] = b_skew[i][i];
    end

    // =========================================================
    // 2. Next State Logic (Combinational)
    // =========================================================
    always_comb begin
        next_state = state; // Default behavior is to hold state
        
        case (state)
            S_IDLE:    if (ap_start) next_state = S_FETCH;
            S_FETCH:   next_state = S_DECODE;
            S_DECODE:  if (instr == 0) next_state = S_DONE;
                       else            next_state = S_EXECUTE;
            S_EXECUTE: if (compute_counter == matrix_size - 1) next_state = S_WAIT;
            S_WAIT:    if (wait_counter == 10)                 next_state = S_DRAIN;
            S_DRAIN:   if (drain_counter == 3)                 next_state = S_FETCH;
            S_DONE:    next_state = S_DONE;
        endcase
    end


    // =========================================================
    // 3. Main Finite State Machine Logic (Sequential)
    // =========================================================
    always_ff @(posedge clk) begin
        if (!rst_n) begin
            state           <= S_IDLE;
            compute_counter <= '0;
            wait_counter    <= '0;
            drain_counter   <= '0;
            curr_instr_addr <= '0;
            matrix_size     <= '0;
            addr_a          <= '0;
            addr_b          <= '0;
            addr_o          <= '0;
        end else begin
            state <= next_state;
            
            case (state)
                S_IDLE: begin
                    compute_counter <= '0;
                    wait_counter    <= '0;
                    drain_counter   <= '0;
                    addr_a          <= '0;
                    addr_b          <= '0;
                    if (ap_start) begin
                        curr_instr_addr <= '0;
                        addr_o          <= '0;
                    end
                end

                S_FETCH: begin
                    // Wait one cycle for RAM to provide the instruction
                    next_state = S_DECODE; 
                end

                S_DECODE: begin
                    if (instr != 0) begin
                        matrix_size <= instr;
                        addr_a      <= addr_a + 1; // Pre-fetch Address 1!
                        addr_b      <= addr_b + 1;
                    end
                end

                S_EXECUTE: begin
                    if (compute_counter < matrix_size - 1) begin
                        compute_counter <= compute_counter + 1;
                        addr_a          <= addr_a + 1;
                        addr_b          <= addr_b + 1;
                    end else begin
                        compute_counter <= '0; // Reset for the next run
                    end
                end

                S_WAIT: begin
                    if (wait_counter < 10) wait_counter <= wait_counter + 1;
                    else                   wait_counter <= '0;
                end

                S_DRAIN: begin
                    if (drain_counter < 3) begin
                        drain_counter <= drain_counter + 1;
                        addr_o        <= addr_o + 1;
                    end else begin
                        drain_counter   <= '0;
                        addr_o          <= addr_o + 1;
                        curr_instr_addr <= curr_instr_addr + 1; // Point to next instruction
                    end
                end
            endcase
        end
    end


    // =========================================================
    // 4. Output Assignments (Combinational)
    // =========================================================
    assign instr_addr = curr_instr_addr;
    assign instr_en   = (state == S_FETCH);
    
    // Clear array when sitting idle or fetching the new size
    assign clear = (state == S_IDLE || state == S_FETCH || state == S_DECODE);
    
    assign drain      = (state == S_DRAIN);
    assign we_o       = (state == S_DRAIN);
    
    // Pass the sysarray outputs straight to the memory out pins
    assign data_o     = array_out;
    
    assign ap_done    = (state == S_DONE);


endmodule