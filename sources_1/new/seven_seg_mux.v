//==============================================================================
// File: rtl/seven_seg_mux.v
// Description: 8-Digit Multiplexed 7-Segment Display Driver for Nexys 4 DDR.
//              Displays "SPd XXX.X" (or "SPd ---.-" when result_valid == 0).
//              All anodes (an) and cathodes (seg, dp) are active-low.
//==============================================================================
`timescale 1ns / 1ps

module seven_seg_mux (
    input  wire       clk,
    input  wire       rst,
    input  wire       result_valid,
    input  wire [3:0] bcd_thousands,
    input  wire [3:0] bcd_hundreds,
    input  wire [3:0] bcd_tens,
    input  wire [3:0] bcd_ones,
    output reg  [7:0] an,
    output reg  [6:0] seg, // {CG, CF, CE, CD, CC, CB, CA}
    output reg        dp
);

    reg [16:0] refresh_cnt;

    always @(posedge clk) begin
        if (rst)
            refresh_cnt <= 17'd0;
        else
            refresh_cnt <= refresh_cnt + 17'd1;
    end

    wire [2:0] digit_sel = refresh_cnt[16:14];
    reg [4:0]  active_glyph;

    always @(*) begin
        an           = 8'hFF;
        dp           = 1'b1;
        active_glyph = 5'h10;

        case (digit_sel)
            3'd7: begin an = 8'b0111_1111; active_glyph = 5'h11; end // 'S'
            3'd6: begin an = 8'b1011_1111; active_glyph = 5'h12; end // 'P'
            3'd5: begin an = 8'b1101_1111; active_glyph = 5'h13; end // 'd'
            3'd4: begin an = 8'b1110_1111; active_glyph = 5'h10; end // Blank
            3'd3: begin
                an = 8'b1111_0111;
                active_glyph = !result_valid ? 5'h14 :
                               (bcd_thousands == 4'd0) ? 5'h10 : {1'b0, bcd_thousands};
            end
            3'd2: begin
                an = 8'b1111_1011;
                active_glyph = !result_valid ? 5'h14 :
                               ((bcd_thousands == 4'd0) && (bcd_hundreds == 4'd0)) ?
                               5'h10 : {1'b0, bcd_hundreds};
            end
            3'd1: begin
                an = 8'b1111_1101;
                dp = 1'b0;
                active_glyph = !result_valid ? 5'h14 : {1'b0, bcd_tens};
            end
            3'd0: begin
                an = 8'b1111_1110;
                active_glyph = !result_valid ? 5'h14 : {1'b0, bcd_ones};
            end
            default: begin
                an           = 8'hFF;
                active_glyph = 5'h10;
            end
        endcase
    end

    always @(*) begin
        case (active_glyph)
            5'h00: seg = 7'b100_0000; // 0
            5'h01: seg = 7'b111_1001; // 1
            5'h02: seg = 7'b010_0100; // 2
            5'h03: seg = 7'b011_0000; // 3
            5'h04: seg = 7'b001_1001; // 4
            5'h05: seg = 7'b001_0010; // 5
            5'h06: seg = 7'b000_0010; // 6
            5'h07: seg = 7'b111_1000; // 7
            5'h08: seg = 7'b000_0000; // 8
            5'h09: seg = 7'b001_0000; // 9
            5'h11: seg = 7'b001_0010; // 'S'
            5'h12: seg = 7'b000_1100; // 'P'
            5'h13: seg = 7'b010_0001; // 'd'
            5'h14: seg = 7'b011_1111; // '-'
            default: seg = 7'b111_1111;
        endcase
    end

endmodule