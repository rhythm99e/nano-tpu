module top_module #(
    parameter clk_f=100_000_000,
    parameter baud_rate=921600
)
(
    input logic clk,
    input logic reset_btn,
    input logic uart_rx_in,//a data
    output logic uart_tx_o,
    output logic [2:0] led_state
);
logic reset;
assign reset =reset_btn;
logic rx_valid,tx_valid,tx_busy,tx_done;
logic [7:0] rx_data,tx_data;//internally parallel
logic uart_rx_en,bram_load_en,stagger_rd_en,compute_en,store_en,uart_tx_en,array_reset;//control signtal
logic systolic_start, compute_done;//for fsm transition
logic [2:0] state_dbg;
//declearing for bram
logic [7:0] a_matrix [0:3][0:3];
logic [7:0] b_matrix [0:3][0:3];
logic [31:0] c_matrix [0:3][0:3];
//control signals
 logic    bram_a_we, bram_b_we, bram_c_we;
 logic [3:0]  bram_a_addr_a, bram_b_addr_a, bram_c_addr_a;
 logic [3:0]  bram_a_addr_b, bram_b_addr_b, bram_c_addr_b;
 logic [7:0]  bram_a_dout_b, bram_b_dout_b;
 logic [31:0] bram_c_dout_b;
 //counters
 logic [4:0] rx_cnt;
 logic [3:0] stagger_cnt;
 logic [3:0] stagger_cnt_q;   // 1-cycle delayed address index//cant read before write 
 logic       stagger_rd_en_q; // 1-cycle delayed write enable
//the bram can accept 32 bit at a time for mat c that is one 0f 16 data at a time
//we cant just send all the data at once. so we need to use this to count
logic [3:0] store_cnt;//we use this as address for bram
logic [5:0] tx_cnt;//this will be used to conver the parallel to ser
//instantiation
uart_rx #(.CLK_f(clk_f), .BAUD(baud_rate)) u_rx (
    .clk(clk), .reset(reset), .rx_in(uart_rx_in), .rx_data(rx_data), .rx_valid(rx_valid)
);
uart_tx #(.CLK_FREQ(clk_f), .BAUD_RATE(baud_rate)) u_tx (
    .clk(clk), .reset(reset), .tx_data(tx_data), .tx_valid(tx_valid), .tx_out(uart_tx_o), .tx_busy(tx_busy), .tx_done(tx_done)
);
fsm_controller u_fsm (
    .clk(clk), .reset(reset),
    .start(rx_valid), .byte_valid(rx_valid), .compute_done(compute_done), .byte_sent(tx_done),
    .uart_rx_en(uart_rx_en), .bram_load_en(bram_load_en), .stagger_rd_en(stagger_rd_en),
    .compute_en(compute_en), .store_en(store_en), .uart_tx_en(uart_tx_en),
    .array_reset(array_reset), .active_bank(), .state_dbg(state_dbg)
);
// we are using the a for writing
//when bram look at the dout it sees that from b
//effectively we can read and write at the same time
bram #(.DATA_WIDTH(8), .ADDR_WIDTH(4)) u_bram_a (
    .clk(clk), .we_a(bram_a_we), .addr_a(bram_a_addr_a), .din_a(rx_data), .dout_a(),
    .we_b(1'b0), .addr_b(bram_a_addr_b), .din_b(8'd0), .dout_b(bram_a_dout_b)
);
bram #(.DATA_WIDTH(8), .ADDR_WIDTH(4)) u_bram_b (
    .clk(clk), .we_a(bram_b_we), .addr_a(bram_b_addr_a), .din_a(rx_data), .dout_a(),
    .we_b(1'b0), .addr_b(bram_b_addr_b), .din_b(8'd0), .dout_b(bram_b_dout_b)
);
bram #(.DATA_WIDTH(32), .ADDR_WIDTH(4)) u_bram_c (
    .clk(clk), .we_a(bram_c_we), .addr_a(bram_c_addr_a), .din_a(c_matrix[store_cnt[3:2]][store_cnt[1:0]]), .dout_a(),
    .we_b(1'b0), .addr_b(bram_c_addr_b), .din_b(32'd0), .dout_b(bram_c_dout_b)
);
//our artitectural decisoin. first 16 is of matrix a and then of b
always_ff @(posedge clk or posedge reset) begin
    if (reset) rx_cnt <= 5'd0;
    else if (bram_load_en && rx_valid) rx_cnt <= rx_cnt + 1'b1;
    else if (!bram_load_en) rx_cnt <= 5'd0;
