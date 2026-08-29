`timescale 1ns / 1ps

module tb_uart;

    logic clk;
    logic reset;

    logic [7:0] tx_data;
    logic       tx_valid;
    logic       tx_out;
    logic       tx_busy;
    logic       tx_done;

    logic [7:0] rx_data;
    logic       rx_valid;

    // 100MHz Clock (10ns)
    initial clk = 1'b0;
    always #5 clk = ~clk;

    uart_tx #(
        .CLK_FREQ(100_000_000),
        .BAUD_RATE(921_600)             // 921.6k Baud
    ) u_tx (
        .clk(clk), .reset(reset),
        .tx_data(tx_data), .tx_valid(tx_valid),
        .tx_out(tx_out), .tx_busy(tx_busy), .tx_done(tx_done)
    );

    uart_rx #(
        .CLK_FREQ(100_000_000),
        .BAUD_RATE(921_600)             // 921.6k Baud
    ) u_rx (
        .clk(clk), .reset(reset),
        .rx_in(tx_out),
        .rx_data(rx_data), .rx_valid(rx_valid)
    );

    task automatic send_and_verify(input [7:0] test_byte);
        begin
            @(negedge clk);
            tx_data  = test_byte;
            tx_valid = 1'b1;
            @(posedge clk);
            @(negedge clk);
            tx_valid = 1'b0;

            @(posedge rx_valid);
            
            if (rx_data === test_byte) begin
                $display("[%0t ns] SUCCESS @ 921.6kBaud: Sent 0x%h -> Received 0x%h MATCH", $time, test_byte, rx_data);
            end else begin
                $error("[%0t ns] ERROR: Sent 0x%h -> Received 0x%h MISMATCH", $time, test_byte, rx_data);
                $finish;
            end
            
            @(posedge tx_done);
            #200;
        end
    endtask

    initial begin
        $display("==================================================");
        $display("  UART TX -> RX LOOPBACK SIMULATION @ 921.6k BAUD ");
        $display("==================================================");

        reset    = 1'b1;
        tx_data  = 8'd0;
        tx_valid = 1'b0;

        #200;
        reset = 1'b0;
        #200;

        send_and_verify(8'hA5);
        send_and_verify(8'h3C);
        send_and_verify(8'hFF);
        send_and_verify(8'h00);
        send_and_verify(8'h12);

        $display("==================================================");
        $display("  ALL 921.6k BAUD LOOPBACK TESTS PASSED           ");
        $display("==================================================");
        $finish;
    end

endmodule