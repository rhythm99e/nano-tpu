`timescale 1ns / 1ps

module tb_fsm_controller;

    // ---------------------------------------------------------
    // DUT signals
    // ---------------------------------------------------------
    logic        clk;
    logic        reset;
    logic        start;
    logic        byte_valid;
    logic        compute_done;
    logic        byte_sent;

    logic        uart_rx_en;
    logic        bram_load_en;
    logic        stagger_rd_en;
    logic        compute_en;
    logic        store_en;
    logic        uart_tx_en;
    logic        array_reset;
    logic        active_bank;
    logic [2:0]  state_dbg;

    // ---------------------------------------------------------
    // Clock: 100 MHz
    // ---------------------------------------------------------
    initial clk = 1'b0;
    always #5 clk = ~clk;   // 10 ns period

    // ---------------------------------------------------------
    // DUT
    // ---------------------------------------------------------
    fsm_controller dut (
        .clk          (clk),
        .reset        (reset),
        .start        (start),
        .byte_valid   (byte_valid),
        .compute_done (compute_done),
        .byte_sent    (byte_sent),
        .uart_rx_en   (uart_rx_en),
        .bram_load_en (bram_load_en),
        .stagger_rd_en(stagger_rd_en),
        .compute_en   (compute_en),
        .store_en     (store_en),
        .uart_tx_en   (uart_tx_en),
        .array_reset  (array_reset),
        .active_bank  (active_bank),
        .state_dbg    (state_dbg)
    );

    // ---------------------------------------------------------
    // Helpers
    // ---------------------------------------------------------
    task automatic pulse(input logic sig_ref);
        // unused placeholder
    endtask

    task automatic do_reset();
        begin
            reset = 1'b1;
            start = 1'b0;
            byte_valid = 1'b0;
            compute_done = 1'b0;
            byte_sent = 1'b0;
            repeat (4) @(posedge clk);
            reset = 1'b0;
            @(posedge clk);
        end
    endtask

    task automatic check_state(input logic [2:0] exp, input string tag);
        begin
            if (state_dbg !== exp) begin
                $error("[%s] state_dbg=%0b expected=%0b at t=%0t", tag, state_dbg, exp, $time);
                $finish;
            end else begin
                $display("[%0t] PASS: %s (state=%0b)", $time, tag, state_dbg);
            end
        end
    endtask

    task automatic check_outputs(
        input logic exp_rx,
        input logic exp_bram,
        input logic exp_stag,
        input logic exp_comp,
        input logic exp_store,
        input logic exp_tx,
        input logic exp_arst,
        input string tag
    );
        begin
            if (uart_rx_en   !== exp_rx   ||
                bram_load_en !== exp_bram ||
                stagger_rd_en!== exp_stag ||
                compute_en   !== exp_comp ||
                store_en     !== exp_store||
                uart_tx_en   !== exp_tx   ||
                array_reset  !== exp_arst) begin
                $error("[%s] bad outputs at t=%0t", tag, $time);
                $display("  rx=%b bram=%b stag=%b comp=%b store=%b tx=%b arst=%b",
                         uart_rx_en, bram_load_en, stagger_rd_en, compute_en, store_en, uart_tx_en, array_reset);
                $finish;
            end
        end
    endtask

    // ---------------------------------------------------------
    // Main test
    // ---------------------------------------------------------
    integer i;

    initial begin
        $display("======================================");
        $display(" FSM CONTROLLER TESTBENCH START");
        $display("======================================");

        do_reset();

        // 1) IDLE checks
        check_state(3'b000, "RESET->IDLE");
        check_outputs(0,0,0,0,0,0,1, "IDLE outputs");

        // 2) start -> LOAD_BRAM
        @(negedge clk);
        start = 1'b1;
        @(posedge clk);
        @(negedge clk);
        start = 1'b0;

        @(posedge clk);
        check_state(3'b001, "IDLE->LOAD_BRAM");
        check_outputs(1,1,0,0,0,0,0, "LOAD_BRAM outputs");

        // 3) send 32 byte_valid pulses (indices 0..31)
        for (i = 0; i < 32; i = i + 1) begin
            @(negedge clk);
            byte_valid = 1'b1;
            @(posedge clk);
            @(negedge clk);
            byte_valid = 1'b0;

            // still LOAD_BRAM until after the 32nd accepted byte
            if (i < 31) begin
                @(posedge clk);
                if (state_dbg !== 3'b001) begin
                    $error("Left LOAD_BRAM too early at byte %0d", i);
                    $finish;
                end
            end
        end

        // After 32nd byte, next state should be LOAD_STAGGER
        @(posedge clk);
        check_state(3'b010, "LOAD_BRAM->LOAD_STAGGER");
        check_outputs(0,0,1,0,0,0,0, "LOAD_STAGGER outputs");

        // 4) wait 16 clocks in LOAD_STAGGER (0..15)
        // counter increments each cycle; after count==15 transition happens next edge
        repeat (15) @(posedge clk);
        // on the cycle where stagger_counter becomes 15, next_state=COMPUTE
        @(posedge clk);
        check_state(3'b011, "LOAD_STAGGER->COMPUTE");
        check_outputs(0,0,0,1,0,0,0, "COMPUTE outputs");

        // 5) pulse compute_done
        @(negedge clk);
        compute_done = 1'b1;
        @(posedge clk);
        @(negedge clk);
        compute_done = 1'b0;

        @(posedge clk);
        check_state(3'b100, "COMPUTE->STORE");
        check_outputs(0,0,0,0,1,0,0, "STORE outputs");

        // 6) 16 store cycles (0..15)
        repeat (15) @(posedge clk);
        @(posedge clk);
        check_state(3'b101, "STORE->TRANSMIT");
        check_outputs(0,0,0,0,0,1,0, "TRANSMIT outputs");

        // 7) 64 byte_sent pulses (0..63)
        for (i = 0; i < 64; i = i + 1) begin
            @(negedge clk);
            byte_sent = 1'b1;
            @(posedge clk);
            @(negedge clk);
            byte_sent = 1'b0;

            if (i < 63) begin
                @(posedge clk);
                if (state_dbg !== 3'b101) begin
                    $error("Left TRANSMIT too early at byte %0d", i);
                    $finish;
                end
            end
        end

        @(posedge clk);
        check_state(3'b000, "TRANSMIT->IDLE");
        check_outputs(0,0,0,0,0,0,1, "back to IDLE outputs");

        // 8) active_bank placeholder stays 0
        if (active_bank !== 1'b0) begin
            $error("active_bank should be 0 in single-buffer mode");
            $finish;
        end

        $display("======================================");
        $display(" ALL FSM TESTS PASSED");
        $display("======================================");
        $finish;
    end

    // timeout watchdog
    initial begin
        #2000000;
        $error("TIMEOUT: FSM test did not finish");
        $finish;
    end

endmodule