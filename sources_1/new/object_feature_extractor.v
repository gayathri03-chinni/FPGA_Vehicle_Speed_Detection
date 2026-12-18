//==============================================================================
// File: rtl/object_feature_extractor.v
// Description: Single-Object Foreground Feature Extractor
//              Computes foreground pixel count, bounding box, coordinate sums,
//              and centroid (cx, cy) via 22-cycle sequential restoring divider.
//==============================================================================
`timescale 1ns / 1ps

module object_feature_extractor #(
    parameter IMG_W            = 160,
    parameter IMG_H            = 120,
    parameter DEFAULT_MIN_AREA = 12'd20
)(
    input  wire        clk,
    input  wire        rst,
    input  wire        clear_results,
    input  wire        use_default_area,
    input  wire [11:0] cfg_min_area,
    // Binary Foreground Mask Input Stream (from motion_detector)
    input  wire        fg_mask_valid,
    input  wire        fg_mask_frame_id,
    input  wire [7:0]  fg_mask_x,
    input  wire [6:0]  fg_mask_y,
    input  wire        fg_mask_pixel,
    // Frame 1 Object Features
    output reg         f1_valid,
    output reg  [14:0] f1_fg_count,
    output reg  [7:0]  f1_xmin,
    output reg  [7:0]  f1_xmax,
    output reg  [6:0]  f1_ymin,
    output reg  [6:0]  f1_ymax,
    output reg  [21:0] f1_sum_x,
    output reg  [21:0] f1_sum_y,
    output reg  [7:0]  f1_cx,
    output reg  [6:0]  f1_cy,
    output reg         f1_done,
    // Frame 2 Object Features
    output reg         f2_valid,
    output reg  [14:0] f2_fg_count,
    output reg  [7:0]  f2_xmin,
    output reg  [7:0]  f2_xmax,
    output reg  [6:0]  f2_ymin,
    output reg  [6:0]  f2_ymax,
    output reg  [21:0] f2_sum_x,
    output reg  [21:0] f2_sum_y,
    output reg  [7:0]  f2_cx,
    output reg  [6:0]  f2_cy,
    output reg         f2_done,
    // Combined Status
    output wire        both_valid,
    output reg         busy
);

    localparam [7:0] MAX_X_COORD = IMG_W - 8'd1; // 159
    localparam [6:0] MAX_Y_COORD = IMG_H - 7'd1; // 119

    localparam [1:0] S_ACCUM = 2'd0,
                     S_CHECK = 2'd1,
                     S_DIV   = 2'd2,
                     S_DONE  = 2'd3;

    reg [1:0]  state;
    reg        active_frame;

    reg [14:0] acc_count;
    reg [7:0]  acc_xmin;
    reg [7:0]  acc_xmax;
    reg [6:0]  acc_ymin;
    reg [6:0]  acc_ymax;
    reg [21:0] acc_sum_x;
    reg [21:0] acc_sum_y;

    reg [4:0]  div_bit;
    reg [21:0] rem_x, rem_y;
    reg [21:0] quot_x, quot_y;
    reg [21:0] num_x, num_y;
    reg [21:0] den_cnt;

    wire [21:0] next_rem_x = {rem_x[20:0], num_x[div_bit]};
    wire [21:0] next_rem_y = {rem_y[20:0], num_y[div_bit]};

    wire [11:0] raw_min_area  = use_default_area ? DEFAULT_MIN_AREA : cfg_min_area;
    wire [14:0] safe_min_area = (raw_min_area == 12'd0) ? 15'd1 : {3'd0, raw_min_area};

    wire is_last_pixel = fg_mask_valid &&
                         (fg_mask_x == MAX_X_COORD) &&
                         (fg_mask_y == MAX_Y_COORD);

    wire [14:0] final_count = acc_count + (fg_mask_pixel ? 15'd1 : 15'd0);
    wire [21:0] final_sum_x = acc_sum_x + (fg_mask_pixel ? {14'd0, fg_mask_x} : 22'd0);
    wire [21:0] final_sum_y = acc_sum_y + (fg_mask_pixel ? {15'd0, fg_mask_y} : 22'd0);
    wire [7:0]  final_xmin  = (fg_mask_pixel && (fg_mask_x < acc_xmin)) ? fg_mask_x : acc_xmin;
    wire [7:0]  final_xmax  = (fg_mask_pixel && (fg_mask_x > acc_xmax)) ? fg_mask_x : acc_xmax;
    wire [6:0]  final_ymin  = (fg_mask_pixel && (fg_mask_y < acc_ymin)) ? fg_mask_y : acc_ymin;
    wire [6:0]  final_ymax  = (fg_mask_pixel && (fg_mask_y > acc_ymax)) ? fg_mask_y : acc_ymax;

    assign both_valid = f1_valid && f2_valid;

    always @(posedge clk) begin
        if (rst || clear_results) begin
            state        <= S_ACCUM;
            active_frame <= 1'b0;
            acc_count    <= 15'd0;
            acc_xmin     <= MAX_X_COORD;
            acc_xmax     <= 8'd0;
            acc_ymin     <= MAX_Y_COORD;
            acc_ymax     <= 7'd0;
            acc_sum_x    <= 22'd0;
            acc_sum_y    <= 22'd0;

            f1_valid     <= 1'b0;
            f1_fg_count  <= 15'd0;
            f1_xmin      <= 8'd0;
            f1_xmax      <= 8'd0;
            f1_ymin      <= 7'd0;
            f1_ymax      <= 7'd0;
            f1_sum_x     <= 22'd0;
            f1_sum_y     <= 22'd0;
            f1_cx        <= 8'd0;
            f1_cy        <= 7'd0;
            f1_done      <= 1'b0;

            f2_valid     <= 1'b0;
            f2_fg_count  <= 15'd0;
            f2_xmin      <= 8'd0;
            f2_xmax      <= 8'd0;
            f2_ymin      <= 7'd0;
            f2_ymax      <= 7'd0;
            f2_sum_x     <= 22'd0;
            f2_sum_y     <= 22'd0;
            f2_cx        <= 8'd0;
            f2_cy        <= 7'd0;
            f2_done      <= 1'b0;

            div_bit      <= 5'd0;
            rem_x        <= 22'd0;
            rem_y        <= 22'd0;
            quot_x       <= 22'd0;
            quot_y       <= 22'd0;
            num_x        <= 22'd0;
            num_y        <= 22'd0;
            den_cnt      <= 22'd1;
            busy         <= 1'b0;
        end else begin
            f1_done <= 1'b0;
            f2_done <= 1'b0;

            case (state)
                S_ACCUM: begin
                    busy <= fg_mask_valid;
                    if (fg_mask_valid) begin
                        active_frame <= fg_mask_frame_id;

                        if (fg_mask_x == 8'd0 && fg_mask_y == 7'd0) begin
                            if (fg_mask_pixel) begin
                                acc_count <= 15'd1;
                                acc_xmin  <= 8'd0;
                                acc_xmax  <= 8'd0;
                                acc_ymin  <= 7'd0;
                                acc_ymax  <= 7'd0;
                                acc_sum_x <= 22'd0;
                                acc_sum_y <= 22'd0;
                            end else begin
                                acc_count <= 15'd0;
                                acc_xmin  <= MAX_X_COORD;
                                acc_xmax  <= 8'd0;
                                acc_ymin  <= MAX_Y_COORD;
                                acc_ymax  <= 7'd0;
                                acc_sum_x <= 22'd0;
                                acc_sum_y <= 22'd0;
                            end
                        end else if (fg_mask_pixel) begin
                            acc_count <= acc_count + 15'd1;
                            acc_sum_x <= acc_sum_x + {14'd0, fg_mask_x};
                            acc_sum_y <= acc_sum_y + {15'd0, fg_mask_y};
                            if (fg_mask_x < acc_xmin) acc_xmin <= fg_mask_x;
                            if (fg_mask_x > acc_xmax) acc_xmax <= fg_mask_x;
                            if (fg_mask_y < acc_ymin) acc_ymin <= fg_mask_y;
                            if (fg_mask_y > acc_ymax) acc_ymax <= fg_mask_y;
                        end

                        if (is_last_pixel) begin
                            if (!fg_mask_frame_id) begin
                                f1_fg_count <= final_count;
                                f1_sum_x    <= final_sum_x;
                                f1_sum_y    <= final_sum_y;
                                f1_xmin     <= (final_count == 15'd0) ? 8'd0 : final_xmin;
                                f1_xmax     <= (final_count == 15'd0) ? 8'd0 : final_xmax;
                                f1_ymin     <= (final_count == 15'd0) ? 7'd0 : final_ymin;
                                f1_ymax     <= (final_count == 15'd0) ? 7'd0 : final_ymax;
                            end else begin
                                f2_fg_count <= final_count;
                                f2_sum_x    <= final_sum_x;
                                f2_sum_y    <= final_sum_y;
                                f2_xmin     <= (final_count == 15'd0) ? 8'd0 : final_xmin;
                                f2_xmax     <= (final_count == 15'd0) ? 8'd0 : final_xmax;
                                f2_ymin     <= (final_count == 15'd0) ? 7'd0 : final_ymin;
                                f2_ymax     <= (final_count == 15'd0) ? 7'd0 : final_ymax;
                            end

                            num_x   <= final_sum_x;
                            num_y   <= final_sum_y;
                            den_cnt <= {7'd0, final_count};
                            state   <= S_CHECK;
                        end
                    end
                end

                S_CHECK: begin
                    busy <= 1'b1;
                    if (den_cnt < {7'd0, safe_min_area}) begin
                        if (!active_frame) begin
                            f1_valid <= 1'b0;
                            f1_cx    <= 8'd0;
                            f1_cy    <= 7'd0;
                        end else begin
                            f2_valid <= 1'b0;
                            f2_cx    <= 8'd0;
                            f2_cy    <= 7'd0;
                        end
                        state <= S_DONE;
                    end else begin
                        div_bit <= 5'd21;
                        rem_x   <= 22'd0;
                        rem_y   <= 22'd0;
                        quot_x  <= 22'd0;
                        quot_y  <= 22'd0;
                        state   <= S_DIV;
                    end
                end

                S_DIV: begin
                    busy <= 1'b1;
                    if (next_rem_x >= den_cnt) begin
                        rem_x           <= next_rem_x - den_cnt;
                        quot_x[div_bit] <= 1'b1;
                    end else begin
                        rem_x           <= next_rem_x;
                        quot_x[div_bit] <= 1'b0;
                    end

                    if (next_rem_y >= den_cnt) begin
                        rem_y           <= next_rem_y - den_cnt;
                        quot_y[div_bit] <= 1'b1;
                    end else begin
                        rem_y           <= next_rem_y;
                        quot_y[div_bit] <= 1'b0;
                    end

                    if (div_bit == 5'd0) begin
                        if (!active_frame) begin
                            f1_valid <= 1'b1;
                            f1_cx    <= (next_rem_x >= den_cnt) ?
                                        {quot_x[7:1], 1'b1} : {quot_x[7:1], 1'b0};
                            f1_cy    <= (next_rem_y >= den_cnt) ?
                                        {quot_y[6:1], 1'b1} : {quot_y[6:1], 1'b0};
                        end else begin
                            f2_valid <= 1'b1;
                            f2_cx    <= (next_rem_x >= den_cnt) ?
                                        {quot_x[7:1], 1'b1} : {quot_x[7:1], 1'b0};
                            f2_cy    <= (next_rem_y >= den_cnt) ?
                                        {quot_y[6:1], 1'b1} : {quot_y[6:1], 1'b0};
                        end
                        state <= S_DONE;
                    end else begin
                        div_bit <= div_bit - 5'd1;
                    end
                end

                S_DONE: begin
                    busy <= 1'b0;
                    if (!active_frame)
                        f1_done <= 1'b1;
                    else
                        f2_done <= 1'b1;

                    acc_count <= 15'd0;
                    acc_xmin  <= MAX_X_COORD;
                    acc_xmax  <= 8'd0;
                    acc_ymin  <= MAX_Y_COORD;
                    acc_ymax  <= 7'd0;
                    acc_sum_x <= 22'd0;
                    acc_sum_y <= 22'd0;
                    state     <= S_ACCUM;
                end

                default: state <= S_ACCUM;
            endcase
        end
    end

endmodule