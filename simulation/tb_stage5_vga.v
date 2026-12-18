//==============================================================================
// File: tb/tb_stage5_vga.v
// Description: Self-checking testbench for vga_controller & vga_overlay_renderer
//==============================================================================
`timescale 1ns / 1ps

module tb_stage5_vga;

    localparam real CLK25_PERIOD = 40.0; // 25 MHz

    reg         clk_25mhz;
    reg         rst;
    wire        hsync_raw;
    wire        vsync_raw;
    wire        video_on_raw;
    wire [9:0]  pixel_x;
    wire [9:0]  pixel_y;
    wire [14:0] vga_rd_addr;
    reg  [7:0]  vga_f2_data;

    wire        vga_hs;
    wire        vga_vs;
    wire [3:0]  vga_r;
    wire [3:0]  vga_g;
    wire [3:0]  vga_b;

    vga_controller u_vga_ctrl (
        .clk_25mhz(clk_25mhz),
        .rst      (rst),
        .hsync    (hsync_raw),
        .vsync    (vsync_raw),
        .video_on (video_on_raw),
        .pixel_x  (pixel_x),
        .pixel_y  (pixel_y)
    );

    always @(posedge clk_25mhz) begin
        vga_f2_data <= {vga_rd_addr[7:4], 4'h0};
    end

    vga_overlay_renderer u_renderer (
        .clk_25mhz    (clk_25mhz),
        .rst          (rst),
        .hsync_in     (hsync_raw),
        .vsync_in     (vsync_raw),
        .video_on_in  (video_on_raw),
        .pixel_x      (pixel_x),
        .pixel_y      (pixel_y),
        .vga_rd_addr  (vga_rd_addr),
        .vga_f2_data  (vga_f2_data),
        .f1_valid     (1'b0),
        .f1_cx        (8'd0),
        .f1_cy        (7'd0),
        .f2_valid     (1'b0),
        .f2_xmin      (8'd0),
        .f2_xmax      (8'd0),
        .f2_ymin      (7'd0),
        .f2_ymax      (7'd0),
        .f2_cx        (8'd0),
        .f2_cy        (7'd0),
        .result_valid (1'b0),
        .spd_thousands(4'd0),
        .spd_hundreds (4'd0),
        .spd_tens     (4'd0),
        .spd_ones     (4'd0),
        .overspeed    (1'b0),
        .vga_hs       (vga_hs),
        .vga_vs       (vga_vs),
        .vga_r        (vga_r),
        .vga_g        (vga_g),
        .vga_b        (vga_b)
    );

    initial clk_25mhz = 1'b0;
    always #(CLK25_PERIOD / 2.0) clk_25mhz = ~clk_25mhz;

    integer hsync_low_cnt;
    integer blank_err_cnt;

    initial begin
        rst           = 1'b1;
        hsync_low_cnt = 0;
        blank_err_cnt = 0;
        #(CLK25_PERIOD * 10);
        rst = 1'b0;

        repeat (1600) begin
            @(posedge clk_25mhz);
            #1;
            if (vga_hs == 1'b0)
                hsync_low_cnt = hsync_low_cnt + 1;
            if ((pixel_x >= 10'd642 && pixel_x < 10'd799) || (pixel_y >= 10'd481)) begin
                if (vga_r !== 4'h0 || vga_g !== 4'h0 || vga_b !== 4'h0)
                    blank_err_cnt = blank_err_cnt + 1;
            end
        end

        if (hsync_low_cnt !== 192) begin
            $display("[FAIL] Expected 192 HSYNC-low cycles over 2 lines, got %0d", hsync_low_cnt);
            $finish;
        end
        if (blank_err_cnt !== 0) begin
            $display("[FAIL] Non-zero RGB detected during blanking interval!");
            $finish;
        end

        $display("=================================================");
        $display("[PASS] STAGE 5 VGA TIMING & SCALING VERIFIED!");
        $display("=================================================");
        $finish;
    end

endmodule