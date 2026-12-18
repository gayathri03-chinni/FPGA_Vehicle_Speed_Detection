//==============================================================================
// File: tb/tb_stage7_object_features.v
// Description: Self-checking testbench for object_feature_extractor
//==============================================================================
`timescale 1ns / 1ps

module tb_stage7_object_features;

    localparam real    CLK_PERIOD = 10.0;
    localparam integer IMG_W      = 160;
    localparam integer IMG_H      = 120;

    reg         clk;
    reg         rst;
    reg         clear_results;
    reg         fg_mask_valid;
    reg         fg_mask_frame_id;
    reg  [7:0]  fg_mask_x;
    reg  [6:0]  fg_mask_y;
    reg         fg_mask_pixel;

    wire        f1_valid;
    wire [14:0] f1_fg_count;
    wire [7:0]  f1_xmin, f1_xmax, f1_cx;
    wire [6:0]  f1_ymin, f1_ymax, f1_cy;
    wire        f1_done;

    wire        f2_valid;
    wire [14:0] f2_fg_count;
    wire [7:0]  f2_xmin, f2_xmax, f2_cx;
    wire [6:0]  f2_ymin, f2_ymax, f2_cy;
    wire        f2_done;

    wire        both_valid;
    wire        busy;

    object_feature_extractor #(
        .IMG_W           (IMG_W),
        .IMG_H           (IMG_H),
        .DEFAULT_MIN_AREA(12'd20)
    ) dut (
        .clk             (clk),
        .rst             (rst),
        .clear_results   (clear_results),
        .use_default_area(1'b1),
        .cfg_min_area    (12'd20),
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
        .f1_sum_x        (),
        .f1_sum_y        (),
        .f1_cx           (f1_cx),
        .f1_cy           (f1_cy),
        .f1_done         (f1_done),
        .f2_valid        (f2_valid),
        .f2_fg_count     (f2_fg_count),
        .f2_xmin         (f2_xmin),
        .f2_xmax         (f2_xmax),
        .f2_ymin         (f2_ymin),
        .f2_ymax         (f2_ymax),
        .f2_sum_x        (),
        .f2_sum_y        (),
        .f2_cx           (f2_cx),
        .f2_cy           (f2_cy),
        .f2_done         (f2_done),
        .both_valid      (both_valid),
        .busy            (busy)
    );

    initial clk = 1'b0;
    always #(CLK_PERIOD / 2.0) clk = ~clk;

    task stream_frame_mask;
        input       frame_id;
        input [7:0] x0;
        input [7:0] x1;
        input [6:0] y0;
        input [6:0] y1;
        input       enable_box;
        integer x, y;
        begin
            for (y = 0; y < IMG_H; y = y + 1) begin
                for (x = 0; x < IMG_W; x = x + 1) begin
                    @(posedge clk);
                    fg_mask_valid    <= 1'b1;
                    fg_mask_frame_id <= frame_id;
                    fg_mask_x        <= x[7:0];
                    fg_mask_y        <= y[6:0];
                    fg_mask_pixel    <= enable_box && (x >= x0) && (x <= x1) && (y >= y0) && (y <= y1);
                end
            end
            @(posedge clk);
            fg_mask_valid <= 1'b0;
            fg_mask_pixel <= 1'b0;
            // Wait 30 cycles for 22-cycle restoring divider to complete
            repeat (30) @(posedge clk);
        end
    endtask

    initial begin
        rst              = 1'b1;
        clear_results    = 1'b0;
        fg_mask_valid    = 1'b0;
        fg_mask_frame_id = 1'b0;
        fg_mask_x        = 8'd0;
        fg_mask_y        = 7'd0;
        fg_mask_pixel    = 1'b0;

        #(CLK_PERIOD * 10);
        rst = 1'b0;
        #(CLK_PERIOD * 5);

        // Stream Frame 1: 10x10 block at x=[20..29], y=[40..49] -> cx=24, cy=44
        stream_frame_mask(1'b0, 8'd20, 8'd29, 7'd40, 7'd49, 1'b1);
        // Stream Frame 2: 10x10 block at x=[100..109], y=[40..49] -> cx=104, cy=44
        stream_frame_mask(1'b1, 8'd100, 8'd109, 7'd40, 7'd49, 1'b1);

        if (!both_valid || f1_fg_count !== 15'd100 || f2_fg_count !== 15'd100 ||
            f1_xmin !== 8'd20 || f1_xmax !== 8'd29 || f1_cx !== 8'd24 || f1_cy !== 7'd44 ||
            f2_xmin !== 8'd100 || f2_xmax !== 8'd109 || f2_cx !== 8'd104 || f2_cy !== 7'd44) begin
            $display("[FAIL] Feature extractor mismatch: f1=(%0d,%0d) f2=(%0d,%0d)",
                     f1_cx, f1_cy, f2_cx, f2_cy);
            $finish;
        end
        $display("[PASS] Valid two-frame bounding boxes & centroids verified.");

        // Clear and test small noise rejection (3x3 = 9 pixels < min_area 20)
        @(posedge clk);
        clear_results <= 1'b1;
        @(posedge clk);
        clear_results <= 1'b0;
        @(posedge clk);

        stream_frame_mask(1'b0, 8'd10, 8'd12, 7'd10, 7'd12, 1'b1);
        if (f1_valid !== 1'b0) begin
            $display("[FAIL] Small noise blob (<20 px) was not rejected!");
            $finish;
        end
        $display("[PASS] Small noise blob rejected properly.");

        $display("=================================================");
        $display("[PASS] STAGE 7 OBJECT FEATURE EXTRACTOR VERIFIED!");
        $display("=================================================");
        $finish;
    end

endmodule