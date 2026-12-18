//==============================================================================
// File: rtl/image_memory.v
// Description: Artix-7 Block RAM Image Storage for 3 Grayscale Frames
//==============================================================================
`timescale 1ns / 1ps

module image_memory #(
    parameter IMG_BYTES = 19200
)(
    input  wire        clk,
    input  wire        vga_clk,
    // Write Port (from image_packet_rx, 100 MHz)
    input  wire [1:0]  wr_img_id,
    input  wire [14:0] wr_addr,
    input  wire [7:0]  wr_data,
    input  wire        wr_en,
    // Read Port A (to motion_detector, 100 MHz)
    input  wire [14:0] proc_rd_addr,
    output reg  [7:0]  bg_rd_data,
    output reg  [7:0]  f1_rd_data,
    output reg  [7:0]  f2_proc_data,
    // Read Port B (to vga_overlay_renderer, 25 MHz)
    input  wire [14:0] vga_rd_addr,
    output reg  [7:0]  vga_f2_data
);

    (* ram_style = "block" *) reg [7:0] bg_mem [0:IMG_BYTES-1];
    (* ram_style = "block" *) reg [7:0] f1_mem [0:IMG_BYTES-1];
    (* ram_style = "block" *) reg [7:0] f2_mem [0:IMG_BYTES-1];

    wire addr_in_range = (wr_addr < IMG_BYTES);
    wire bg_we         = wr_en && addr_in_range && (wr_img_id == 2'd0);
    wire f1_we         = wr_en && addr_in_range && (wr_img_id == 2'd1);
    wire f2_we         = wr_en && addr_in_range && (wr_img_id == 2'd2);

    always @(posedge clk) begin
        if (bg_we) begin
            bg_mem[wr_addr] <= wr_data;
        end
        bg_rd_data <= bg_mem[proc_rd_addr];
    end

    always @(posedge clk) begin
        if (f1_we) begin
            f1_mem[wr_addr] <= wr_data;
        end
        f1_rd_data <= f1_mem[proc_rd_addr];
    end

    always @(posedge clk) begin
        if (f2_we) begin
            f2_mem[wr_addr] <= wr_data;
        end
        f2_proc_data <= f2_mem[proc_rd_addr];
    end

    always @(posedge vga_clk) begin
        vga_f2_data <= f2_mem[vga_rd_addr];
    end

endmodule