module DoubleBuffer(
        input logic clk,
        input logic [9:0] hc_out,
        input logic [9:0] vc_out,
        input logic [19:0] write_addr,
        input logic [2:0] red,
        input logic [2:0] green,
        input logic [1:0] blue,
        
        output logic [2:0] out_red,
        output logic [2:0] out_green,
        output logic [1:0] out_blue,
        output logic [19:0] read_addr
    );
    
    logic [7:0] bufA [0:307199];
    logic [7:0] bufB [0:307199];
    
    logic sel;
    
    always_ff @(posedge clk)
    begin
        if(hc_out == 0 && vc_out == 0)
        begin
            sel <= ~sel;
        end
    end
    
    logic [19:0] read_ad, write_ad;
    always_comb
    begin
        read_ad = 640 * vc_out + hc_out;
        read_addr = read_ad;
        write_ad = write_addr;
    end
    
    always_ff @(posedge clk)
    begin
        if(sel == 0)
        begin
            bufA[write_ad] <= {red, green, blue};
            out_red <= bufB[read_ad][7:5];
            out_green <= bufB[read_ad][4:2];
            out_blue <= bufB[read_ad][1:0];
        end
        else
        begin
            bufB[write_ad] <= {red, green, blue};
            out_red <= bufA[read_ad][7:5];
            out_green <= bufA[read_ad][4:2];
            out_blue <= bufA[read_ad][1:0];
        end
    end
    
    
endmodule
