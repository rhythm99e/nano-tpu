`timescale 1ns / 1ps

module tb_top_module;

    // ========================================================================
    // Parameters & Signals
    // ========================================================================
    parameter CLK_PERIOD = 10;       // 100 MHz System Clock
    parameter BAUD_RATE  = 921_600;   // High-speed UART
    parameter BIT_PERIOD = 1_000_000_000 / BAUD_RATE; // ~1085.07 ns per bit

    logic clk;
    logic reset_btn;
    logic uart_rx_in;
    logic uart_tx_o;
    logic [2:0] led_state;

    // ========================================================================
    // Golden Model & Testbench Variables
    // ========================================================================
    logic [7:0]  mat_a [0:3][0:3];
    logic [7:0]  mat_b [0:3][0:3];
    logic [31:0] golden_c [0:3][0:3];
    logic [31:0] result_c [0:3][0:3];
    
    integer i, j, k;
    integer pass_count;
    logic [7:0] b0, b1, b2, b3;

    // ========================================================================
    // DUT Instantiation (Exact Match to Your Ports)
    // ========================================================================
    top_module #(
        .clk_f(100_000_000),
        .baud_rate(BAUD_RATE)
    ) dut (
        .clk(clk),
        .reset_btn(reset_btn),
        .uart_rx_in(uart_rx_in),
        .uart_tx_o(uart_tx_o),
        .led_state(led_state)
    );

    // ========================================================================
    // Clock Generator (100 MHz)
    // ========================================================================
    initial begin
        clk = 0;
        forever #(CLK_PERIOD/2) clk = ~clk;
    end

    // ========================================================================
    // UART TX Task: Sends 1 Byte LSB-First (Host -> FPGA)
    // ========================================================================
    task automatic uart_send_byte(input [7:0] data);
        integer idx;
        begin
            // Start bit (Low)
            uart_rx_in = 1'b0;
            #(BIT_PERIOD);
            // 8 Data bits
            for (idx = 0; idx < 8; idx = idx + 1) begin
                uart_rx_in = data[idx];
                #(BIT_PERIOD);
            end
            // Stop bit (High)
            uart_rx_in = 1'b1;
            #(BIT_PERIOD);
        end
    endtask

    // ========================================================================
    // UART RX Task: Receives 1 Byte LSB-First with Mid-Bit Sampling (FPGA -> Host)
    // ========================================================================
    task automatic uart_recv_byte(output [7:0] data);
        integer idx;
        begin
            // Wait for start bit falling edge
            @(negedge uart_tx_o);
            #(BIT_PERIOD / 2); // Shift to the middle of the start bit
            
            // Loop through data bits
            for (idx = 0; idx < 8; idx = idx + 1) begin
                #(BIT_PERIOD); // Shift to the middle of the next data bit
                data[idx] = uart_tx_o;
            end
            #(BIT_PERIOD); // Wait for stop bit center
        end
    endtask

    // ========================================================================
    // Matrix Print Tasks (Resolved Array Width Mismatch)
    // ========================================================================
    task automatic print_int8_matrix(input string name, input logic [7:0] m [0:3][0:3]);
        $display("\n%s:", name);
        for (int r = 0; r < 4; r++) begin
            for (int c = 0; c < 4; c++) $write("%8d ", $signed(m[r][c]));
            $write("\n");
        end
    endtask

    task automatic print_int32_matrix(input string name, input logic [31:0] m [0:3][0:3]);
        $display("\n%s:", name);
        for (int r = 0; r < 4; r++) begin
            for (int c = 0; c < 4; c++) $write("%8d ", $signed(m[r][c]));
            $write("\n");
        end
    endtask

    task automatic print_scaled_matrix(input string name, input logic [31:0] m [0:3][0:3], input real div);
        $display("\n%s (value / %0.0f):", name, div);
        for (int r = 0; r < 4; r++) begin
            for (int c = 0; c < 4; c++) $write("%8.3f ", real'($signed(m[r][c])) / div);
            $write("\n");
        end
    endtask

    // ========================================================================
    // Main Simulation Execution Loop
    // ========================================================================
    initial begin
        // Reset Initialization
        pass_count = 0;
        reset_btn  = 1;
        uart_rx_in = 1; // UART Idle state is HIGH
        #200;
        reset_btn  = 0;
        #100;

        $display("=================================================");
        $display(" NANO-TPU: MATRIX x SCALED-INVERSE VERIFICATION  ");
        $display("=================================================");

        // 1. Hardcode Matrix A (Your requested matrix)
        mat_a[0][0]= 2;  mat_a[0][1]= 3;  mat_a[0][2]=44;  mat_a[0][3]= 5;
        mat_a[1][0]= 6;  mat_a[1][1]= 7;  mat_a[1][2]=11;  mat_a[1][3]= 4;
        mat_a[2][0]= 5;  mat_a[2][1]= 6;  mat_a[2][2]= 7;  mat_a[2][3]= 8;
        mat_a[3][0]= 9;  mat_a[3][1]= 1;  mat_a[3][2]= 2;  mat_a[3][3]= 3;

        // 2. Hardcode Scaled Inverse (Matrix B = round(Ainv * 500))
        mat_b[0][0]= -3; mat_b[0][1]= 18; mat_b[0][2]=-30; mat_b[0][3]= 61;
        mat_b[1][0]=-21; mat_b[1][1]=104; mat_b[1][2]=-19; mat_b[1][3]=-54;
        mat_b[2][0]= 12; mat_b[2][1]=  2; mat_b[2][2]= -9; mat_b[2][3]=  1;
        mat_b[3][0]=  6; mat_b[3][1]=-92; mat_b[3][2]=104; mat_b[3][3]=  2;

        // Print Inputs
        print_int8_matrix("MATRIX A (Input)", mat_a);
        print_int8_matrix("MATRIX B (Scaled Inverse Sent, INT8)", mat_b);

        // 3. Stream Matrix A over UART (16 bytes)
        for (i = 0; i < 4; i = i + 1) begin
            for (j = 0; j < 4; j = j + 1) begin
                uart_send_byte(mat_a[i][j]);
            end
        end

        // 4. Stream Matrix B over UART (16 bytes)
        for (i = 0; i < 4; i = i + 1) begin
            for (j = 0; j < 4; j = j + 1) begin
                uart_send_byte(mat_b[i][j]);
            end
        end

        $display("\n[TB] Streaming complete. Waiting for UART TX results...");

        // 5. Capture Transmitted Computation Output (64 bytes -> 16 INT32s)
        for (i = 0; i < 4; i = i + 1) begin
            for (j = 0; j < 4; j = j + 1) begin
                uart_recv_byte(b0);
                uart_recv_byte(b1);
                uart_recv_byte(b2);
                uart_recv_byte(b3);
                result_c[i][j] = {b3, b2, b1, b0}; // Re-align 4 sequential bytes into 32-bit INT32
            end
        end

        // 6. Compute Software Reference Model
        for (i = 0; i < 4; i = i + 1) begin
            for (j = 0; j < 4; j = j + 1) begin
                golden_c[i][j] = 0;
                for (k = 0; k < 4; k = k + 1) begin
                    golden_c[i][j] = golden_c[i][j] + ($signed(mat_a[i][k]) * $signed(mat_b[k][j]));
                end
            end
        end

        // 7. Print and Verify Outputs
        print_int32_matrix("RESULT MATRIX C (Hardware Output, INT32)", result_c);
        print_scaled_matrix("RESULT C / 500 (Approx Identity Matrix)", result_c, 500.0);

        // Display Results
        $display("\n=================================================");
        $display("          COMPUTED RESULT MATRIX C               ");
        $display("=================================================");
        for (i = 0; i < 4; i = i + 1) begin
            for (j = 0; j < 4; j = j + 1) begin
                if (result_c[i][j] == golden_c[i][j]) begin
                    $write("  C[%0d][%0d]=%0d [OK]", i, j, result_c[i][j]);
                    pass_count = pass_count + 1;
                end else begin
                    $write("  C[%0d][%0d]=%0d (EXP:%0d) [FAIL]", i, j, result_c[i][j], golden_c[i][j]);
                end
            end
            $write("\n");
        end

        $display("=================================================");
        if (pass_count == 16)
            $display(">>> [SUCCESS] 16/16 PEs Matched Golden Reference via UART <<<");
        else
            $display(">>> [FAILURE] Only %0d/16 PEs Matched <<<", pass_count);
        $display("=================================================\n");

        #5000;
        $finish;
    end

    // Watchdog Safety Timeout Block
    initial begin
        #150_000_00000;
        $display("\n[ERROR] Simulation Timed Out!");
        $finish;
    end

endmodule