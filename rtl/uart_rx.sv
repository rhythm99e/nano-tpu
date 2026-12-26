module uart_rx #(
    parameter int unsigned baud=115000,
    parameter int unsigned clk_hz=100000000//100Mhz
)
(input logic rx_i,
input logic reset,
input logic clk,
input logic m_ready,//this is for handshake
output logic signed [7:0]data,
output logic m_valid,
output logic frame_error,
output logic overrun//to signal a byte has been lost. it will be the case when m_valid and !m_ready
);
localparam int unsigned CPb=(clk_hz+(baud/2))/baud;//we are rounding up . it will give us bit more accuracy
localparam int half=(CPb)/2;
localparam int unsigned len= $clog2(CPb);
logic [len-1:0]count;
logic [7:0] m_data;//this will be used for buffer
logic unsigned [3:0]count_data;
logic rx_s1, rx_s2, rx_prev;
always_ff @(posedge clk) begin
    if (reset) begin rx_s1 <= 1; rx_s2 <= 1; rx_prev <= 1; end   
    else begin
        rx_s1   <= rx_i;     
        rx_s2   <= rx_s1;  
        rx_prev <= rx_s2;
    end
end
wire start_edge = rx_prev && !rx_s2;//to create a edge trigger
typedef enum logic [1:0]{
    IDLE,
    START,
    DATA,
    STOP
} states;
states s;
always_ff @(posedge clk)begin
    count <= (count == len'(CPb-1)) ? '0 : count + 1'b1;
    case(s)
        IDLE:begin
            if(start_edge&&rx_i==0)begin
            s<=START;
            count_data<=0;
            count<=0;
            frame_error<=0;
            overrun<=0;
            end
        end
        START:begin
            if(count==len'(half))begin
                if(rx_i==0)
                   s<=DATA;
                else
                   s<=IDLE;
            if(m_valid)
              overrun<=1;
            end
        end
        DATA:begin
            if(count==len'(half))begin//could be an issue
             m_data<={rx_i,m_data[7:1]};
             count_data<=count_data+1;
            end
            if(count_data==4'b1000)begin
             s<=STOP;
             m_valid<=1;
            end
            else
             m_data<=m_data;
        end
        STOP:begin
            if(count==len'(half))begin
                 s<=IDLE;
             if(!rx_i)begin
                frame_error<=1;
             end
             else
             m_valid<=1;
             
            end
            else
              s<=s;
        end
        default:
         s<=IDLE;
    endcase
    if(reset==1)begin
       count<=0;
       s<=IDLE;
       count_data<=0;
       m_data<=0;
       m_valid<=0;
       frame_error<=0;
    end
    if(m_valid&&m_ready)begin
      data<=m_data;
      m_valid<=0;
end
 end

endmodule       
              
                
        

        
