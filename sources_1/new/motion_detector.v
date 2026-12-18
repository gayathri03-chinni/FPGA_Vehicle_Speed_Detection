//==============================================================================
// File: rtl/motion_detector.v
// Description: Pipelined Background Subtraction, Thresholding & Foreground Mask
//==============================================================================
`timescale 1ns / 1ps

module motion_detector #(
    parameter IMG_W             = 160,
    parameter IMG_H             = 120,
    parameter IMG_BYTES         = 19200,
    parameter DEFAULT_THRESH    = 8'd25,
    parameter DEFAULT_MIN_PIX   = 12'd20
)(
    input  wire        clk,
    input  wire        rst,
    input  wire        start,
    input  wire        use_default_cfg,
    input  wire [7:0]  cfg_thresh,
    input  wire [11:0] cfg_min_pixels,
    output reg  [14:0] proc_rd_addr,
    input  wire [7:0]  bg_rd_data,
    input  wire [7:0]  f1_rd_data,
    input  wire [7:0]  f2_rd_data,
    output reg         fg_mask_valid,
    output reg         fg_mask_frame_id,
    output reg  [7:0]  fg_mask_x,
    output reg  [6:0]  fg_mask_y,
    output reg         fg_mask_pixel,
    output reg         f1_valid,
    output reg  [14:0] f1_fg_count,
    output reg  [7:0]  f1_xmin,
    output reg  [7:0]  f1_xmax,
    output reg  [6:0]  f1_ymin,
    output reg  [6:0]  f1_ymax,
    output reg  [7:0]  f1_cx,
    output reg  [6:0]  f1_cy,
    output reg         f2_valid,
    output reg  [14:0] f2_fg_count,
    output reg  [7:0]  f2_xmin,
    output reg  [7:0]  f2_xmax,
    output reg  [6:0]  f2_ymin,
    output reg  [6:0]  f2_ymax,
    output reg  [7:0]  f2_cx,
    output reg  [6:0]  f2_cy,
    output wire        motion_valid,
    output reg         busy,
    output reg         proc_done
);

    localparam [3:0] M_IDLE     = 4'd0,
                     M_PRIME_F1 = 4'd1,
                     M_SCAN_F1  = 4'd2,
                     M_DIV_F1   = 4'd3,
                     M_PRIME_F2 = 4'd4,
                     M_SCAN_F2  = 4'd5,
                     M_DIV_F2   = 4'd6,
                     M_DONE     = 4'd7;

    reg [3:0]  state;
    reg [7:0]  active_thresh;
    reg [11:0] active_min_px;

    reg [7:0]  iss_x;
    reg [6:0]  iss_y;
    reg [7:0]  dat_x;
    reg [6:0]  dat_y;
    reg        dat_last;

    // 1-Cycle Pipeline Stage (breaks BRAM -> Subtract -> Accumulator critical path)
    reg        pipe_valid;
    reg        pipe_px_is_fg;
    reg [7:0]  pipe_x;
    reg [6:0]  pipe_y;
    reg        pipe_last;

    reg [14:0] fg_count;
    reg [22:0] sum_x;
    reg [21:0] sum_y;
    reg [7:0]  box_xmin;
    reg [7:0]  box_xmax;
    reg [6:0]  box_ymin;
    reg [6:0]  box_ymax;

    reg [4:0]  div_bit;
    reg [23:0] div_rem_x, div_rem_y;
    reg [23:0] div_quot_x, div_quot_y;
    reg [23:0] div_num_x, div_num_y;
    reg [23:0] div_den;

    wire [23:0] next_rem_x = {div_rem_x[22:0], div_num_x[div_bit]};
    wire [23:0] next_rem_y = {div_rem_y[22:0], div_num_y[div_bit]};

    wire [7:0] cur_pixel = (state == M_SCAN_F1) ? f1_rd_data : f2_rd_data;
    wire [7:0] abs_diff  = (cur_pixel >= bg_rd_data) ?
                           (cur_pixel - bg_rd_data) :
                           (bg_rd_data - cur_pixel);
    wire       px_is_fg  = (abs_diff > active_thresh);

    assign motion_valid = f1_valid && f2_valid;

    always @(posedge clk) begin
        if (rst) begin
            state            <= M_IDLE;
            active_thresh    <= DEFAULT_THRESH;
            active_min_px    <= DEFAULT_MIN_PIX;
            proc_rd_addr     <= 15'd0;
            iss_x            <= 8'd0;
            iss_y            <= 7'd0;
            dat_x            <= 8'd0;
            dat_y            <= 7'd0;
            dat_last         <= 1'b0;
            pipe_valid       <= 1'b0;
            pipe_px_is_fg    <= 1'b0;
            pipe_x           <= 8'd0;
            pipe_y           <= 7'd0;
            pipe_last        <= 1'b0;
            fg_mask_valid    <= 1'b0;
            fg_mask_frame_id <= 1'b0;
            fg_mask_x        <= 8'd0;
            fg_mask_y        <= 7'd0;
            fg_mask_pixel    <= 1'b0;
            fg_count         <= 15'd0;
            sum_x            <= 23'd0;
            sum_y            <= 22'd0;
            box_xmin         <= 8'd159;
            box_xmax         <= 8'd0;
            box_ymin         <= 7'd119;
            box_ymax         <= 7'd0;
            f1_valid         <= 1'b0;
            f1_fg_count      <= 15'd0;
            f1_xmin          <= 8'd0;
            f1_xmax          <= 8'd0;
            f1_ymin          <= 7'd0;
            f1_ymax          <= 7'd0;
            f1_cx            <= 8'd0;
            f1_cy            <= 7'd0;
            f2_valid         <= 1'b0;
            f2_fg_count      <= 15'd0;
            f2_xmin          <= 8'd0;
            f2_xmax          <= 8'd0;
            f2_ymin          <= 7'd0;
            f2_ymax          <= 7'd0;
            f2_cx            <= 8'd0;
            f2_cy            <= 7'd0;
            div_bit          <= 5'd0;
            div_rem_x        <= 24'd0;
            div_rem_y        <= 24'd0;
            div_quot_x       <= 24'd0;
            div_quot_y       <= 24'd0;
            div_num_x        <= 24'd0;
            div_num_y        <= 24'd0;
            div_den          <= 24'd1;
            busy             <= 1'b0;
            proc_done        <= 1'b0;
        end else begin
            fg_mask_valid <= 1'b0;
            proc_done     <= 1'b0;

            case (state)
                M_IDLE: begin
                    busy       <= 1'b0;
                    pipe_valid <= 1'b0;
                    if (start) begin
                        busy          <= 1'b1;
                        active_thresh <= use_default_cfg ? DEFAULT_THRESH  : cfg_thresh;
                        active_min_px <= use_default_cfg ? DEFAULT_MIN_PIX : cfg_min_pixels;
                        f1_valid      <= 1'b0;
                        f2_valid      <= 1'b0;
                        proc_rd_addr  <= 15'd0;
                        iss_x         <= 8'd0;
                        iss_y         <= 7'd0;
                        state         <= M_PRIME_F1;
                    end
                end

                M_PRIME_F1: begin
                    fg_count      <= 15'd0;
                    sum_x         <= 23'd0;
                    sum_y         <= 22'd0;
                    box_xmin      <= IMG_W - 8'd1;
                    box_xmax      <= 8'd0;
                    box_ymin      <= IMG_H - 7'd1;
                    box_ymax      <= 7'd0;
                    dat_x         <= 8'd0;
                    dat_y         <= 7'd0;
                    dat_last      <= 1'b0;
                    pipe_valid    <= 1'b0;
                    pipe_px_is_fg <= 1'b0;
                    pipe_last     <= 1'b0;
                    proc_rd_addr  <= 15'd1;
                    iss_x         <= 8'd1;
                    iss_y         <= 7'd0;
                    state         <= M_SCAN_F1;
                end

                M_SCAN_F1: begin
                    // Stage 1: Register BRAM comparison & coordinates
                    pipe_valid    <= !pipe_last;
                    pipe_px_is_fg <= px_is_fg;
                    pipe_x        <= dat_x;
                    pipe_y        <= dat_y;
                    pipe_last     <= dat_last;

                    // Stage 2: Accumulate registered pixel result
                    if (pipe_valid) begin
                        fg_mask_valid    <= 1'b1;
                        fg_mask_frame_id <= 1'b0;
                        fg_mask_x        <= pipe_x;
                        fg_mask_y        <= pipe_y;
                        fg_mask_pixel    <= pipe_px_is_fg;

                        if (pipe_px_is_fg) begin
                            fg_count <= fg_count + 15'd1;
                            sum_x    <= sum_x + {15'd0, pipe_x};
                            sum_y    <= sum_y + {15'd0, pipe_y};
                            if (pipe_x < box_xmin) box_xmin <= pipe_x;
                            if (pipe_x > box_xmax) box_xmax <= pipe_x;
                            if (pipe_y < box_ymin) box_ymin <= pipe_y;
                            if (pipe_y > box_ymax) box_ymax <= pipe_y;
                        end
                    end

                    if (proc_rd_addr < IMG_BYTES - 1) begin
                        proc_rd_addr <= proc_rd_addr + 15'd1;
                        if (iss_x == IMG_W - 8'd1) begin
                            iss_x <= 8'd0;
                            iss_y <= iss_y + 7'd1;
                        end else begin
                            iss_x <= iss_x + 8'd1;
                        end
                    end

                    dat_x    <= iss_x;
                    dat_y    <= iss_y;
                    dat_last <= (proc_rd_addr == IMG_BYTES - 1);

                    if (pipe_valid && pipe_last) begin
                        pipe_valid  <= 1'b0;
                        pipe_last   <= 1'b0;
                        div_bit     <= 5'd23;
                        div_rem_x   <= 24'd0;
                        div_rem_y   <= 24'd0;
                        div_quot_x  <= 24'd0;
                        div_quot_y  <= 24'd0;
                        div_num_x   <= {1'b0, sum_x + (pipe_px_is_fg ? {15'd0, pipe_x} : 23'd0)};
                        div_num_y   <= {2'd0, sum_y + (pipe_px_is_fg ? {15'd0, pipe_y} : 22'd0)};
                        div_den     <= {9'd0, fg_count + (pipe_px_is_fg ? 15'd1 : 15'd0)};
                        f1_fg_count <= fg_count + (pipe_px_is_fg ? 15'd1 : 15'd0);
                        f1_xmin     <= (pipe_px_is_fg && (pipe_x < box_xmin)) ? pipe_x : box_xmin;
                        f1_xmax     <= (pipe_px_is_fg && (pipe_x > box_xmax)) ? pipe_x : box_xmax;
                        f1_ymin     <= (pipe_px_is_fg && (pipe_y < box_ymin)) ? pipe_y : box_ymin;
                        f1_ymax     <= (pipe_px_is_fg && (pipe_y > box_ymax)) ? pipe_y : box_ymax;
                        state       <= M_DIV_F1;
                    end
                end

                M_DIV_F1: begin
                    if (f1_fg_count < {3'd0, active_min_px}) begin
                        f1_valid     <= 1'b0;
                        f1_cx        <= 8'd0;
                        f1_cy        <= 7'd0;
                        proc_rd_addr <= 15'd0;
                        iss_x        <= 8'd0;
                        iss_y        <= 7'd0;
                        state        <= M_PRIME_F2;
                    end else begin
                        if (next_rem_x >= div_den) begin
                            div_rem_x           <= next_rem_x - div_den;
                            div_quot_x[div_bit] <= 1'b1;
                        end else begin
                            div_rem_x           <= next_rem_x;
                            div_quot_x[div_bit] <= 1'b0;
                        end

                        if (next_rem_y >= div_den) begin
                            div_rem_y           <= next_rem_y - div_den;
                            div_quot_y[div_bit] <= 1'b1;
                        end else begin
                            div_rem_y           <= next_rem_y;
                            div_quot_y[div_bit] <= 1'b0;
                        end

                        if (div_bit == 5'd0) begin
                            f1_valid     <= 1'b1;
                            f1_cx        <= (next_rem_x >= div_den) ?
                                            {div_quot_x[7:1], 1'b1} : {div_quot_x[7:1], 1'b0};
                            f1_cy        <= (next_rem_y >= div_den) ?
                                            {div_quot_y[6:1], 1'b1} : {div_quot_y[6:1], 1'b0};
                            proc_rd_addr <= 15'd0;
                            iss_x        <= 8'd0;
                            iss_y        <= 7'd0;
                            state        <= M_PRIME_F2;
                        end else begin
                            div_bit <= div_bit - 5'd1;
                        end
                    end
                end

                M_PRIME_F2: begin
                    fg_count      <= 15'd0;
                    sum_x         <= 23'd0;
                    sum_y         <= 22'd0;
                    box_xmin      <= IMG_W - 8'd1;
                    box_xmax      <= 8'd0;
                    box_ymin      <= IMG_H - 7'd1;
                    box_ymax      <= 7'd0;
                    dat_x         <= 8'd0;
                    dat_y         <= 7'd0;
                    dat_last      <= 1'b0;
                    pipe_valid    <= 1'b0;
                    pipe_px_is_fg <= 1'b0;
                    pipe_last     <= 1'b0;
                    proc_rd_addr  <= 15'd1;
                    iss_x         <= 8'd1;
                    iss_y         <= 7'd0;
                    state         <= M_SCAN_F2;
                end

                M_SCAN_F2: begin
                    // Stage 1: Register BRAM comparison & coordinates
                    pipe_valid    <= !pipe_last;
                    pipe_px_is_fg <= px_is_fg;
                    pipe_x        <= dat_x;
                    pipe_y        <= dat_y;
                    pipe_last     <= dat_last;

                    // Stage 2: Accumulate registered pixel result
                    if (pipe_valid) begin
                        fg_mask_valid    <= 1'b1;
                        fg_mask_frame_id <= 1'b1;
                        fg_mask_x        <= pipe_x;
                        fg_mask_y        <= pipe_y;
                        fg_mask_pixel    <= pipe_px_is_fg;

                        if (pipe_px_is_fg) begin
                            fg_count <= fg_count + 15'd1;
                            sum_x    <= sum_x + {15'd0, pipe_x};
                            sum_y    <= sum_y + {15'd0, pipe_y};
                            if (pipe_x < box_xmin) box_xmin <= pipe_x;
                            if (pipe_x > box_xmax) box_xmax <= pipe_x;
                            if (pipe_y < box_ymin) box_ymin <= pipe_y;
                            if (pipe_y > box_ymax) box_ymax <= pipe_y;
                        end
                    end

                    if (proc_rd_addr < IMG_BYTES - 1) begin
                        proc_rd_addr <= proc_rd_addr + 15'd1;
                        if (iss_x == IMG_W - 8'd1) begin
                            iss_x <= 8'd0;
                            iss_y <= iss_y + 7'd1;
                        end else begin
                            iss_x <= iss_x + 8'd1;
                        end
                    end

                    dat_x    <= iss_x;
                    dat_y    <= iss_y;
                    dat_last <= (proc_rd_addr == IMG_BYTES - 1);

                    if (pipe_valid && pipe_last) begin
                        pipe_valid  <= 1'b0;
                        pipe_last   <= 1'b0;
                        div_bit     <= 5'd23;
                        div_rem_x   <= 24'd0;
                        div_rem_y   <= 24'd0;
                        div_quot_x  <= 24'd0;
                        div_quot_y  <= 24'd0;
                        div_num_x   <= {1'b0, sum_x + (pipe_px_is_fg ? {15'd0, pipe_x} : 23'd0)};
                        div_num_y   <= {2'd0, sum_y + (pipe_px_is_fg ? {15'd0, pipe_y} : 22'd0)};
                        div_den     <= {9'd0, fg_count + (pipe_px_is_fg ? 15'd1 : 15'd0)};
                        f2_fg_count <= fg_count + (pipe_px_is_fg ? 15'd1 : 15'd0);
                        f2_xmin     <= (pipe_px_is_fg && (pipe_x < box_xmin)) ? pipe_x : box_xmin;
                        f2_xmax     <= (pipe_px_is_fg && (pipe_x > box_xmax)) ? pipe_x : box_xmax;
                        f2_ymin     <= (pipe_px_is_fg && (pipe_y < box_ymin)) ? pipe_y : box_ymin;
                        f2_ymax     <= (pipe_px_is_fg && (pipe_y > box_ymax)) ? pipe_y : box_ymax;
                        state       <= M_DIV_F2;
                    end
                end

                M_DIV_F2: begin
                    if (f2_fg_count < {3'd0, active_min_px}) begin
                        f2_valid <= 1'b0;
                        f2_cx    <= 8'd0;
                        f2_cy    <= 7'd0;
                        state    <= M_DONE;
                    end else begin
                        if (next_rem_x >= div_den) begin
                            div_rem_x           <= next_rem_x - div_den;
                            div_quot_x[div_bit] <= 1'b1;
                        end else begin
                            div_rem_x           <= next_rem_x;
                            div_quot_x[div_bit] <= 1'b0;
                        end

                        if (next_rem_y >= div_den) begin
                            div_rem_y           <= next_rem_y - div_den;
                            div_quot_y[div_bit] <= 1'b1;
                        end else begin
                            div_rem_y           <= next_rem_y;
                            div_quot_y[div_bit] <= 1'b0;
                        end

                        if (div_bit == 5'd0) begin
                            f2_valid <= 1'b1;
                            f2_cx    <= (next_rem_x >= div_den) ?
                                        {div_quot_x[7:1], 1'b1} : {div_quot_x[7:1], 1'b0};
                            f2_cy    <= (next_rem_y >= div_den) ?
                                        {div_quot_y[6:1], 1'b1} : {div_quot_y[6:1], 1'b0};
                            state    <= M_DONE;
                        end else begin
                            div_bit <= div_bit - 5'd1;
                        end
                    end
                end

                M_DONE: begin
                    busy      <= 1'b0;
                    proc_done <= 1'b1;
                    state     <= M_IDLE;
                end

                default: state <= M_IDLE;
            endcase
        end
    end

endmodule