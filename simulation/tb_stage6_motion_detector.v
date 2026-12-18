//==============================================================================
// File: tb/tb_stage6_motion_detector.v
// Description: Self-checking testbench for motion_detector
//==============================================================================
`timescale 1ns / 1ps

module tb_stage6_motion_detector;

    localparam real    CLK_PERIOD = 10.0;
    localparam integer IMG_W      = 160;
    localparam integer IMG_H      = 120;
    localparam integer IMG_BYTES  = 19200;

    reg         clk;
    reg         rst;
    reg         start;
    wire [14:0] proc_rd_addr;
    reg  [7:0]  bg_rd_data;
    reg  [7:0]  f1_rd_data;
    reg  [7:0]  f2_rd_data;

    wire        fg_mask_valid;
    wire        fg_mask_frame_id;
    wire [7:0]  fg_mask_x;
    wire [6:0]  fg_mask_y;
    wire        fg_mask_pixel;
    wire        f1_valid;
    wire [14:0] f1_fg_count;
    wire [7:0]  f1_xmin, f1_xmax, f1_cx;
    wire [6:0]  f1_ymin, f1_ymax, f1_cy;
    wire        f2_valid;
    wire [14:0] f2_fg_count;
    wire [7:0]  f2_xmin, f2_xmax, f2_cx;
    wire [6:0]  f2_ymin, f2_ymax, f2_cy;
    wire        motion_valid;
    wire        busy;
    wire        proc_done;

    reg [7:0] bg_arr [0:IMG_BYTES-1];
    reg [7:0] f1_arr [0:IMG_BYTES-1];
    reg [7:0] f2_arr [0:IMG_BYTES-1];

    always @(posedge clk) begin
        bg_rd_data <= bg_arr[proc_rd_addr];
        f1_rd_data <= f1_arr[proc_rd_addr];
        f2_rd_data <= f2_arr[proc_rd_addr];
    end

    motion_detector dut (
        .clk             (clk),
        .rst             (rst),
        .start           (start),
        .use_default_cfg (1'b1),
        .cfg_thresh      (8'd25),
        .cfg_min_pixels  (12'd20),
        .proc_rd_addr    (proc_rd_addr),
        .bg_rd_data      (bg_rd_data),
        .f1_rd_data      (f1_rd_data),
        .f2_rd_data      (f2_rd_data),
        .fg_mask_valid   (fg_mask_valid),
        .fg_mask_frame_id(fg_mask_frame_id),
        .fg_mask_x       (fg_mask_x),
        .fg_mask_y       (fg_mask_y),
        .fg_mask_pixel   (fg_mask_pixel),
        .f1_valid        (f1_valid),
        .f1_fg_count     (f1_fg_count),
        .f1_xmin         (f1_xmin),
        .f1_xmax         (f1_xmax),
        .f1_ymin         (f1_ymin),
        .f1_ymax         (f1_ymax),
        .f1_cx           (f1_cx),
        .f1_cy           (f1_cy),
        .f2_valid        (f2_valid),
        .f2_fg_count     (f2_fg_count),
        .f2_xmin         (f2_xmin),
        .f2_xmax         (f2_xmax),
        .f2_ymin         (f2_ymin),
        .f2_ymax         (f2_ymax),
        .f2_cx           (f2_cx),
        .f2_cy           (f2_cy),
        .motion_valid    (motion_valid),
        .busy            (busy),
        .proc_done       (proc_done)
    );

    initial clk = 1'b0;
    always #(CLK_PERIOD / 2.0) clk = ~clk;

    integer x, y, idx;

    initial begin
        rst   = 1'b1;
        start = 1'b0;

        for (y = 0; y < IMG_H; y = y + 1) begin
            for (x = 0; x < IMG_W; x = x + 1) begin
                idx = y * IMG_W + x;
                bg_arr[idx] = 8'd40;
                f1_arr[idx] = (x >= 30 && x <= 39 && y >= 50 && y <= 59) ? 8'd200 : 8'd45;
                f2_arr[idx] = (x >= 90 && x <= 99 && y >= 50 && y <= 59) ? 8'd200 : 8'd45;
            end
        end

        #(CLK_PERIOD * 10);
        rst = 1'b0;
        #(CLK_PERIOD * 5);

        @(posedge clk);
        start <= 1'b1;
        @(posedge clk);
        start <= 1'b0;

        wait (proc_done == 1'b1);
        @(posedge clk);

        if (!motion_valid || f1_fg_count !== 15'd100 || f2_fg_count !== 15'd100 ||
            f1_cx !== 8'd34 || f1_cy !== 7'd54 || f2_cx !== 8'd94 || f2_cy !== 7'd54) begin
            $display("[FAIL] Motion detector mismatch: f1_cnt=%0d f1=(%0d,%0d) f2=(%0d,%0d)",
                     f1_fg_count, f1_cx, f1_cy, f2_cx, f2_cy);
            $finish;
        end

        $display("=================================================");
        $display("[PASS] STAGE 6 MOTION DETECTOR VERIFIED!");
        $display("=================================================");
        $finish;
    end

endmodule