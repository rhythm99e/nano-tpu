module uart_tx#(
    parameter int unsigned CLK_HZ = 100_000_000,
    parameter int unsigned BAUD =115_200 
)
(input logic clk,
input logic reset,
input logic [7:0]data_in_tx,
output logic tx_data_empty,
output logic tx,
input logic valid_data_available
);
localparam int unsigned CPB = (CLK_HZ + (BAUD / 2)) / BAUD;     
localparam int unsigned CW  = (CPB > 1) ? $clog2(CPB) : 1;
logic [CW-1:0] count;
wire bit_done = (count == CW'(CPB - 1));
logic [7:0]data;
logic [2:0]count_data;
typedef enum logic [1:0]
{
    IDLE,
    START,
    DATA,
    STOP
}status;
status s;
always_ff @(posedge clk)begin
    if (reset) begin
            s     <= IDLE;
            tx          <= 1'b1;
            tx_data_empty <= 1'b1;
            count_data  <= 0;
            data        <= 0;
            count      <= 0;
    end else begin
        if (s != IDLE) count <= count + CW'(1);
    case(s)
       IDLE:begin
        if(valid_data_available)begin
        data<=data_in_tx;
        s<=START;
        tx_data_empty<=0;
        count_data<=0;
        count<=0;
        end
       end
       START:begin
        if(bit_done)begin
        tx<=0;//at start the bit must to 0 to start
        s<=DATA;
        count<=0;
        end
       end
       DATA:begin
        if(bit_done)begin
            count<=0;
        if(count_data<3'b111)begin
        tx<=data[0];
        data<={1'b0,data[7:1]};
        count_data<=count_data+3'b001;
        end
        else if(count_data==3'b111)begin
            tx<=data[0];
            s<=STOP;
        end
        end
        else begin
          tx<=tx;
          data<=data;//its a latch so this else block is not necessary i think
        end
       end
       STOP:begin
        if(bit_done)begin
        tx<=1;
        tx_data_empty<=1;
        s<=IDLE;
       end
       end
       endcase
       end
       end
endmodule