end
assign bram_a_we     = bram_load_en && rx_valid && (rx_cnt < 5'd16);
assign bram_b_we     = bram_load_en && rx_valid && (rx_cnt >= 5'd16);
assign bram_a_addr_a = rx_cnt[3:0];
assign bram_b_addr_a = rx_cnt[3:0] - 4'd16;
always_ff @(posedge clk or posedge reset) begin
    if (reset) stagger_cnt <= 4'd0;
    else if (stagger_rd_en) stagger_cnt <= stagger_cnt + 1'b1;
    else stagger_cnt <= 4'd0;
end
// Delaying the signals by 1 clock cycle to match BRAM read latency
always_ff @(posedge clk or posedge reset) begin
    if (reset) begin
        stagger_cnt_q   <= 4'd0;
        stagger_rd_en_q <= 1'b0;
    end else begin
        stagger_cnt_q   <= stagger_cnt;
        stagger_rd_en_q <= stagger_rd_en;
    end
end

assign bram_a_addr_b = stagger_cnt;
assign bram_b_addr_b = stagger_cnt;
always_ff @(posedge clk or posedge reset) begin
    if (reset) begin
        for (int i = 0; i < 4; i++)
            for (int j = 0; j < 4; j++) begin
                a_matrix[i][j] <= 8'd0;
                b_matrix[i][j] <= 8'd0;
            end
    end else if (stagger_rd_en_q) begin
        a_matrix[stagger_cnt_q[3:2]][stagger_cnt_q[1:0]] <= bram_a_dout_b;
        b_matrix[stagger_cnt_q[3:2]][stagger_cnt_q[1:0]] <= bram_b_dout_b;
    end
end

always_ff @(posedge clk or posedge reset) begin
    if (reset) systolic_start <= 1'b0;
    else if (stagger_rd_en && stagger_cnt == 4'd15) systolic_start <= 1'b1;
    else systolic_start <= 1'b0;
end
//matrix A and B is not yet padded . the systolic calls the stagger and does the padding internally
    logic [3:0] compute_timer;

    always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            compute_timer <= 4'd0;
        end else if (compute_en) begin
            if (compute_timer < 4'd10)
                compute_timer <= compute_timer + 1'b1;
        end else begin
            compute_timer <= 4'd0;
        end
    end

    // Override compute_done to assert exactly after 10 compute cycles
    assign compute_done = (compute_timer == 4'd10);

    systolic u_systolic (
        .clk(clk), 
        .reset(array_reset), 
        .start(systolic_start),
        .a_in(a_matrix), 
        .b_in(b_matrix), 
        .c(c_matrix), 
        .done() // Left empty; controlled by the 10-cycle timer above
    );
//matrix c is word addressable. we changed the parameter
always_ff @(posedge clk or posedge reset) begin
    if (reset) store_cnt <= 4'd0;
    else if (store_en) store_cnt <= store_cnt + 1'b1;
    else store_cnt <= 4'd0;
end

assign bram_c_we     = store_en;
assign bram_c_addr_a = store_cnt;
//multiplexing have to send 32 bit from 8 bit at a time path
always_ff @(posedge clk or posedge reset) begin
    if (reset) tx_cnt <= 6'd0;
    else if (uart_tx_en && tx_done) tx_cnt <= tx_cnt + 1'b1;
    else if (!uart_tx_en) tx_cnt <= 6'd0;
end

assign bram_c_addr_b = tx_cnt[5:2];

always_comb begin
    case (tx_cnt[1:0])
        2'b00:   tx_data = bram_c_dout_b[7:0];
        2'b01:   tx_data = bram_c_dout_b[15:8];
        2'b10:   tx_data = bram_c_dout_b[23:16];
        2'b11:   tx_data = bram_c_dout_b[31:24];
        default: tx_data = 8'd0;
    endcase
end

    logic tx_valid_reg;
    logic tx_active; // Locks state while a byte is actively in the air

    always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            tx_valid_reg <= 1'b0;
            tx_active    <= 1'b0;
        end else if (uart_tx_en) begin
            // If the UART TX core is idle and we aren't already waiting on a byte
            if (!tx_busy && !tx_active && (tx_cnt <=6'd63)) begin
                tx_valid_reg <= 1'b1;  // Pulse valid HIGH for exactly 1 cycle
                tx_active    <= 1'b1;  // Lock tracking register
            end else begin
                tx_valid_reg <= 1'b0;  // De-assert immediately next cycle
                if (tx_done) begin
                    tx_active <= 1'b0; // Unlock tracking on completion pulse
                end
            end
        end else begin
            tx_valid_reg <= 1'b0;
            tx_active    <= 1'b0;
        end
    end

    assign tx_valid = tx_valid_reg;
    endmodule