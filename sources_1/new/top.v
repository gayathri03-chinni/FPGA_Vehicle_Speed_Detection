//==============================================================================
// File: rtl/top.v
// Description: Complete Top-Level Module for
//              "FPGA-Based Image Motion Detection and Speed Estimation System"
//              Target Board : Digilent Nexys 4 DDR (XC7A100T-1CSG324C)
//==============================================================================
`timescale 1ns / 1ps

module top #(
    parameter integer CLK_FREQ            = 100_000_000,
    parameter integer BAUD_RATE           = 115_200,
    parameter integer IMG_W               = 160,
    parameter integer IMG_H               = 120,
    parameter integer IMG_BYTES           = 19200,
    parameter [7:0]   DEFAULT_THRESH      = 8'd12,
    parameter [11:0]  DEFAULT_MIN_PIX     = 12'd4,
    parameter [15:0]  OVERSPEED_LIMIT_X10 = 16'd400  // 40.0 km/h
)(
    input  wire        clk_100mhz,
    input  wire        btn_cpu_resetn,
    input  wire        btn_center,
    input  wire        uart_rxd,
    input  wire [15:0] sw,
    output wire [15:0] led,
    output wire [7:0]  an,
    output wire [6:0]  seg,
    output wire        dp,
    output wire [3:0]  vga_r,
    output wire [3:0]  vga_g,
    output wire [3:0]  vga_b,
    output wire        vga_hs,
    output wire        vga_vs
);

    // 1. Reset Synchronization & Clocking Wizard (100 MHz -> 25.000 MHz)
    reg rst_100_s0;
    reg rst_100_s1;
    always @(posedge clk_100mhz) begin
        rst_100_s0 <= ~btn_cpu_resetn;
        rst_100_s1 <= rst_100_s0;
    end
    wire rst_100 = rst_100_s1;

    wire clk_25mhz;
    wire clk_locked;

    clk_wiz_0 u_clk_wiz (
        .clk_in1 (clk_100mhz),
        .reset   (rst_100),
        .clk_out1(clk_25mhz),
        .locked  (clk_locked)
    );

    reg rst_25_s0;
    reg rst_25_s1;
    always @(posedge clk_25mhz or negedge clk_locked) begin
        if (!clk_locked) begin
            rst_25_s0 <= 1'b1;
            rst_25_s1 <= 1'b1;
        end else begin
            rst_25_s0 <= rst_100;
            rst_25_s1 <= rst_25_s0;
        end
    end
    wire rst_25 = rst_25_s1;

    // 2. BTNC Synchronizer & Rising-Edge Detector
    reg btnc_s0;
    reg btnc_s1;
    reg btnc_d1;
    always @(posedge clk_100mhz) begin
        if (rst_100) begin
            btnc_s0 <= 1'b0;
            btnc_s1 <= 1'b0;
            btnc_d1 <= 1'b0;
        end else begin
            btnc_s0 <= btn_center;
            btnc_s1 <= btnc_s0;
            btnc_d1 <= btnc_s1;
        end
    end
    wire btnc_pulse = btnc_s1 && ~btnc_d1;

    // 3. UART Receiver, Packet Parser & 3-Frame BRAMs
    wire [7:0]  rx_byte;
    wire        rx_valid;
    wire        frame_err;

    wire [1:0]  wr_img_id;
    wire [14:0] wr_addr;
    wire [7:0]  wr_data;
    wire        wr_en;
    wire [15:0] elapsed_time_ms;
    wire [15:0] um_per_px;
    wire [2:0]  frame_rx_done;
    wire        pkt_done_pulse;
    wire        pkt_error;
    wire        pkt_active;

    uart_rx #(
        .CLK_FREQ (CLK_FREQ),
        .BAUD_RATE(BAUD_RATE)
    ) u_uart_rx (
        .clk      (clk_100mhz),
        .rst      (rst_100),
        .rx_serial(uart_rxd),
        .rx_byte  (rx_byte),
        .rx_valid (rx_valid),
        .frame_err(frame_err)
    );

    image_packet_rx #(
        .IMG_BYTES(IMG_BYTES)
    ) u_image_packet_rx (
        .clk            (clk_100mhz),
        .rst            (rst_100),
        .rx_byte        (rx_byte),
        .rx_valid       (rx_valid),
        .uart_frame_err (frame_err),
        .wr_img_id      (wr_img_id),
        .wr_addr        (wr_addr),
        .wr_data        (wr_data),
        .wr_en          (wr_en),
        .elapsed_time_ms(elapsed_time_ms),
        .um_per_px      (um_per_px),
        .frame_rx_done  (frame_rx_done),
        .pkt_done_pulse (pkt_done_pulse),
        .pkt_error      (pkt_error),
        .pkt_active     (pkt_active)
    );

    wire [14:0] proc_rd_addr;
    wire [7:0]  bg_rd_data;
    wire [7:0]  f1_rd_data;
    wire [7:0]  f2_proc_data;
    wire [14:0] vga_rd_addr;
    wire [7:0]  vga_f2_data;

    image_memory #(
        .IMG_BYTES(IMG_BYTES)
    ) u_image_memory (
        .clk         (clk_100mhz),
        .vga_clk     (clk_25mhz),
        .wr_img_id   (wr_img_id),
        .wr_addr     (wr_addr),
        .wr_data     (wr_data),
        .wr_en       (wr_en),
        .proc_rd_addr(proc_rd_addr),
        .bg_rd_data  (bg_rd_data),
        .f1_rd_data  (f1_rd_data),
        .f2_proc_data(f2_proc_data),
        .vga_rd_addr (vga_rd_addr),
        .vga_f2_data (vga_f2_data)
    );

    // 4. Master Control FSM
    localparam [2:0] T_WAIT_FRAMES = 3'd0,
                     T_START_PROC  = 3'd1,
                     T_WAIT_PROC   = 3'd2,
                     T_START_SPEED = 3'd3,
                     T_WAIT_SPEED  = 3'd4,
                     T_READY       = 3'd5;

    reg [2:0] t_state;
    reg       proc_start;
    reg       feat_clear;
    reg       speed_start;

    wire      proc_done;
    wire      ext_busy;
    wire      calc_done;

    always @(posedge clk_100mhz) begin
        if (rst_100) begin
            t_state     <= T_WAIT_FRAMES;
            proc_start  <= 1'b0;
            feat_clear  <= 1'b0;
            speed_start <= 1'b0;
        end else begin
            proc_start  <= 1'b0;
            feat_clear  <= 1'b0;
            speed_start <= 1'b0;

            case (t_state)
                T_WAIT_FRAMES: begin
                    if ((frame_rx_done == 3'b111) && pkt_done_pulse) begin
                        feat_clear <= 1'b1;
                        t_state    <= T_START_PROC;
                    end
                end

                T_START_PROC: begin
                    proc_start <= 1'b1;
                    t_state    <= T_WAIT_PROC;
                end

                T_WAIT_PROC: begin
                    if (proc_done && !ext_busy) begin
                        t_state <= T_START_SPEED;
                    end
                end

                T_START_SPEED: begin
                    speed_start <= 1'b1;
                    t_state     <= T_WAIT_SPEED;
                end

                T_WAIT_SPEED: begin
                    if (calc_done) begin
                        t_state <= T_READY;
                    end
                end

                T_READY: begin
                    if (((frame_rx_done == 3'b111) && pkt_done_pulse) ||
                        ((frame_rx_done == 3'b111) && btnc_pulse)) begin
                        feat_clear <= 1'b1;
                        t_state    <= T_START_PROC;
                    end else if (frame_rx_done != 3'b111) begin
                        t_state <= T_WAIT_FRAMES;
                    end
                end

                default: t_state <= T_WAIT_FRAMES;
            endcase
        end
    end

    // 5. Motion Detector & Object Feature Extractor
    wire        use_default_cfg = ~sw[15];
    wire [7:0]  cfg_thresh      = sw[7:0];
    wire [11:0] cfg_min_pixels  = {5'd0, sw[14:8]};

    wire        fg_mask_valid;
    wire        fg_mask_frame_id;
    wire [7:0]  fg_mask_x;
    wire [6:0]  fg_mask_y;
    wire        fg_mask_pixel;

    motion_detector #(
        .IMG_W          (IMG_W),
        .IMG_H          (IMG_H),
        .IMG_BYTES      (IMG_BYTES),
        .DEFAULT_THRESH (DEFAULT_THRESH),
        .DEFAULT_MIN_PIX(DEFAULT_MIN_PIX)
    ) u_motion_detector (
        .clk             (clk_100mhz),
        .rst             (rst_100),
        .start           (proc_start),
        .use_default_cfg (use_default_cfg),
        .cfg_thresh      (cfg_thresh),
        .cfg_min_pixels  (cfg_min_pixels),
        .proc_rd_addr    (proc_rd_addr),
        .bg_rd_data      (bg_rd_data),
        .f1_rd_data      (f1_rd_data),
        .f2_rd_data      (f2_proc_data),
        .fg_mask_valid   (fg_mask_valid),
        .fg_mask_frame_id(fg_mask_frame_id),
        .fg_mask_x       (fg_mask_x),
        .fg_mask_y       (fg_mask_y),
        .fg_mask_pixel   (fg_mask_pixel),
        .f1_valid        (),
        .f1_fg_count     (),
        .f1_xmin         (),
        .f1_xmax         (),
        .f1_ymin         (),
        .f1_ymax         (),
        .f1_cx           (),
        .f1_cy           (),
        .f2_valid        (),
        .f2_fg_count     (),
        .f2_xmin         (),
        .f2_xmax         (),
        .f2_ymin         (),
        .f2_ymax         (),
        .f2_cx           (),
        .f2_cy           (),
        .motion_valid    (),
        .busy            (),
        .proc_done       (proc_done)
    );

    wire        f1_valid;
    wire [7:0]  f1_cx;
    wire [6:0]  f1_cy;

    wire        f2_valid;
    wire [7:0]  f2_xmin;
    wire [7:0]  f2_xmax;
    wire [6:0]  f2_ymin;
    wire [6:0]  f2_ymax;
    wire [7:0]  f2_cx;
    wire [6:0]  f2_cy;
    wire        both_valid;

    object_feature_extractor #(
        .IMG_W           (IMG_W),
        .IMG_H           (IMG_H),
        .DEFAULT_MIN_AREA(DEFAULT_MIN_PIX)
    ) u_object_feature_ext (
        .clk             (clk_100mhz),
        .rst             (rst_100),
        .clear_results   (feat_clear),
        .use_default_area(use_default_cfg),
        .cfg_min_area    (cfg_min_pixels),
        .fg_mask_valid   (fg_mask_valid),
        .fg_mask_frame_id(fg_mask_frame_id),
        .fg_mask_x       (fg_mask_x),
        .fg_mask_y       (fg_mask_y),
        .fg_mask_pixel   (fg_mask_pixel),
        .f1_valid        (f1_valid),
        .f1_fg_count     (),
        .f1_xmin         (),
        .f1_xmax         (),
        .f1_ymin         (),
        .f1_ymax         (),
        .f1_sum_x        (),
        .f1_sum_y        (),
        .f1_cx           (f1_cx),
        .f1_cy           (f1_cy),
        .f1_done         (),
        .f2_valid        (f2_valid),
        .f2_fg_count     (),
        .f2_xmin         (f2_xmin),
        .f2_xmax         (f2_xmax),
        .f2_ymin         (f2_ymin),
        .f2_ymax         (f2_ymax),
        .f2_sum_x        (),
        .f2_sum_y        (),
        .f2_cx           (f2_cx),
        .f2_cy           (f2_cy),
        .f2_done         (),
        .both_valid      (both_valid),
        .busy            (ext_busy)
    );

    // 6. Physical Speed Calculator & Strict > 40.0 km/h Overspeed Alert
    wire [7:0]  delta_x;
    wire [15:0] speed_kmh_x10;
    wire        overspeed;
    wire        result_valid;
    wire        zero_dt_error;

    speed_calculator #(
        .OVERSPEED_LIMIT_X10(OVERSPEED_LIMIT_X10)
    ) u_speed_calculator (
        .clk            (clk_100mhz),
        .rst            (rst_100),
        .start          (speed_start),
        .valid_objects  (both_valid),
        .f1_cx          (f1_cx),
        .f1_cy          (f1_cy),
        .f2_cx          (f2_cx),
        .f2_cy          (f2_cy),
        .elapsed_time_ms(elapsed_time_ms),
        .um_per_px      (um_per_px),
        .delta_x        (delta_x),
        .speed_kmh_x10  (speed_kmh_x10),
        .overspeed      (overspeed),
        .result_valid   (result_valid),
        .zero_dt_error  (zero_dt_error),
        .calc_done      (calc_done)
    );

    // 7. Binary-to-BCD & 8-Digit 7-Segment Display (100 MHz Domain)
    wire [3:0] bcd_thousands;
    wire [3:0] bcd_hundreds;
    wire [3:0] bcd_tens;
    wire [3:0] bcd_ones;

    bin_to_bcd16 u_bin_to_bcd16 (
        .clk          (clk_100mhz),
        .rst          (rst_100),
        .bin_in       (speed_kmh_x10),
        .bcd_thousands(bcd_thousands),
        .bcd_hundreds (bcd_hundreds),
        .bcd_tens     (bcd_tens),
        .bcd_ones     (bcd_ones)
    );

    seven_seg_mux u_seven_seg_mux (
        .clk          (clk_100mhz),
        .rst          (rst_100),
        .result_valid (result_valid),
        .bcd_thousands(bcd_thousands),
        .bcd_hundreds (bcd_hundreds),
        .bcd_tens     (bcd_tens),
        .bcd_ones     (bcd_ones),
        .an           (an),
        .seg          (seg),
        .dp           (dp)
    );

    // 8. Two-Stage CDC Synchronizer (100 MHz Results -> 25 MHz VGA Overlay)
    wire [79:0] overlay_bus_100 = {
        f1_valid, f1_cx, f1_cy,
        f2_valid, f2_xmin, f2_xmax, f2_ymin, f2_ymax, f2_cx, f2_cy,
        result_valid,
        bcd_thousands, bcd_hundreds, bcd_tens, bcd_ones,
        overspeed
    };

    reg [79:0] overlay_sync_0;
    reg [79:0] overlay_sync_1;

    always @(posedge clk_25mhz) begin
        if (rst_25) begin
            overlay_sync_0 <= 80'd0;
            overlay_sync_1 <= 80'd0;
        end else begin
            overlay_sync_0 <= overlay_bus_100;
            overlay_sync_1 <= overlay_sync_0;
        end
    end

    wire        vga_f1_valid     = overlay_sync_1[79];
    wire [7:0]  vga_f1_cx        = overlay_sync_1[78:71];
    wire [6:0]  vga_f1_cy        = overlay_sync_1[70:64];
    wire        vga_f2_valid     = overlay_sync_1[63];
    wire [7:0]  vga_f2_xmin      = overlay_sync_1[62:55];
    wire [7:0]  vga_f2_xmax      = overlay_sync_1[54:47];
    wire [6:0]  vga_f2_ymin      = overlay_sync_1[46:40];
    wire [6:0]  vga_f2_ymax      = overlay_sync_1[39:33];
    wire [7:0]  vga_f2_cx        = overlay_sync_1[32:25];
    wire [6:0]  vga_f2_cy        = overlay_sync_1[24:18];
    wire        vga_result_valid = overlay_sync_1[17];
    wire [3:0]  vga_spd_thou     = overlay_sync_1[16:13];
    wire [3:0]  vga_spd_hund     = overlay_sync_1[12:9];
    wire [3:0]  vga_spd_tens     = overlay_sync_1[8:5];
    wire [3:0]  vga_spd_ones     = overlay_sync_1[4:1];
    wire        vga_overspeed    = overlay_sync_1[0];

    // 9. VGA Timing Controller & Overlay Renderer (25 MHz)
    wire        hsync_raw;
    wire        vsync_raw;
    wire        video_on_raw;
    wire [9:0] pixel_x;
    wire [9:0] pixel_y;

    vga_controller u_vga_controller (
        .clk_25mhz(clk_25mhz),
        .rst      (rst_25),
        .hsync    (hsync_raw),
        .vsync    (vsync_raw),
        .video_on (video_on_raw),
        .pixel_x  (pixel_x),
        .pixel_y  (pixel_y)
    );

    vga_overlay_renderer u_vga_overlay_renderer (
        .clk_25mhz    (clk_25mhz),
        .rst          (rst_25),
        .hsync_in     (hsync_raw),
        .vsync_in     (vsync_raw),
        .video_on_in  (video_on_raw),
        .pixel_x      (pixel_x),
        .pixel_y      (pixel_y),
        .vga_rd_addr  (vga_rd_addr),
        .vga_f2_data  (vga_f2_data),
        .f1_valid     (vga_f1_valid),
        .f1_cx        (vga_f1_cx),
        .f1_cy        (vga_f1_cy),
        .f2_valid     (vga_f2_valid),
        .f2_xmin      (vga_f2_xmin),
        .f2_xmax      (vga_f2_xmax),
        .f2_ymin      (vga_f2_ymin),
        .f2_ymax      (vga_f2_ymax),
        .f2_cx        (vga_f2_cx),
        .f2_cy        (vga_f2_cy),
        .result_valid (vga_result_valid),
        .spd_thousands(vga_spd_thou),
        .spd_hundreds (vga_spd_hund),
        .spd_tens     (vga_spd_tens),
        .spd_ones     (vga_spd_ones),
        .overspeed    (vga_overspeed),
        .vga_hs       (vga_hs),
        .vga_vs       (vga_vs),
        .vga_r        (vga_r),
        .vga_g        (vga_g),
        .vga_b        (vga_b)
    );

    // 10. Onboard LED Status & Overspeed Alert Outputs
    assign led[0]     = overspeed;
    assign led[1]     = (t_state == T_READY) && ~result_valid;
    assign led[2]     = pkt_error;
    assign led[3]     = pkt_active;
    assign led[11:4]  = delta_x;
    assign led[12]    = clk_locked;
    assign led[15:13] = frame_rx_done;

endmodule