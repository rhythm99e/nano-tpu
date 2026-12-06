//this module is just for the padding. we dont use this for teh actual comput.
//we use the stagger. yes there is only 7 cycle here tough we need 10 cycle to totallyt propagate
// the 10 cycle comes form teh bootm of the matrix table. as it is padded with 0 at first . at cycle 7 we get the data to 30 then after 3 aadditional cycle we get the toal accumulate
//trying to improve the speed. dont want the stagger to be ideal . so each matrix unit will be ready by 4 clk . replace and work
//the data will be ready at first 4 cycle. then 1 data will be ready at each clk after that till 10 cycle
//so for maximum parallism we have 2 choices
//1 we read the data of c row from row . the feeding of data will be completed in the first 7 cycle for the entire grid  . but the calulation wont .
//the first row will be compled in 7 cycle. then next in 8 and so on
// so we read the data row from row so that we dont have to wait for 10 clk
//after the 7 clk cycle we will change the a and b completely but feed in a different pace
//his will work cause say the 4rth row will be read in 10 clk . the new data we feed wont do a thing cause of 0 padding .
//2 . this is a bit tricky thing. i dont know if the gains will be worth the complexity but here it goes
// what we plan to do is remove the 0 padding completely insed of 0 we will use the data of next matrix.
//we need multiple done signals. 6 i think . each will trigger a capture at certain locatoin and we have to clear it immediately so that next data can come.
// the issue we face is of clear. we need to clare the pes before hand . 
//to manage 4 rows individually, i will have to add four check and 4 done signal one for each row.
//the above mentioned changes will be made throught the moduel of systloic. this module is just for padding with 0 and then feeding . it will remain unchanged for now  
module stagger(input logic clk,
input logic reset,
input logic start,
input  logic signed [7:0] a_in[3:0][3:0],
input  logic signed [7:0] b_in[3:0][3:0],
output logic  signed [7:0] a_out[3:0],
output logic  signed [7:0] b_out[3:0],
output logic  done_data_feed,
output logic [3:0] check,
output logic  feed_under_way);

localparam int total_cycle=7;
logic [3:0] cycle_count;
logic running;
assign feed_under_way=running;//i can use !feed_under_way to say i need next matrix.//it will be used for handshake.
always_ff @(posedge clk ) begin
    //default case if conditions meet then override will take place
    done_data_feed<=0;
    check<=0;
    a_out          <= '{default: '0};   
    b_out          <= '{default: '0};
    if (reset) begin
        cycle_count <=0;
        running <=0;
        done_data_feed <=0;
        a_out <= '{default: 8'd0}; 
        b_out <= '{default: 8'd0}; 
        check<=0;
    end
    else if(start && !running)begin
        running <=1;
        cycle_count<=0;
        done_data_feed<=0;
    end
    else if(running)begin
        for (int i=0;i<4;i++)begin
            if(cycle_count>=4'(i)&&cycle_count<4'(i+4))begin
                a_out[i]<=a_in[i][2'(cycle_count-4'(i))];
            end
            else
                a_out[i]<=0;
            if(cycle_count>=4'(i)&&cycle_count<4'(i+4))begin
                b_out[i]<=b_in[2'(cycle_count-4'(i))][i];
            end
            else
                b_out[i]<=0;
            check[i] <= (cycle_count == 4'(i));// this line  prevents the corruption.
        end
            if(cycle_count==4'(total_cycle-1))begin//0 to 6 
                done_data_feed<=1;
                running<=0;
            end
            else
                cycle_count<=cycle_count+1;
        
    end
end
endmodule
