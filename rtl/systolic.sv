//this moduel will commumicate with the bram . the bram will send the data along with a start puls. form this module we will send done_data_feed to the bram signeling
// the need for new data. along with data feed we also have to send done_row so that the bram can read the done_row
//the reset wont come from bram 
//to generate teh done_row and check. i wont use rotate cause in case of feeding stop it will give garbage.
//use of shif . the first 7 clk will signal that we have done_row, then at each clk i can read a row. but if a new metrix is not fed to the stagger then i cant read 
//from the moment it is fed we need 7 cycle. the first read can be done at 7 for row 0, then nex at 14 .(insted of waiting 10 clk i only have to wait 7 clk)
module systolic(input logic clk,
input logic reset,
input logic signed [7:0] a_in[3:0][3:0],
input logic signed [7:0] b_in[3:0][3:0],
output logic signed [31:0] c[3:0][3:0],//this is to prevent overflow. 19 bit will be suffice 
input logic start,
output logic [3:0] check,//this will be given to the pes.
output logic done_data_feed,
output logic  feed_under_way,// this will be used as handshake.
output logic [3:0]done_row
);

logic signed [7:0] a[3:0][4:0];//though there are 4 pes on each row. we need 5 wires for connection . three internal and 2 external.[3:4] is dead end. it is a biprodut 
//of pe feeding on itself. 
logic signed [7:0] b[4:0][3:0];
logic signed [7:0] a_initial[3:0];
logic signed [7:0] b_initial[3:0];
stagger so(
    .clk(clk),
    .reset(reset),
    .start(start),
    .a_in(a_in),
    .b_in(b_in),
    .a_out(a_initial),
    .b_out(b_initial),
    .done_data_feed(done_data_feed),
    .feed_under_way(feed_under_way),
    .check(check)
);
always_ff @(posedge clk)begin
    if (reset) done_row<=0;
    else
    done_row<={done_row[2:0],done_data_feed};//this is a concatination till first 
end
genvar i,j;
generate
for (i=0;i<4;i=i+1)begin: loop
    assign a[i][0]=a_initial[i];
    assign b[0][i]=b_initial[i];
end
endgenerate
generate
for (i=0;i<4;i=i+1)begin: loopi
    for (j=0;j<4;j=j+1)begin: loopj
     pe p(
        .clk(clk),// this does the task of propagation of the data
        .reset(reset),
        .a_in(a[i][j]),
        .b_in(b[i][j]),//the basis dataflow in this is like systolic->stagger>pad->systolic->pe->feeds data on itself.
        .result(c[i][j]),
        .a_out(a[i][j+1]),//here the data propagates
        .b_out(b[i+1][j]),
        .check(check[i])
     );
    end
end

endgenerate
endmodule