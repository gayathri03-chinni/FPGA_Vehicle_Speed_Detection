//==============================================================================
// File: rtl/bin_to_bcd16.v
// Description: 16-bit Binary to 4-digit BCD converter (Double-Dabble algorithm)
//==============================================================================
`timescale 1ns / 1ps

module bin_to_bcd16 (
    input  wire        clk,
    input  wire        rst,
    input  wire [15:0] bin_in,
    output reg  [3:0]  bcd_thousands,
    output reg  [3:0]  bcd_hundreds,
    output reg  [3:0]  bcd_tens,
    output reg  [3:0]  bcd_ones
);

    reg [4:0]  step;
    reg [15:0] shift_bin;
    reg [15:0] shift_bcd;
    reg [15:0] latched_in;

    wire [3:0] d3 = (shift_bcd[15:12] >= 4'd5) ? (shift_bcd[15:12] + 4'd3) : shift_bcd[15:12];
    wire [3:0] d2 = (shift_bcd[11:8]  >= 4'd5) ? (shift_bcd[11:8]  + 4'd3) : shift_bcd[11:8];
    wire [3:0] d1 = (shift_bcd[7:4]   >= 4'd5) ? (shift_bcd[7:4]   + 4'd3) : shift_bcd[7:4];
    wire [3:0] d0 = (shift_bcd[3:0]   >= 4'd5) ? (shift_bcd[3:0]   + 4'd3) : shift_bcd[3:0];

    wire [15:0] clamped_bin = (bin_in > 16'd9999) ? 16'd9999 : bin_in;

    always @(posedge clk) begin
        if (rst) begin
            step          <= 5'd0;
            shift_bin     <= 16'd0;
            shift_bcd     <= 16'd0;
            latched_in    <= 16'd0;
            bcd_thousands <= 4'd0;
            bcd_hundreds  <= 4'd0;
            bcd_tens      <= 4'd0;
            bcd_ones      <= 4'd0;
        end else begin
            if (step == 5'd0) begin
                latched_in <= clamped_bin;
                shift_bin  <= clamped_bin;
                shift_bcd  <= 16'd0;
                step       <= 5'd1;
            end else if (step <= 5'd16) begin
                shift_bcd <= {d3[2:0], d2, d1, d0, shift_bin[15]};
                shift_bin <= {shift_bin[14:0], 1'b0};
                step      <= step + 5'd1;
            end else begin
                bcd_thousands <= shift_bcd[15:12];
                bcd_hundreds  <= shift_bcd[11:8];
                bcd_tens      <= shift_bcd[7:4];
                bcd_ones      <= shift_bcd[3:0];
                step          <= 5'd0;
            end
        end
    end

endmodule