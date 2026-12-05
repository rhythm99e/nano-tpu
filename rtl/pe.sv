//it is a simple module what happens here is . it does the mac for us. 
// we will add a clear fundtion so that when needed we can choose whether to give the sum or just the product when we want
//a check signal will be given, when active retrusn product when low gives product +prev result
module pe
(input logic clk,
input logic reset,
input logic check,
input logic signed [7:0]a_in,
input logic signed[7:0]b_in,
output logic signed [7:0] a_out,
output logic signed[7:0]b_out,
output logic signed [31:0] result);
always_ff @(posedge clk ) //synchronous
begin
    if(reset) begin
    a_out<= 8'b0;
    b_out<= 8'b0;
    result<= 32'b0;
    end
    else if(check==0)
    begin
    a_out<= a_in;
    b_out<= b_in;
    result<=result + a_in*b_in;
    end
    else 
    begin
    a_out<=a_in;
    b_out<=b_in;
    result<=a_in*b_in;
end
end
endmodule


