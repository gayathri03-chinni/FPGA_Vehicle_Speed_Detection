//==============================================================================
// File: rtl/vga_overlay_renderer.v
// Description: Final VGA Overlay Renderer (4x Frame 2 + BBox + Centroids + HUD)
//==============================================================================
`timescale 1ns / 1ps

module vga_overlay_renderer (
    input  wire        clk_25mhz,
    input  wire        rst,
    input  wire        hsync_in,
    input  wire        vsync_in,
    input  wire        video_on_in,
    input  wire [9:0]  pixel_x,
    input  wire [9:0]  pixel_y,
    output wire [14:0] vga_rd_addr,
    input  wire [7:0]  vga_f2_data,
    input  wire        f1_valid,
    input  wire [7:0]  f1_cx,
    input  wire [6:0]  f1_cy,
    input  wire        f2_valid,
    input  wire [7:0]  f2_xmin,
    input  wire [7:0]  f2_xmax,
    input  wire [6:0]  f2_ymin,
    input  wire [6:0]  f2_ymax,
    input  wire [7:0]  f2_cx,
    input  wire [6:0]  f2_cy,
    input  wire        result_valid,
    input  wire [3:0]  spd_thousands,
    input  wire [3:0]  spd_hundreds,
    input  wire [3:0]  spd_tens,
    input  wire [3:0]  spd_ones,
    input  wire        overspeed,
    output reg         vga_hs,
    output reg         vga_vs,
    output reg  [3:0]  vga_r,
    output reg  [3:0]  vga_g,
    output reg  [3:0]  vga_b
);

    wire [7:0]  src_x       = pixel_x[9:2];
    wire [6:0]  src_y       = pixel_y[8:2];
    wire [14:0] y_times_160 = ({8'd0, src_y} << 7) + ({8'd0, src_y} << 5);
    assign vga_rd_addr      = video_on_in ? (y_times_160 + {7'd0, src_x}) : 15'd0;

    reg       hsync_d1;
    reg       vsync_d1;
    reg       video_on_d1;
    reg [9:0] px_d1;
    reg [9:0] py_d1;

    always @(posedge clk_25mhz) begin
        if (rst) begin
            hsync_d1    <= 1'b1;
            vsync_d1    <= 1'b1;
            video_on_d1 <= 1'b0;
            px_d1       <= 10'd0;
            py_d1       <= 10'd0;
        end else begin
            hsync_d1    <= hsync_in;
            vsync_d1    <= vsync_in;
            video_on_d1 <= video_on_in;
            px_d1       <= pixel_x;
            py_d1       <= pixel_y;
        end
    end

    // Bounding Box Overlay (2-pixel thick Red border)
    wire [9:0] box_x0 = {f2_xmin, 2'b00};
    wire [9:0] box_x1 = {f2_xmax, 2'b11};
    wire [9:0] box_y0 = {1'b0, f2_ymin, 2'b00};
    wire [9:0] box_y1 = {1'b0, f2_ymax, 2'b11};

    wire in_box_x = (px_d1 >= box_x0) && (px_d1 <= box_x1);
    wire in_box_y = (py_d1 >= box_y0) && (py_d1 <= box_y1);

    wire on_left_edge   = (px_d1 >= box_x0) && (px_d1 <= box_x0 + 10'd1);
    wire on_right_edge  = (px_d1 <= box_x1) && (px_d1 + 10'd1 >= box_x1);
    wire on_top_edge    = (py_d1 >= box_y0) && (py_d1 <= box_y0 + 10'd1);
    wire on_bottom_edge = (py_d1 <= box_y1) && (py_d1 + 10'd1 >= box_y1);

    wire draw_bbox = f2_valid &&
                     ((in_box_y && (on_left_edge || on_right_edge)) ||
                      (in_box_x && (on_top_edge  || on_bottom_edge)));

    // Centroid Crosshairs (Frame 2 = Cyan, Frame 1 = Green)
    wire [9:0] c2_x = {f2_cx, 2'b10};
    wire [9:0] c2_y = {1'b0, f2_cy, 2'b10};
    wire [9:0] dx2  = (px_d1 >= c2_x) ? (px_d1 - c2_x) : (c2_x - px_d1);
    wire [9:0] dy2  = (py_d1 >= c2_y) ? (py_d1 - c2_y) : (c2_y - py_d1);
    wire draw_c2    = f2_valid &&
                      (((dx2 <= 10'd8) && (dy2 <= 10'd1)) ||
                       ((dy2 <= 10'd8) && (dx2 <= 10'd1)));

    wire [9:0] c1_x = {f1_cx, 2'b10};
    wire [9:0] c1_y = {1'b0, f1_cy, 2'b10};
    wire [9:0] dx1  = (px_d1 >= c1_x) ? (px_d1 - c1_x) : (c1_x - px_d1);
    wire [9:0] dy1  = (py_d1 >= c1_y) ? (py_d1 - c1_y) : (c1_y - py_d1);
    wire draw_c1    = f1_valid &&
                      (((dx1 <= 10'd5) && (dy1 <= 10'd1)) ||
                       ((dy1 <= 10'd5) && (dx1 <= 10'd1)));

    // Top HUD Text Banner
    wire in_hud_band = (py_d1 < 10'd24);
    wire in_text_y   = (py_d1 >= 10'd4) && (py_d1 < 10'd20);
    wire [2:0] glyph_row = py_d1[3:1] - 3'd2;

    wire in_left_str  = in_text_y && (px_d1 >= 10'd8)   && (px_d1 < 10'd248);
    wire in_right_str = in_text_y && (px_d1 >= 10'd480) && (px_d1 < 10'd624);

    wire [9:0] left_rel_x  = px_d1 - 10'd8;
    wire [9:0] right_rel_x = px_d1 - 10'd480;

    wire [3:0] left_char_idx  = left_rel_x[7:4];
    wire [3:0] right_char_idx = right_rel_x[7:4];
    wire [2:0] glyph_col      = in_left_str ? left_rel_x[3:1] : right_rel_x[3:1];

    localparam [4:0] CH_SPACE = 5'd10, CH_COLON = 5'd11, CH_DOT = 5'd12,
                     CH_SLASH = 5'd13, CH_DASH  = 5'd14, CH_S   = 5'd15,
                     CH_P     = 5'd16, CH_D     = 5'd17, CH_K   = 5'd18,
                     CH_M     = 5'd19, CH_H     = 5'd20, CH_N   = 5'd21,
                     CH_O     = 5'd22, CH_R     = 5'd23, CH_A   = 5'd24,
                     CH_L     = 5'd25, CH_V     = 5'd26, CH_E   = 5'd27,
                     CH_B     = 5'd28, CH_J     = 5'd29, CH_C   = 5'd30,
                     CH_T     = 5'd31;

    reg [4:0]  sel_char_code;
    wire [7:0] glyph_bits;

    always @(*) begin
        sel_char_code = CH_SPACE;
        if (in_left_str) begin
            case (left_char_idx)
                4'd0:  sel_char_code = CH_S;
                4'd1:  sel_char_code = CH_P;
                4'd2:  sel_char_code = CH_D;
                4'd3:  sel_char_code = CH_COLON;
                4'd4:  sel_char_code = CH_SPACE;
                4'd5:  sel_char_code = !result_valid ? CH_DASH :
                                       (spd_thousands == 4'd0) ? CH_SPACE : {1'b0, spd_thousands};
                4'd6:  sel_char_code = !result_valid ? CH_DASH :
                                       ((spd_thousands == 4'd0) && (spd_hundreds == 4'd0)) ?
                                       CH_SPACE : {1'b0, spd_hundreds};
                4'd7:  sel_char_code = !result_valid ? CH_DASH : {1'b0, spd_tens};
                4'd8:  sel_char_code = CH_DOT;
                4'd9:  sel_char_code = !result_valid ? CH_DASH : {1'b0, spd_ones};
                4'd10: sel_char_code = CH_SPACE;
                4'd11: sel_char_code = CH_K;
                4'd12: sel_char_code = CH_M;
                4'd13: sel_char_code = CH_SLASH;
                4'd14: sel_char_code = CH_H;
                default: sel_char_code = CH_SPACE;
            endcase
        end else if (in_right_str) begin
            if (!result_valid) begin
                case (right_char_idx)
                    4'd0: sel_char_code = CH_N;
                    4'd1: sel_char_code = CH_O;
                    4'd2: sel_char_code = CH_SPACE;
                    4'd3: sel_char_code = CH_O;
                    4'd4: sel_char_code = CH_B;
                    4'd5: sel_char_code = CH_J;
                    4'd6: sel_char_code = CH_E;
                    4'd7: sel_char_code = CH_C;
                    4'd8: sel_char_code = CH_T;
                    default: sel_char_code = CH_SPACE;
                endcase
            end else if (overspeed) begin
                case (right_char_idx)
                    4'd0: sel_char_code = CH_O;
                    4'd1: sel_char_code = CH_V;
                    4'd2: sel_char_code = CH_E;
                    4'd3: sel_char_code = CH_R;
                    4'd4: sel_char_code = CH_S;
                    4'd5: sel_char_code = CH_P;
                    4'd6: sel_char_code = CH_E;
                    4'd7: sel_char_code = CH_E;
                    4'd8: sel_char_code = CH_D;
                    default: sel_char_code = CH_SPACE;
                endcase
            end else begin
                case (right_char_idx)
                    4'd0: sel_char_code = CH_N;
                    4'd1: sel_char_code = CH_O;
                    4'd2: sel_char_code = CH_R;
                    4'd3: sel_char_code = CH_M;
                    4'd4: sel_char_code = CH_A;
                    4'd5: sel_char_code = CH_L;
                    default: sel_char_code = CH_SPACE;
                endcase
            end
        end
    end

    font_rom_8x8 u_font_rom (
        .char_code (sel_char_code),
        .row       (glyph_row),
        .row_pixels(glyph_bits)
    );

    wire glyph_pixel_on = (in_left_str || in_right_str) && glyph_bits[3'd7 - glyph_col];
    wire [3:0] gray4    = vga_f2_data[7:4];

    always @(posedge clk_25mhz) begin
        if (rst) begin
            vga_hs <= 1'b1;
            vga_vs <= 1'b1;
            vga_r  <= 4'h0;
            vga_g  <= 4'h0;
            vga_b  <= 4'h0;
        end else begin
            vga_hs <= hsync_d1;
            vga_vs <= vsync_d1;

            if (!video_on_d1) begin
                vga_r <= 4'h0;
                vga_g <= 4'h0;
                vga_b <= 4'h0;
            end else if (glyph_pixel_on) begin
                if (in_right_str) begin
                    if (!result_valid) begin
                        vga_r <= 4'hF; vga_g <= 4'hA; vga_b <= 4'h0;
                    end else if (overspeed) begin
                        vga_r <= 4'hF; vga_g <= 4'h2; vga_b <= 4'h2;
                    end else begin
                        vga_r <= 4'h2; vga_g <= 4'hF; vga_b <= 4'h2;
                    end
                end else begin
                    vga_r <= 4'hF; vga_g <= 4'hF; vga_b <= 4'hF;
                end
            end else if (in_hud_band) begin
                vga_r <= {1'b0, gray4[3:1]};
                vga_g <= {1'b0, gray4[3:1]};
                vga_b <= {1'b0, gray4[3:1]};
            end else if (draw_c2) begin
                vga_r <= 4'h0; vga_g <= 4'hF; vga_b <= 4'hF;
            end else if (draw_c1) begin
                vga_r <= 4'h0; vga_g <= 4'hF; vga_b <= 4'h0;
            end else if (draw_bbox) begin
                vga_r <= 4'hF; vga_g <= 4'h0; vga_b <= 4'h0;
            end else begin
                vga_r <= gray4;
                vga_g <= gray4;
                vga_b <= gray4;
            end
        end
    end

endmodule