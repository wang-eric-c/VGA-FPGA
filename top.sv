module top(
    input logic clk,
    output logic hsync,
    output logic vsync,
    output logic [3:0] red,
    output logic [3:0] green,
    output logic [3:0] blue       
    );
    
    logic clk_25mhz;
    logic locked;
    
    clk_wiz_0 clk_inst (
        .clk_in1  (clk),
        .clk_out1 (clk_25mhz),
        .reset    (1'b0),
        .locked   (locked)
    );
    
    logic [3:0] rst_sr;
    always_ff @(posedge clk_25mhz) begin
        rst_sr <= {rst_sr[2:0], ~locked};
    end
    logic rst;
    assign rst = rst_sr[3];
    
    
    logic [9:0] hc, vc;
    logic [2:0] g_red, g_green;
    logic [1:0] g_blue;
    logic [19:0] pixel_addr;
    
    logic [2:0] b_red, b_green;
    logic [1:0] b_blue;
    
    GraphicsDriver gfx_driver (
        .hc_out(hc),
        .vc_out(vc),
        .red(g_red),
        .green(g_green),
        .blue(g_blue),
        .pixel_addr(pixel_addr)
    );
    
    vga vga_inst(
        .vgaclk(clk_25mhz),
        .rst(rst),
        .input_red(b_red),
        .input_green(b_green),
        .input_blue(b_blue),
        .hc_out(hc),
        .vc_out(vc),
        .hsync(hsync),
        .vsync(vsync),
        .red(red),
        .green(green),
        .blue(blue)
    );
    
    DoubleBuffer db (
        .clk(clk_25mhz),
        .hc_out(hc),
        .vc_out(vc),
        .write_addr(pixel_addr),
        .red(g_red),
        .green(g_green),
        .blue(g_blue),
        
        .out_red(b_red),
        .out_green(b_green),
        .out_blue(b_blue),
        .read_addr()
    );
    
endmodule
