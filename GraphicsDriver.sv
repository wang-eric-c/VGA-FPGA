module GraphicsDriver(
        input logic [9:0] hc_out,
        input logic [9:0] vc_out,
        output logic [2:0] red,
        output logic [2:0] green,
        output logic [1:0] blue,
        output logic [19:0] pixel_addr
    );
    
    always_comb
    begin
        pixel_addr = 640 * vc_out + hc_out;
        red = 3'b0;
        green = 3'b0;
        blue = 2'b0;
        
        //logic for the future:
        //red = 
        //green = 
        //blue = 
        
    end
endmodule
