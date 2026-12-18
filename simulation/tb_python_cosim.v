`timescale 1ns / 1ps

module tb_python_cosim;

    localparam integer NUM_BYTES    = 57621;      // 3 packets * 19,207 bytes
    localparam real    CLK_PERIOD   = 10.0;       // 100 MHz
    localparam integer SIM_BAUD     = 10_000_000; // 10 Mbps fast sim (10 clks/bit)
    localparam integer CLKS_PER_BIT = 100_000_000 / SIM_BAUD;
    localparam real    BIT_PERIOD   = CLKS_PER_BIT * CLK_PERIOD;

    // Set this to the adaptive_thresh value printed by send_images.py
    localparam [7:0]   SIM_THRESH   = 8'd85;
    localparam [6:0]   SIM_MIN_PIX  = 7'd10;

    reg         clk_100mhz;
    reg         btn_cpu_resetn;
    reg         btn_center;
    reg         uart_rxd;
    reg  [15:0] sw;
    wire [15:0] led;
    wire [7:0]  an;
    wire [6:0]  seg;
    wire        dp;
    wire [3:0]  vga_r, vga_g, vga_b;
    wire        vga_hs, vga_vs;

    reg [7:0] uart_mem [0:NUM_BYTES-1];

    top #(
        .BAUD_RATE(SIM_BAUD)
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
            uart_rxd = 1'b0;
            #(BIT_PERIOD);
            for (b = 0; b < 8; b = b + 1) begin
                uart_rxd = data[b];
                #(BIT_PERIOD);
            end
            uart_rxd = 1'b1;
            #(BIT_PERIOD);
        end
    endtask

    integer idx;

    initial begin
        $readmemh("C:/fpga_project/uart_stream.mem", uart_mem);

        btn_cpu_resetn = 1'b0;
        btn_center     = 1'b0;
        uart_rxd       = 1'b1;
        sw             = {1'b1, SIM_MIN_PIX, SIM_THRESH}; // sw[15]=1 overrides default threshold
        #(CLK_PERIOD * 50);
        btn_cpu_resetn = 1'b1;

        wait (dut.clk_locked == 1'b1 && dut.rst_100 == 1'b0);
        #(BIT_PERIOD * 2);

        $display("Streaming %0d Python-generated UART bytes at 10 Mbps fast-sim (thresh=%0d, min_pix=%0d)...",
                 NUM_BYTES, SIM_THRESH, SIM_MIN_PIX);
        for (idx = 0; idx < NUM_BYTES; idx = idx + 1) begin
            send_uart_byte(uart_mem[idx]);
            if ((idx % 19207) == 19206)
                $display("  Completed packet %0d at %0t ns (frame_rx_done=%b)",
                         (idx / 19207), $time, led[15:13]);
        end

        // Wait 60,000 clocks (600 us) so both 19,200-pixel scans & speed division complete
        #(CLK_PERIOD * 60000);

        $display("=========================================================");
        $display("Simulation Result from Real Photo Stream:");
        $display("  frame_rx_done (led[15:13]) = %b (expected 111)", led[15:13]);
        $display("  delta_x       (led[11:4])  = %0d px",            led[11:4]);
        $display("  result_valid               = %b (expected 1)",   dut.result_valid);
        $display("  overspeed     (led[0])     = %b (1 if >40.0 km/h)", led[0]);
        $display("  speed_kmh_x10              = %0d (%0d.%0d km/h)",
                 dut.speed_kmh_x10, dut.speed_kmh_x10 / 10, dut.speed_kmh_x10 % 10);
        $display("=========================================================");

        if (led[15:13] === 3'b111 && dut.result_valid === 1'b1)
            $display("[PASS] REAL IMAGE CO-SIMULATION VERIFIED: Speed = %0d.%0d km/h, Overspeed = %b",
                     dut.speed_kmh_x10 / 10, dut.speed_kmh_x10 % 10, led[0]);
        else
            $display("[FAIL] Object not detected or speed invalid (check threshold/min_area).");

        $finish;
    end

endmodule