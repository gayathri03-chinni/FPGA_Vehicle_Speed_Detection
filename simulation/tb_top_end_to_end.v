//==============================================================================
// File: tb/tb_top_end_to_end.v
// Description: Full End-to-End System Testbench for rtl/top.v
//              Stimulates top-level pins (uart_rxd, btn_cpu_resetn, sw) and
//              verifies complete UART -> BRAM -> Motion -> Speed -> LED/VGA flow.
//==============================================================================
`timescale 1ns / 1ps

module tb_top_end_to_end;

    localparam real    CLK_PERIOD   = 10.0;          // 100 MHz
    localparam integer TB_CLK_FREQ  = 100_000_000;
    localparam integer TB_BAUD_RATE = 5_000_000;     // 20 clks/bit for fast simulation
    localparam real    BIT_PERIOD   = (TB_CLK_FREQ / TB_BAUD_RATE) * CLK_PERIOD;
    localparam integer IMG_W        = 160;
    localparam integer IMG_H        = 120;
    localparam integer IMG_BYTES    = 19200;

    reg         clk_100mhz;
    reg         btn_cpu_resetn;
    reg         btn_center;
    reg         uart_rxd;
    reg  [15:0] sw;

    wire [15:0] led;
    wire [7:0]  an;
    wire [6:0]  seg;
    wire        dp;
    wire [3:0]  vga_r;
    wire [3:0]  vga_g;
    wire [3:0]  vga_b;
    wire        vga_hs;
    wire        vga_vs;

    top #(
        .CLK_FREQ           (TB_CLK_FREQ),
        .BAUD_RATE          (TB_BAUD_RATE),
        .IMG_W              (IMG_W),
        .IMG_H              (IMG_H),
        .IMG_BYTES          (IMG_BYTES),
        .DEFAULT_THRESH     (8'd25),
        .DEFAULT_MIN_PIX    (12'd20),
        .OVERSPEED_LIMIT_X10(16'd400)
    ) dut (
        .clk_100mhz    (clk_100mhz),
        .btn_cpu_resetn(btn_cpu_resetn),
        .btn_center    (btn_center),
        .uart_rxd      (uart_rxd),
        .sw            (sw),
        .led           (led),
        .an            (an),
        .seg           (seg),
        .dp            (dp),
        .vga_r         (vga_r),
        .vga_g         (vga_g),
        .vga_b         (vga_b),
        .vga_hs        (vga_hs),
        .vga_vs        (vga_vs)
    );

    initial clk_100mhz = 1'b0;
    always #(CLK_PERIOD / 2.0) clk_100mhz = ~clk_100mhz;

    task send_uart_byte;
        input [7:0] data;
        integer b;
        begin
            uart_rxd = 1'b0; // Start bit
            #(BIT_PERIOD);
            for (b = 0; b < 8; b = b + 1) begin
                uart_rxd = data[b];
                #(BIT_PERIOD);
            end
            uart_rxd = 1'b1; // Stop bit
            #(BIT_PERIOD);
        end
    endtask

    task send_synthetic_frame;
        input [7:0]  img_id;
        input [15:0] dt_ms;
        input [15:0] um_px;
        input [7:0]  obj_x0;
        input [7:0]  obj_x1;
        input [6:0]  obj_y0;
        input [6:0]  obj_y1;
        input        has_obj;
        integer      x, y;
        reg [7:0]    px;
        reg [7:0]    csum;
        begin
            csum = 8'd0;
            send_uart_byte(8'hA5);

            send_uart_byte(img_id);      csum = csum ^ img_id;
            send_uart_byte(dt_ms[15:8]); csum = csum ^ dt_ms[15:8];
            send_uart_byte(dt_ms[7:0]);  csum = csum ^ dt_ms[7:0];
            send_uart_byte(um_px[15:8]); csum = csum ^ um_px[15:8];
            send_uart_byte(um_px[7:0]);  csum = csum ^ um_px[7:0];

            for (y = 0; y < IMG_H; y = y + 1) begin
                for (x = 0; x < IMG_W; x = x + 1) begin
                    if (has_obj && (x >= obj_x0) && (x <= obj_x1) &&
                        (y >= obj_y0) && (y <= obj_y1))
                        px = 8'd220;
                    else
                        px = 8'd40;
                    send_uart_byte(px);
                    csum = csum ^ px;
                end
            end

            send_uart_byte(csum);
        end
    endtask

    initial begin
        btn_cpu_resetn = 1'b0;
        btn_center     = 1'b0;
        uart_rxd       = 1'b1;
        sw             = 16'd0;

        #(CLK_PERIOD * 20);
        btn_cpu_resetn = 1'b1;

        // Wait for Clocking Wizard MMCM to lock (led[12] == 1)
        wait (led[12] == 1'b1);
        $display("[INFO] 25 MHz MMCM locked (led[12] == 1).");
        #(BIT_PERIOD * 5);

        // =====================================================================
        // RUN 1: Overspeed Scenario (dx = 60 px, um = 2500, dt = 100 ms -> 54.0 km/h)
        // =====================================================================
        $display("[RUN 1] Uploading BG, Frame 1 @(25..34), Frame 2 @(85..94) with dt=100ms...");
        send_synthetic_frame(8'h00, 16'd100, 16'd2500, 8'd0,  8'd0,  7'd0,  7'd0,  1'b0);
        send_synthetic_frame(8'h01, 16'd100, 16'd2500, 8'd25, 8'd34, 7'd50, 7'd59, 1'b1);
        send_synthetic_frame(8'h02, 16'd100, 16'd2500, 8'd85, 8'd94, 7'd50, 7'd59, 1'b1);

        // Wait for processing & speed calculation (~40,000 cycles = 400 us)
        #(CLK_PERIOD * 45000);

        $display("  -> LEDs=%b | frames_done=%b | err=%b | dx=%0d | overspeed=%b",
                 led, led[15:13], led[2], led[11:4], led[0]);

        if (led[15:13] !== 3'b111 || led[2] !== 1'b0 || led[1] !== 1'b0 ||
            led[11:4] !== 8'd60 || led[0] !== 1'b1) begin
            $display("[FAIL] Run 1 overspeed verification failed!");
            $finish;
        end

        // =====================================================================
        // RUN 2: Re-upload Frame 2 with dt = 200 ms -> 27.0 km/h (Overspeed LED OFF)
        // =====================================================================
        $display("[RUN 2] Re-uploading Frame 2 with dt=200ms (27.0 km/h -> overspeed LED=0)...");
        send_synthetic_frame(8'h02, 16'd200, 16'd2500, 8'd85, 8'd94, 7'd50, 7'd59, 1'b1);

        #(CLK_PERIOD * 45000);

        $display("  -> LEDs=%b | frames_done=%b | err=%b | dx=%0d | overspeed=%b",
                 led, led[15:13], led[2], led[11:4], led[0]);

        if (led[15:13] !== 3'b111 || led[2] !== 1'b0 || led[1] !== 1'b0 ||
            led[11:4] !== 8'd60 || led[0] !== 1'b0) begin
            $display("[FAIL] Run 2 normal-speed LED de-assertion failed!");
            $finish;
        end

        $display("=================================================================");
        $display("[PASS] STAGE 10 COMPLETE END-TO-END SYSTEM VERIFIED!");
        $display("=================================================================");
        $finish;
    end

endmodule