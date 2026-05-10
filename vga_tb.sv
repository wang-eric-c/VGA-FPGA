`timescale 1ns/1ps

module vga_tb;

    // ----------------------------------------------------------------
    // DUT signals
    // ----------------------------------------------------------------
    logic        vgaclk;
    logic        rst;
    logic [2:0]  input_red;
    logic [2:0]  input_green;
    logic [1:0]  input_blue;

    logic [9:0]  hc_out;
    logic [9:0]  vc_out;
    logic        hsync;
    logic        vsync;
    logic [3:0]  red;
    logic [3:0]  green;
    logic [3:0]  blue;

    // ----------------------------------------------------------------
    // VGA timing constants (must match vga.sv)
    // ----------------------------------------------------------------
    localparam HPIXELS = 640;
    localparam HFP     = 16;
    localparam HSPULSE = 96;
    localparam HBP     = 48;
    localparam HTOTAL  = 800;

    localparam VPIXELS = 480;
    localparam VFP     = 10;
    localparam VSPULSE = 2;
    localparam VBP     = 33;
    localparam VTOTAL  = 525;

    localparam HSYNC_START = HPIXELS + HFP;           // 656
    localparam HSYNC_END   = HPIXELS + HFP + HSPULSE; // 752
    localparam VSYNC_START = VPIXELS + VFP;            // 490
    localparam VSYNC_END   = VPIXELS + VFP + VSPULSE; // 492

    // ----------------------------------------------------------------
    // DUT
    // ----------------------------------------------------------------
    vga dut (
        .vgaclk      (vgaclk),
        .rst         (rst),
        .input_red   (input_red),
        .input_green (input_green),
        .input_blue  (input_blue),
        .hc_out      (hc_out),
        .vc_out      (vc_out),
        .hsync       (hsync),
        .vsync       (vsync),
        .red         (red),
        .green       (green),
        .blue        (blue)
    );

    // 25 MHz clock - period = 40 ns
    initial vgaclk = 0;
    always #20 vgaclk = ~vgaclk;

    // ----------------------------------------------------------------
    // Pass/fail tracking
    // ----------------------------------------------------------------
    int pass_cnt = 0;
    int fail_cnt = 0;

    task automatic check(
        input string label,
        input logic   got,
        input logic   exp
    );
        if (got === exp) begin
            $display("  PASS  [%s]  got=%b", label, got);
            pass_cnt++;
        end else begin
            $display("  FAIL  [%s]  expected=%b  got=%b  (hc=%0d vc=%0d)",
                     label, exp, got, hc_out, vc_out);
            fail_cnt++;
        end
    endtask

    // Sampling at negedge ensures FFs have settled from the previous posedge,
    // avoiding NBA (nonblocking assignment) race conditions.
    task automatic tick_then_sample(input int n);
        repeat(n) @(posedge vgaclk);
        @(negedge vgaclk);
    endtask

    // Reset to known state.
    task automatic do_reset();
        rst = 1;
        repeat(3) @(posedge vgaclk);
        @(negedge vgaclk);
        rst = 0;
        @(posedge vgaclk);
        @(negedge vgaclk);  // one cycle post-reset to settle
    endtask

    // Fast-forward until hc==h AND vc==v, always sampled at negedge.
    task automatic goto_hv(input int h, input int v);
        int timeout = HTOTAL * VTOTAL + 10;
        // Align to negedge first so all checks are at negedge
        @(negedge vgaclk);
        while (timeout > 0 && !(hc_out == h && vc_out == v)) begin
            @(posedge vgaclk);
            @(negedge vgaclk);
            timeout--;
        end
        if (timeout == 0)
            $display("  WARN  goto_hv(%0d,%0d) timed out", h, v);
        // Now at a negedge where hc==h, vc==v
    endtask

    // ----------------------------------------------------------------
    // Tests
    // ----------------------------------------------------------------
    initial begin
        $dumpfile("vga_tb.vcd");
        $dumpvars(0, vga_tb);

        input_red   = 3'b101;
        input_green = 3'b011;
        input_blue  = 2'b10;
        rst = 0;

        // ====================================================
        // TEST 1: Reset zeroes the counters
        // ====================================================
        $display("\n=== TEST 1: Reset ===");
        rst = 1;
        tick_then_sample(4);
        check("hc==0 after rst", (hc_out == 0), 1'b1);
        check("vc==0 after rst", (vc_out == 0), 1'b1);
        rst = 0;

        // ====================================================
        // TEST 2: hc increments each cycle
        // ====================================================
        $display("\n=== TEST 2: hc increments ===");
        do_reset();
        begin
            logic [9:0] prev_hc;
            int ok;
            ok = 1;
            prev_hc = hc_out;
            repeat(10) begin
                @(posedge vgaclk);
                @(negedge vgaclk);
                if (hc_out !== prev_hc + 1) begin
                    $display("  FAIL  hc did not increment: prev=%0d now=%0d",
                             prev_hc, hc_out);
                    ok = 0;
                end
                prev_hc = hc_out;
            end
            if (ok) begin
                $display("  PASS  hc incremented correctly for 10 cycles");
                pass_cnt++;
            end else
                fail_cnt++;
        end

        // ====================================================
        // TEST 3: hc wraps at HTOTAL, vc increments
        // ====================================================
        $display("\n=== TEST 3: hc wrap + vc increment ===");
        do_reset();
        goto_hv(HTOTAL - 1, 0);
        check("hc at HTOTAL-1",  (hc_out == HTOTAL - 1), 1'b1);
        @(posedge vgaclk); @(negedge vgaclk);
        check("hc wraps to 0",   (hc_out == 0),           1'b1);
        check("vc increments",   (vc_out == 1),           1'b1);

        // ====================================================
        // TEST 4: vc wraps at end of frame
        // ====================================================
        $display("\n=== TEST 4: vc wrap at end of frame ===");
        do_reset();
        goto_hv(HTOTAL - 1, VTOTAL - 1);
        check("hc at HTOTAL-1",  (hc_out == HTOTAL - 1), 1'b1);
        check("vc at VTOTAL-1",  (vc_out == VTOTAL - 1), 1'b1);
        @(posedge vgaclk); @(negedge vgaclk);
        check("hc wraps to 0",   (hc_out == 0),           1'b1);
        check("vc wraps to 0",   (vc_out == 0),           1'b1);

        // ====================================================
        // TEST 5: hsync pulse timing
        // ====================================================
        $display("\n=== TEST 5: hsync pulse ===");
        do_reset();

        goto_hv(HSYNC_START - 1, 0);
        check("hsync high before pulse",      hsync, 1'b1);

        @(posedge vgaclk); @(negedge vgaclk);
        check("hc at HSYNC_START",            (hc_out == HSYNC_START), 1'b1);
        check("hsync low at pulse start",     hsync, 1'b0);

        goto_hv(HSYNC_END - 1, 0);
        check("hsync still low at pulse end", hsync, 1'b0);

        @(posedge vgaclk); @(negedge vgaclk);
        check("hc at HSYNC_END",              (hc_out == HSYNC_END), 1'b1);
        check("hsync high after pulse",       hsync, 1'b1);

        // ====================================================
        // TEST 6: vsync pulse timing
        // ====================================================
        $display("\n=== TEST 6: vsync pulse ===");
        do_reset();

        // vc only increments when hc wraps (HTOTAL-1 -> 0),
        // so we must approach each vc boundary via hc=HTOTAL-1.
        goto_hv(HTOTAL - 1, VSYNC_START - 1);
        check("vsync high before pulse",      vsync, 1'b1);

        @(posedge vgaclk); @(negedge vgaclk); // hc wraps -> vc becomes VSYNC_START
        check("vc at VSYNC_START",            (vc_out == VSYNC_START), 1'b1);
        check("vsync low at pulse start",     vsync, 1'b0);

        goto_hv(HTOTAL - 1, VSYNC_END - 1);
        check("vsync still low at pulse end", vsync, 1'b0);

        @(posedge vgaclk); @(negedge vgaclk); // hc wraps -> vc becomes VSYNC_END
        check("vc at VSYNC_END",              (vc_out == VSYNC_END), 1'b1);
        check("vsync high after pulse",       vsync, 1'b1);

        // ====================================================
        // TEST 7: Color in active area
        // ====================================================
        $display("\n=== TEST 7: Color in active area ===");
        do_reset();
        input_red   = 3'b101;
        input_green = 3'b011;
        input_blue  = 2'b10;
        goto_hv(100, 100);
        check("red   active ({101,0}=1010)", red,   4'b1010);
        check("green active ({011,0}=0110)", green, 4'b0110);
        check("blue  active ({10,00}=1000)", blue,  4'b1000);

        // ====================================================
        // TEST 8: Color blanked in hblank
        // ====================================================
        $display("\n=== TEST 8: Color blanked in hblank ===");
        do_reset();
        goto_hv(HPIXELS + 5, 100);
        check("red   hblank", red,   4'b0000);
        check("green hblank", green, 4'b0000);
        check("blue  hblank", blue,  4'b0000);

        // ====================================================
        // TEST 9: Color blanked in vblank
        // ====================================================
        $display("\n=== TEST 9: Color blanked in vblank ===");
        do_reset();
        goto_hv(100, VPIXELS + 5);
        check("red   vblank", red,   4'b0000);
        check("green vblank", green, 4'b0000);
        check("blue  vblank", blue,  4'b0000);

        // ====================================================
        // Summary
        // ====================================================
        $display("\n==============================");
        $display("  Results: %0d passed, %0d failed", pass_cnt, fail_cnt);
        $display("==============================\n");

        $finish;
    end

endmodule