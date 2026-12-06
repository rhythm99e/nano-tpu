module uart_rx#(
    parameter CLK_f=100_000_000,
    parameter BAUD=921_600
)
(
    input logic clk,
    input logic reset,
    input logic rx_in,
    output logic [7:0] rx_data,
    output logic rx_valid
);

localparam integer Clk_per_bit = CLK_f / BAUD; //related to sampling
localparam integer HALF_BIT = Clk_per_bit / 2;

typedef enum logic [2:0]{
    RX_IDLE  = 3'b000,
    RX_START = 3'b001,
    RX_DATA  = 3'b010,
    RX_STOP  = 3'b011,
    RX_DONE  = 3'b100
} rx_state_t;

rx_state_t state;
logic rx_sync_1, rx_sync_2;
logic prev_rx;                                   
logic [$clog2(Clk_per_bit)-1:0] clk_cnt;        
logic [2:0] bit_idx;                             
logic [7:0] rx_shift;                            


always_ff @(posedge clk or posedge reset) begin
    if (reset) begin
        rx_sync_1 <= 1'b1;
        rx_sync_2 <= 1'b1;
    end else begin
        rx_sync_1 <= rx_in;
        rx_sync_2 <= rx_sync_1;
    end
end

// Main FSM
always_ff @(posedge clk or posedge reset) begin
    if (reset) begin
        state    <= RX_IDLE;
        rx_valid <= 1'b0;
        rx_data  <= 8'd0;
        clk_cnt  <= '0;
        bit_idx  <= 3'd0;
        rx_shift <= 8'd0;
        prev_rx  <= 1'b1;                       
    end else begin
        prev_rx <= rx_sync_2;                   
        rx_valid <= 1'b0;

        case (state)
            RX_IDLE: begin 
                clk_cnt <= '0;
                bit_idx <= 3'd0;
                if (prev_rx & !rx_sync_2)        
                    state <= RX_START;
            end

            //this start is for the noise safety
            RX_START: begin
                if (clk_cnt == HALF_BIT - 1) begin
                    if (!rx_sync_2) begin
                        clk_cnt <= '0;
                        state   <= RX_DATA;
                    end else begin
                        state   <= RX_IDLE;
                    end
                end else begin
                    clk_cnt <= clk_cnt + 1'b1;
                end
            end

            RX_DATA: begin
                if (clk_cnt < Clk_per_bit - 1) begin 
                    clk_cnt <= clk_cnt + 1'b1;
                end else begin
                    clk_cnt <= '0;
                    rx_shift[bit_idx] <= rx_sync_2; // Center sample
                    //we have data frame of size 8 bit
                    if (bit_idx < 3'd7) begin
                        bit_idx <= bit_idx + 1'b1;
                    end else begin
                        bit_idx <= 3'd0;
                        state   <= RX_STOP;
                    end
                end
            end

            RX_STOP: begin
                if (clk_cnt < Clk_per_bit - 1) begin  //
                    clk_cnt <= clk_cnt + 1'b1;
                end else begin
                    clk_cnt  <= '0;
                    rx_data  <= rx_shift;
                    rx_valid <= 1'b1;
                    state    <= RX_DONE;
                end
            end

            RX_DONE: begin
                state <= RX_IDLE;
            end

            default: state <= RX_IDLE;
        endcase
    end
end

endmodule