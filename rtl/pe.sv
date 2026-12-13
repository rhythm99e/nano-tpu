module pe(input clk,
input reset,
input check,
input logic signed[7:0]a_in,
input logic signed[7:0]b_in,
output logic signed[7:0] a_out,
output logic signed[7:0]b_out,
output logic signed[31:0] result);
always_ff @(posedge clk ) //synchronous
begin
    if(reset) begin
    a_out<= 8'b0;
    b_out<= 8'b0;
    result<= 32'b0;
    end
    else if(check==1)begin
        a_out<=a_in;
        b_out<=b_in;
        result<=a_in*b_in;
    end
    
    else
    begin
    a_out<= a_in;
    b_out<= b_in;
    result<=result + a_in*b_in;
    end
end
endmodule


