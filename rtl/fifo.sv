//this model will help in the pipelie. the data form the uart will be in series this will capture the data before hand so that a chunk of 8 bit data 
//is given to the end user
//it will be used as 8 bit deep for the uart rx and 32 bit deep for the uart tx
module fifo#(
    parameter int data_width=8
)
(
    input logic clk,
    input logic reset,
    input logic ready_to_take_data,
    input logic have_valid_data_for_you,
    input logic [data_width-1:0]receive_data,
    output logic [data_width-1:0]send_data, //it will be bram for input and uart_tx for the output
    output logic valid_data_available,//this will signal that the fifo has the valid data available
    output logic available_to_override//this signal will be given when the data is send successfully.it is valid_data_available & ready_to_take_Data|reset
);
logic [data_width-1:0]internal_buffer;
always_ff @(posedge clk)begin

    if(reset==1)begin
        valid_data_available<=0;
        available_to_override<=1;
        send_data<=0;
        internal_buffer<=0;
    end
    else if(available_to_override && have_valid_data_for_you)begin
        internal_buffer<=receive_data;
        available_to_override<=0;
        valid_data_available<=1;
    end
    else if(valid_data_available & ready_to_take_data) begin
        send_data<=internal_buffer;
        available_to_override<=1;
        valid_data_available<=0;
    end
end
endmodule
