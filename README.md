# VGA-FPGA

A basic 640×480 @ 60 Hz VGA pipeline in SystemVerilog for the Digilent ZYBO Z7-10 (Xilinx Zynq-7000, `xc7z010clg400-1`). Built for IEEE @ UCLA DAV Lab 3.

A 25 MHz pixel clock drives a timing generator that produces hsync, vsync, and pixel coordinates. A graphics module turns those coordinates into a color, a double buffer separates render and display, and the VGA module emits 12-bit RGB to the display.

## Module hierarchy

```
top
├── clk_wiz_0       // Vivado MMCM IP: 125 MHz -> 25 MHz pixel clock
├── vga             // VGA timing generator, hsync/vsync, blanking, RGB output
├── GraphicsDriver  // (hc, vc) -> color + linear pixel address
└── DoubleBuffer    // 2 frame buffers (640x480x8 bit) alternating per frame
```

## Modules

### `vga.sv`

VESA 640×480 @ 60 Hz timing generator. Produces an 800×525 raster with:

| Phase             | Horizontal (pixels) | Vertical (lines) |
|-------------------|--------------------:|-----------------:|
| Active video      | 640                 | 480              |
| Front porch       | 16                  | 10               |
| Sync pulse        | 96                  | 2                |
| Back porch        | 48                  | 33               |
| **Total**         | **800**             | **525**          |

Inputs: `vgaclk` (25 MHz), `rst`, and 8-bit RGB (3R/3G/2B) from upstream.
Outputs: `hsync`, `vsync`, 12-bit RGB (left-shifted to 4 bits per channel), and `hc_out`/`vc_out` so downstream modules can stay in sync with the raster.

### `GraphicsDriver.sv`

Combinational. Takes the current `(hc_out, vc_out)` and produces both the RGB value for that pixel and the linear address `pixel_addr = 640 * vc_out + hc_out`. Currently outputs solid black — wire in your own logic to draw something.

### `DoubleBuffer.sv`

Two 307 200 × 8 bit buffers (`bufA`, `bufB`). A `sel` bit flips at the start of each frame (when `hc==0 && vc==0`), so one buffer is being read for display while the other is being written. Returns the 8-bit color split into 3R/3G/2B for the VGA module.

### `top.sv`

Wires the MMCM clocking wizard to the 125 MHz onboard clock, generates a reset shift register synchronous to the 25 MHz pixel clock, and connects the three submodules.

## Testbench

`vga_tb.sv` verifies the VGA timing generator in nine tests:

1. Reset zeroes the counters
2. `hc` increments every cycle
3. `hc` wraps at 800 and `vc` increments
4. `vc` wraps at 525
5. `hsync` is low exactly during `hc ∈ [656, 752)`
6. `vsync` is low exactly during `vc ∈ [490, 492)`
7. Color outputs propagate correctly in the active area
8. Color outputs are blanked during horizontal blanking
9. Color outputs are blanked during vertical blanking

Run via **Run Simulation → Run Behavioral Simulation** in Vivado, then `run all` in the Tcl console to step past `$finish`.

## Build (Vivado)

1. Create a new RTL project targeting `xc7z010clg400-1`.
2. Add `top.sv`, `vga.sv`, `GraphicsDriver.sv`, `DoubleBuffer.sv` as design sources; add `vga_tb.sv` as a simulation source.
3. Generate the **Clocking Wizard** IP as `clk_wiz_0` with a 125 MHz input and a 25 MHz output. Use **Active High** reset to match `top.sv`.
4. Add a constraints file mapping `clk` to the 125 MHz onboard clock and `hsync`/`vsync`/`red`/`green`/`blue` to the appropriate Pmod pins (e.g. driving a `PmodVGA`).
5. Generate bitstream and program the board.

## Notes

The ZYBO Z7-10 does not have a native VGA connector. A Digilent **PmodVGA** plugged into two Pmod headers (or an external VGA DAC of equivalent layout) is required to actually display anything.
