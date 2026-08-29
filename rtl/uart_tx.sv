
module uart_tx #(
    parameter CLK_FREQ  = 100_000_000,
    parameter BAUD_RATE = 921_600     
)(
    input  logic       clk,
    input  logic       reset,
    input  logic [7:0] tx_data,
    input  logic       tx_valid,
    output logic       tx_out,
    output logic       tx_busy,
    output logic       tx_done
);
localparam integer CLKS_PER_BIT = CLK_FREQ / BAUD_RATE;
 typedef enum logic [2:0] {
        TX_IDLE  = 3'b000,
        TX_START = 3'b001,
        TX_DATA  = 3'b010,
        TX_STOP  = 3'b011,
        TX_DONE  = 3'b100
    } tx_state_t;
     tx_state_t state;
    logic [$clog2(CLKS_PER_BIT)-1:0] clk_cnt;
    logic [2:0]  bit_idx;
    logic [7:0]  data_buf;
always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            state    <= TX_IDLE;
            tx_out   <= 1'b1;
            tx_busy  <= 1'b0;
            tx_done  <= 1'b0;
            clk_cnt  <= '0;
            bit_idx  <= 3'd0;
            data_buf <= 8'd0;
        end else begin
            tx_done <= 1'b0;
                    case (state)
                TX_IDLE: begin
                    tx_out  <= 1'b1;
                    tx_busy <= 1'b0;
                    clk_cnt <= '0;
                    bit_idx <= 3'd0;
                    if (tx_valid) begin
                        data_buf <= tx_data;//this is done as a protective measuer for data corruption
                        tx_busy  <= 1'b1;
                        state    <= TX_START;
                    end
                end

                TX_START: begin
                    tx_out <= 1'b0;
                    if (clk_cnt < CLKS_PER_BIT - 1) begin
                        clk_cnt <= clk_cnt + 1'b1;
                    end else begin
                        clk_cnt <= '0;
                        state   <= TX_DATA;
                    end
                end
                      TX_DATA: begin
                    tx_out <= data_buf[bit_idx];//tale data from the buffer and give out
                    if (clk_cnt < CLKS_PER_BIT - 1) begin
                        clk_cnt <= clk_cnt + 1'b1;
                    end else begin
                        clk_cnt <= '0;
                        if (bit_idx < 3'd7) begin
                            bit_idx <= bit_idx + 1'b1;
                        end else begin
                            bit_idx <= 3'd0;
                            state   <= TX_STOP;
                        end
                    end
                end
                             TX_STOP: begin
                    tx_out <= 1'b1;
                    if (clk_cnt < CLKS_PER_BIT - 1) begin
                        clk_cnt <= clk_cnt + 1'b1;
                    end else begin
                        clk_cnt <= '0;
                        state   <= TX_DONE;
                    end
                end

                TX_DONE: begin
                    tx_done <= 1'b1;
                    state   <= TX_IDLE;
                end

                default: state <= TX_IDLE;
            endcase
        end
    end

endmodule