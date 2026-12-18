//==============================================================================
// File: tb/tb_stage3_packet_memory.v
// Description: Self-checking testbench for image_packet_rx & image_memory
//==============================================================================
`timescale 1ns / 1ps

module tb_stage3_packet_memory;

    localparam real    CLK_PERIOD    = 10.0; // 100 MHz
    localparam real    CLK25_PERIOD  = 40.0; // 25 MHz
    localparam integer IMG_BYTES     = 19200;

    reg         clk;
    reg         vga_clk;
    reg         rst;
    reg  [7:0]  rx_byte;
    reg         rx_valid;
    reg         uart_frame_err;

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

    reg  [14:0] proc_rd_addr;
    wire [7:0]  bg_rd_data;
    wire [7:0]  f1_rd_data;
    wire [7:0]  f2_proc_data;
    reg  [14:0] vga_rd_addr;
    wire [7:0]  vga_f2_data;

    image_packet_rx #(
        .IMG_BYTES(IMG_BYTES)
    ) u_pkt_rx (
        .clk            (clk),
        .rst            (rst),
        .rx_byte        (rx_byte),
        .rx_valid       (rx_valid),
        .uart_frame_err (uart_frame_err),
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

    image_memory #(
        .IMG_BYTES(IMG_BYTES)
    ) u_img_mem (
        .clk         (clk),
        .vga_clk     (vga_clk),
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

    initial clk = 1'b0;
    always #(CLK_PERIOD / 2.0) clk = ~clk;

    initial vga_clk = 1'b0;
    always #(CLK25_PERIOD / 2.0) vga_clk = ~vga_clk;

    task push_byte;
        input [7:0] b;
        begin
            @(posedge clk);
            rx_byte  <= b;
            rx_valid <= 1'b1;
            @(posedge clk);
            rx_valid <= 1'b0;
            @(posedge clk);
        end
    endtask

    task send_frame_packet;
        input [7:0]  id;
        input [15:0] dt;
        input [15:0] um;
        input [7:0]  base_val;
        input        corrupt_csum;
        integer i;
        reg [7:0] px;
        reg [7:0] csum;
        begin
            csum = 8'd0;
            push_byte(8'hA5);

            push_byte(id);        csum = csum ^ id;
            push_byte(dt[15:8]);  csum = csum ^ dt[15:8];
            push_byte(dt[7:0]);   csum = csum ^ dt[7:0];
            push_byte(um[15:8]);  csum = csum ^ um[15:8];
            push_byte(um[7:0]);   csum = csum ^ um[7:0];

            for (i = 0; i < IMG_BYTES; i = i + 1) begin
                // Include 0xA5 inside payload to verify sync transparency
                px = (i == 100) ? 8'hA5 : (base_val + i[7:0]);
                push_byte(px);
                csum = csum ^ px;
            end

            push_byte(corrupt_csum ? ~csum : csum);
        end
    endtask

    initial begin
        rst            = 1'b1;
        rx_byte        = 8'd0;
        rx_valid       = 1'b0;
        uart_frame_err = 1'b0;
        proc_rd_addr   = 15'd0;
        vga_rd_addr    = 15'd0;

        #(CLK_PERIOD * 10);
        rst = 1'b0;
        #(CLK_PERIOD * 5);

        // 1. Send valid Background (ID 0), Frame 1 (ID 1), Frame 2 (ID 2)
        send_frame_packet(8'd0, 16'd125, 16'd2500, 8'd10, 1'b0);
        send_frame_packet(8'd1, 16'd125, 16'd2500, 8'd50, 1'b0);
        send_frame_packet(8'd2, 16'd125, 16'd2500, 8'd90, 1'b0);

        if (frame_rx_done !== 3'b111 || pkt_error !== 1'b0 ||
            elapsed_time_ms !== 16'd125 || um_per_px !== 16'd2500) begin
            $display("[FAIL] Metadata/frame_rx_done mismatch: done=%b err=%b dt=%0d um=%0d",
                     frame_rx_done, pkt_error, elapsed_time_ms, um_per_px);
            $finish;
        end

        // 2. Verify 1-cycle synchronous BRAM readback at address 100 (0xA5) and address 5
        @(posedge clk);
        proc_rd_addr <= 15'd100;
        @(posedge clk);
        @(posedge clk);
        #1;
        if (bg_rd_data !== 8'hA5 || f1_rd_data !== 8'hA5 || f2_proc_data !== 8'hA5) begin
            $display("[FAIL] BRAM readback at addr 100 failed: bg=0x%02X f1=0x%02X f2=0x%02X",
                     bg_rd_data, f1_rd_data, f2_proc_data);
            $finish;
        end

        // 3. Verify VGA 25 MHz Port B readback on Frame 2 at address 5 (90 + 5 = 95)
        @(posedge vga_clk);
        vga_rd_addr <= 15'd5;
        @(posedge vga_clk);
        @(posedge vga_clk);
        #1;
        if (vga_f2_data !== 8'd95) begin
            $display("[FAIL] VGA Port B readback failed: expected 95, got %0d", vga_f2_data);
            $finish;
        end

        // 4. Verify corrupted checksum triggers pkt_error
        send_frame_packet(8'd2, 16'd100, 16'd2500, 8'd20, 1'b1);
        if (pkt_error !== 1'b1) begin
            $display("[FAIL] Bad checksum did not assert pkt_error!");
            $finish;
        end

        $display("=================================================");
        $display("[PASS] STAGE 3 PACKET PARSER & BRAM MEMORY VERIFIED!");
        $display("=================================================");
        $finish;
    end

endmodule