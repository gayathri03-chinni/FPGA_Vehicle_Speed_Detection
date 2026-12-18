//==============================================================================
// File: tb/tb_stage9_full_system.v
// Description: Self-checking testbench for vga_overlay_renderer & font_rom_8x8
//==============================================================================
`timescale 1ns / 1ps

module tb_stage9_full_system;

    localparam real CLK25_PERIOD = 40.0;

    reg         clk_25mhz;
    reg         rst;
    reg         hsync_in;
    reg         vsync_in;
    reg         video_on_in;
    reg  [9:0]  pixel_x;
    reg  [9:0]  pixel_y;
    wire [14:0] vga_rd_addr;
    reg         overspeed;

    wire        vga_hs;
    wire        vga_vs;
    wire [3:0]  vga_r;
    wire [3:0]  vga_g;
    wire [3:0]  vga_b;

    vga_overlay_renderer dut (
        .clk_25mhz    (clk_25mhz),
        .rst          (rst),
        .hsync_in     (hsync_in),
        .vsync_in     (vsync_in),
        .video_on_in  (video_on_in),
        .pixel_x      (pixel_x),
        .pixel_y      (pixel_y),
        .vga_rd_addr  (vga_rd_addr),
        .vga_f2_data  (8'h40),
        .f1_valid     (1'b1),
        .f1_cx        (8'd40),
        .f1_cy        (7'd60),
        .f2_valid     (1'b1),
        .f2_xmin      (8'd80),
        .f2_xmax      (8'd100),
        .f2_ymin      (7'd50),
        .f2_ymax      (7'd70),
        .f2_cx        (8'd90),
        .f2_cy        (7'd60),
        .result_valid (1'b1),
        .spd_thousands(4'd0),
        .spd_hundreds (4'd4),
        .spd_tens     (4'd5),
        .spd_ones     (4'd0),
        .overspeed    (overspeed),
        .vga_hs       (vga_hs),
        .vga_vs       (vga_vs),
        .vga_r        (vga_r),
        .vga_g        (vga_g),
        .vga_b        (vga_b)
    );

    initial clk_25mhz = 1'b0;
    always #(CLK25_PERIOD / 2.0) clk_25mhz = ~clk_25mhz;

    task probe_pixel;
        input [9:0] x;
        input [9:0] y;
        begin
            @(posedge clk_25mhz);
            pixel_x     <= x;
            pixel_y     <= y;
            video_on_in <= 1'b1;
            @(posedge clk_25mhz);
            @(posedge clk_25mhz);
            #1;
        end
    endtask

    initial begin
        rst         = 1'b1;
        hsync_in    = 1'b1;
        vsync_in    = 1'b1;
        video_on_in = 1'b0;
        pixel_x     = 10'd0;
        pixel_y     = 10'd0;
        overspeed   = 1'b0;

        #(CLK25_PERIOD * 5);
        rst = 1'b0;

        // 1. Check Red Bounding Box top edge at x = 80*4 = 320, y = 50*4 = 200
        probe_pixel(10'd320, 10'd200);
        if (vga_r !== 4'hF || vga_g !== 4'h0 || vga_b !== 4'h0) begin
            $display("[FAIL] Expected Red BBox at (320,200), got RGB=%h%h%h", vga_r, vga_g, vga_b);
            $finish;
        end
        $display("[PASS] Red Bounding Box overlay verified.");

        // 2. Check Cyan Frame 2 centroid crosshair at x = 90*4+2 = 362, y = 60*4+2 = 242
        probe_pixel(10'd362, 10'd242);
        if (vga_r !== 4'h0 || vga_g !== 4'hF || vga_b !== 4'hF) begin
            $display("[FAIL] Expected Cyan F2 crosshair at (362,242), got RGB=%h%h%h", vga_r, vga_g, vga_b);
            $finish;
        end
        $display("[PASS] Cyan Frame 2 centroid crosshair verified.");

        // 3. Check Green Frame 1 centroid crosshair at x = 40*4+2 = 162, y = 60*4+2 = 242
        probe_pixel(10'd162, 10'd242);
        if (vga_r !== 4'h0 || vga_g !== 4'hF || vga_b !== 4'h0) begin
            $display("[FAIL] Expected Green F1 crosshair at (162,242), got RGB=%h%h%h", vga_r, vga_g, vga_b);
            $finish;
        end
        $display("[PASS] Green Frame 1 centroid crosshair verified.");

        // 4. Check HUD Text ("NORMAL" green vs "OVERSPEED" red at x=482, y=6)
        overspeed = 1'b0;
        probe_pixel(10'd482, 10'd6);
        if (vga_g !== 4'hF || vga_r !== 4'h2) begin
            $display("[FAIL] Expected Green 'NORMAL' HUD glyph, got RGB=%h%h%h", vga_r, vga_g, vga_b);
            $finish;
        end

        overspeed = 1'b1;
        probe_pixel(10'd482, 10'd6);
        if (vga_r !== 4'hF || vga_g !== 4'h2) begin
            $display("[FAIL] Expected Red 'OVERSPEED' HUD glyph, got RGB=%h%h%h", vga_r, vga_g, vga_b);
            $finish;
        end
        $display("[PASS] Color-coded HUD text ('NORMAL' / 'OVERSPEED') verified.");

        $display("=================================================");
        $display("[PASS] STAGE 9 VGA OVERLAY & HUD VERIFIED!");
        $display("=================================================");
        $finish;
    end

endmodule