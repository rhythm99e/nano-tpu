module fsm_controller (
    input  logic        clk,//for start and end
    input  logic        reset,//
    input  logic        start,//these will be used to change the sate
    input  logic        byte_valid,
    input  logic        compute_done,
    input  logic        byte_sent,
    output logic        uart_rx_en,//control to other modules
    output logic        bram_load_en,
    output logic        stagger_rd_en,
    output logic        compute_en,
    output logic        store_en,
    output logic        uart_tx_en,
    output logic        array_reset,
    output logic        active_bank,
    output logic [2:0]  state_dbg//debug to see from the board
);
    typedef enum logic [2:0] {
        IDLE          = 3'b000,
        LOAD_BRAM     = 3'b001,
        LOAD_STAGGER  = 3'b010,
        COMPUTE       = 3'b011,
        STORE         = 3'b100,
        TRANSMIT      = 3'b101
    } state_t;

    state_t current_state, next_state;
    //the followin will be used to decide the change in state
    logic [4:0] load_counter;
    logic [3:0] stagger_counter;
    logic [3:0] store_counter;
    logic [5:0] tx_counter;
    always_ff @(posedge clk or posedge reset)begin//async
      if (reset)
            current_state <= IDLE;
        else
            current_state <= next_state;
    end
        always_comb begin
        next_state = current_state;
                case (current_state)
            IDLE: begin
                if (start)
                    next_state = LOAD_BRAM;
            end
                        LOAD_BRAM: begin
                if (byte_valid && load_counter == 5'd31)// the byte_valid is imp 
                  //cause it shows complete 8 bits have arrived
                    next_state = LOAD_STAGGER;
            end
                        LOAD_STAGGER: begin
                if (stagger_counter == 4'd15)
                    next_state = COMPUTE;
            end
                        COMPUTE: begin
                if (compute_done)
                    next_state = STORE;
            end
                        STORE: begin
                if (store_counter == 4'd15)//cause total of 16 data
                    next_state = TRANSMIT;
            end
                        TRANSMIT: begin
                if (byte_sent && tx_counter == 6'd63)//in max we double right. 
                //in mac 
                    next_state = IDLE;
            end
                        default: next_state = IDLE;
        endcase
        end
        //genetate the control signal
         always_comb begin
        uart_rx_en    = 1'b0;
        bram_load_en  = 1'b0;
        stagger_rd_en = 1'b0;
        compute_en    = 1'b0;
        store_en      = 1'b0;
        uart_tx_en    = 1'b0;
        array_reset   = 1'b0;
        state_dbg     = current_state;
                case (current_state)
            IDLE: begin
                array_reset = 1'b1;
            end
                        LOAD_BRAM: begin
                uart_rx_en   = 1'b1;//say you can send the data and bram to receive that
                bram_load_en = 1'b1;
            end
                        LOAD_STAGGER: begin
                stagger_rd_en = 1'b1;
            end
                        COMPUTE: begin
                compute_en = 1'b1;
            end
                        STORE: begin
                store_en = 1'b1;
            end
                        TRANSMIT: begin
                uart_tx_en = 1'b1;
            end
        endcase
         end
         // the counters which will give the condition to change the state.
             always_ff @(posedge clk or posedge reset) begin
        if (reset)
            load_counter <= 5'd0;
        else if (current_state == IDLE)//this handels the reset in a way
        //what happens is when we are in the load bram state then only it will count to 32d. then it will again be triggered after going throught the ideal state
        //in a sense teh state=idal works like a local reset. while the reset is a master reset which clears the entire fsm
            load_counter <= 5'd0;
        else if (current_state == LOAD_BRAM && byte_valid)
            load_counter <= load_counter + 1'b1;
    end
        always_ff @(posedge clk or posedge reset) begin
        if (reset)
            stagger_counter <= 4'd0;
        else if (current_state == IDLE)
            stagger_counter <= 4'd0;
        else if (current_state == LOAD_STAGGER)
            stagger_counter <= stagger_counter + 1'b1;
    end
        always_ff @(posedge clk or posedge reset) begin
        if (reset)
            store_counter <= 4'd0;
        else if (current_state == IDLE)
            store_counter <= 4'd0;
        else if (current_state == STORE)
            store_counter <= store_counter + 1'b1;
    end
        always_ff @(posedge clk or posedge reset) begin
        if (reset)
            tx_counter <= 6'd0;
        else if (current_state == IDLE)
            tx_counter <= 6'd0;
        else if (current_state == TRANSMIT && byte_sent)
            tx_counter <= tx_counter + 1'b1;
    end
        always_ff @(posedge clk or posedge reset) begin
        if (reset)
            active_bank <= 1'b0;
        else begin
            // PLACEHOLDER: for the future use of double buffer
            // Requires BRAM depth doubled from 16 to 32 entries
            // if (current_state == TRANSMIT && byte_sent && tx_counter == 6'd63)
            //     active_bank <= ~active_bank;
            active_bank <= 1'b0;
        end
    end
endmodule


