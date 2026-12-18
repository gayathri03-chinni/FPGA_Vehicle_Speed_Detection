//==============================================================================
// File: rtl/vga_controller.v
// Description: Standard 640x480 @ 60Hz VGA Timing Generator (25 MHz pixel clock)
//==============================================================================
`timescale 1ns / 1ps

module vga_controller (
    input  wire       clk_25mhz,
    input  wire       rst,
    output reg        hsync,
    output reg        vsync,
    output wire       video_on,
    output reg  [9:0] pixel_x,
    output reg  [9:0] pixel_y
);

    localparam [9:0] H_ACTIVE     = 10'd640;
    localparam [9:0] H_FP         = 10'd16;
    localparam [9:0] H_SYNC       = 10'd96;
    localparam [9:0] H_BP         = 10'd48;
    localparam [9:0] H_TOTAL      = H_ACTIVE + H_FP + H_SYNC + H_BP; // 800
    localparam [9:0] H_SYNC_START = H_ACTIVE + H_FP;                  // 656
    localparam [9:0] H_SYNC_END   = H_ACTIVE + H_FP + H_SYNC;         // 752

    localparam [9:0] V_ACTIVE     = 10'd480;
    localparam [9:0] V_FP         = 10'd10;
    localparam [9:0] V_SYNC       = 10'd2;
    localparam [9:0] V_BP         = 10'd33;
    localparam [9:0] V_TOTAL      = V_ACTIVE + V_FP + V_SYNC + V_BP; // 525
    localparam [9:0] V_SYNC_START = V_ACTIVE + V_FP;                  // 490
    localparam [9:0] V_SYNC_END   = V_ACTIVE + V_FP + V_SYNC;         // 492

    assign video_on = (pixel_x < H_ACTIVE) && (pixel_y < V_ACTIVE);

    always @(posedge clk_25mhz) begin
        if (rst) begin
            pixel_x <= 10'd0;
            pixel_y <= 10'd0;
        end else begin
            if (pixel_x == H_TOTAL - 10'd1) begin
                pixel_x <= 10'd0;
                if (pixel_y == V_TOTAL - 10'd1) begin
                    pixel_y <= 10'd0;
                end else begin
                    pixel_y <= pixel_y + 10'd1;
                end
            end else begin
                pixel_x <= pixel_x + 10'd1;
            end
        end
    end

    always @(posedge clk_25mhz) begin
        if (rst) begin
            hsync <= 1'b1;
            vsync <= 1'b1;
        end else begin
            hsync <= ~((pixel_x >= H_SYNC_START) && (pixel_x < H_SYNC_END));
            vsync <= ~((pixel_y >= V_SYNC_START) && (pixel_y < V_SYNC_END));
        end
    end

endmodule