//==============================================================================
// File: tb/tb_uart_rx.v
// Description: Self-checking testbench for uart_rx (100 MHz / 115200 baud)
//==============================================================================
`timescale 1ns / 1ps

module tb_uart_rx;

    localparam real    CLK_PERIOD   = 10.0;          // 100 MHz
    localparam integer CLK_FREQ     = 100_000_000;
    localparam integer BAUD_RATE    = 115_200;
    localparam integer CLKS_PER_BIT = CLK_FREQ / BAUD_RATE; // 868
    localparam real    BIT_PERIOD   = CLKS_PER_BIT * CLK_PERIOD;

    reg        clk;
    reg        rst;
    reg        rx_serial;
    wire [7:0] rx_byte;
    wire       rx_valid;
    wire       frame_err;

    integer    valid_count;
    integer    err_count;
    reg  [7:0] last_byte;

    uart_rx #(
        .CLK_FREQ (CLK_FREQ),
        .BAUD_RATE(BAUD_RATE)
    ) dut (
        .clk      (clk),
        .rst      (rst),
        .rx_serial(rx_serial),
        .rx_byte  (rx_byte),
        .rx_valid (rx_valid),
        .frame_err(frame_err)
    );

    initial clk = 1'b0;
    always #(CLK_PERIOD / 2.0) clk = ~clk;

    always @(posedge clk) begin
        if (rst) begin
            valid_count <= 0;
            err_count   <= 0;
            last_byte   <= 8'd0;
        end else begin
            if (rx_valid) begin
                valid_count <= valid_count + 1;
                last_byte   <= rx_byte;
            end
            if (frame_err) begin
                err_count <= err_count + 1;
            end
        end
    end

    task send_uart_byte;
        input [7:0] data;
        input       bad_stop;
        integer i;
        begin
            rx_serial = 1'b0; // Start bit
            #(BIT_PERIOD);
            for (i = 0; i < 8; i = i + 1) begin
                rx_serial = data[i];
                #(BIT_PERIOD);
            end
            rx_serial = bad_stop ? 1'b0 : 1'b1; // Stop bit
            #(BIT_PERIOD);
            rx_serial = 1'b1;
            #(BIT_PERIOD);
        end
    endtask

    initial begin
        rst       = 1'b1;
        rx_serial = 1'b1;
        #(CLK_PERIOD * 20);
        rst = 1'b0;
        #(BIT_PERIOD * 2);

        // Test 1: Valid sync byte 0xA5
        send_uart_byte(8'hA5, 1'b0);
        if (valid_count !== 1 || last_byte !== 8'hA5 || err_count !== 0) begin
            $display("[FAIL] Test 1 (0xA5) failed! got 0x%02X", last_byte);
            $finish;
        end
        $display("[PASS] Test 1: Received 0xA5 cleanly.");

        // Test 2: Valid data byte 0x3C
        send_uart_byte(8'h3C, 1'b0);
        if (valid_count !== 2 || last_byte !== 8'h3C || err_count !== 0) begin
            $display("[FAIL] Test 2 (0x3C) failed! got 0x%02X", last_byte);
            $finish;
        end
        $display("[PASS] Test 2: Received 0x3C cleanly.");

        // Test 3: Short noise glitch (less than half bit) must be ignored
        rx_serial = 1'b0;
        #(CLK_PERIOD * 50);
        rx_serial = 1'b1;
        #(BIT_PERIOD * 2);
        if (valid_count !== 2 || err_count !== 0) begin
            $display("[FAIL] Test 3: Glitch was not rejected!");
            $finish;
        end
        $display("[PASS] Test 3: Start-bit noise glitch rejected.");

        // Test 4: Framing error when stop bit is 0
        send_uart_byte(8'hFF, 1'b1);
        if (valid_count !== 2 || err_count !== 1) begin
            $display("[FAIL] Test 4: Framing error not detected!");
            $finish;
        end
        $display("[PASS] Test 4: Framing error detected properly.");

        $display("=================================================");
        $display("[PASS] STAGE 2 UART_RX VERIFIED SUCCESSFULLY!");
        $display("=================================================");
        $finish;
    end

endmodule