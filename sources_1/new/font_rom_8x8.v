//==============================================================================
// File: rtl/font_rom_8x8.v
// Description: Compact 8x8 Monochrome Bitmap Font ROM for VGA Text Overlay.
//==============================================================================
`timescale 1ns / 1ps

module font_rom_8x8 (
    input  wire [4:0] char_code,
    input  wire [2:0] row,
    output reg  [7:0] row_pixels
);

    always @(*) begin
        case ({char_code, row})
            // 0: '0'
            {5'd0, 3'd0}: row_pixels = 8'b00111100;
            {5'd0, 3'd1}: row_pixels = 8'b01100110;
            {5'd0, 3'd2}: row_pixels = 8'b01101110;
            {5'd0, 3'd3}: row_pixels = 8'b01110110;
            {5'd0, 3'd4}: row_pixels = 8'b01100110;
            {5'd0, 3'd5}: row_pixels = 8'b01100110;
            {5'd0, 3'd6}: row_pixels = 8'b00111100;
            {5'd0, 3'd7}: row_pixels = 8'b00000000;
            // 1: '1'
            {5'd1, 3'd0}: row_pixels = 8'b00011000;
            {5'd1, 3'd1}: row_pixels = 8'b00111000;
            {5'd1, 3'd2}: row_pixels = 8'b00011000;
            {5'd1, 3'd3}: row_pixels = 8'b00011000;
            {5'd1, 3'd4}: row_pixels = 8'b00011000;
            {5'd1, 3'd5}: row_pixels = 8'b00011000;
            {5'd1, 3'd6}: row_pixels = 8'b01111110;
            {5'd1, 3'd7}: row_pixels = 8'b00000000;
            // 2: '2'
            {5'd2, 3'd0}: row_pixels = 8'b00111100;
            {5'd2, 3'd1}: row_pixels = 8'b01100110;
            {5'd2, 3'd2}: row_pixels = 8'b00000110;
            {5'd2, 3'd3}: row_pixels = 8'b00011100;
            {5'd2, 3'd4}: row_pixels = 8'b01100000;
            {5'd2, 3'd5}: row_pixels = 8'b01100110;
            {5'd2, 3'd6}: row_pixels = 8'b01111110;
            {5'd2, 3'd7}: row_pixels = 8'b00000000;
            // 3: '3'
            {5'd3, 3'd0}: row_pixels = 8'b00111100;
            {5'd3, 3'd1}: row_pixels = 8'b01100110;
            {5'd3, 3'd2}: row_pixels = 8'b00000110;
            {5'd3, 3'd3}: row_pixels = 8'b00011100;
            {5'd3, 3'd4}: row_pixels = 8'b00000110;
            {5'd3, 3'd5}: row_pixels = 8'b01100110;
            {5'd3, 3'd6}: row_pixels = 8'b00111100;
            {5'd3, 3'd7}: row_pixels = 8'b00000000;
            // 4: '4'
            {5'd4, 3'd0}: row_pixels = 8'b00001110;
            {5'd4, 3'd1}: row_pixels = 8'b00011110;
            {5'd4, 3'd2}: row_pixels = 8'b00110110;
            {5'd4, 3'd3}: row_pixels = 8'b01100110;
            {5'd4, 3'd4}: row_pixels = 8'b01111111;
            {5'd4, 3'd5}: row_pixels = 8'b00000110;
            {5'd4, 3'd6}: row_pixels = 8'b00001111;
            {5'd4, 3'd7}: row_pixels = 8'b00000000;
            // 5: '5'
            {5'd5, 3'd0}: row_pixels = 8'b01111110;
            {5'd5, 3'd1}: row_pixels = 8'b01100000;
            {5'd5, 3'd2}: row_pixels = 8'b01111100;
            {5'd5, 3'd3}: row_pixels = 8'b00000110;
            {5'd5, 3'd4}: row_pixels = 8'b00000110;
            {5'd5, 3'd5}: row_pixels = 8'b01100110;
            {5'd5, 3'd6}: row_pixels = 8'b00111100;
            {5'd5, 3'd7}: row_pixels = 8'b00000000;
            // 6: '6'
            {5'd6, 3'd0}: row_pixels = 8'b00011100;
            {5'd6, 3'd1}: row_pixels = 8'b00110000;
            {5'd6, 3'd2}: row_pixels = 8'b01100000;
            {5'd6, 3'd3}: row_pixels = 8'b01111100;
            {5'd6, 3'd4}: row_pixels = 8'b01100110;
            {5'd6, 3'd5}: row_pixels = 8'b01100110;
            {5'd6, 3'd6}: row_pixels = 8'b00111100;
            {5'd6, 3'd7}: row_pixels = 8'b00000000;
            // 7: '7'
            {5'd7, 3'd0}: row_pixels = 8'b01111110;
            {5'd7, 3'd1}: row_pixels = 8'b01100110;
            {5'd7, 3'd2}: row_pixels = 8'b00001100;
            {5'd7, 3'd3}: row_pixels = 8'b00011000;
            {5'd7, 3'd4}: row_pixels = 8'b00110000;
            {5'd7, 3'd5}: row_pixels = 8'b00110000;
            {5'd7, 3'd6}: row_pixels = 8'b00110000;
            {5'd7, 3'd7}: row_pixels = 8'b00000000;
            // 8: '8'
            {5'd8, 3'd0}: row_pixels = 8'b00111100;
            {5'd8, 3'd1}: row_pixels = 8'b01100110;
            {5'd8, 3'd2}: row_pixels = 8'b01100110;
            {5'd8, 3'd3}: row_pixels = 8'b00111100;
            {5'd8, 3'd4}: row_pixels = 8'b01100110;
            {5'd8, 3'd5}: row_pixels = 8'b01100110;
            {5'd8, 3'd6}: row_pixels = 8'b00111100;
            {5'd8, 3'd7}: row_pixels = 8'b00000000;
            // 9: '9'
            {5'd9, 3'd0}: row_pixels = 8'b00111100;
            {5'd9, 3'd1}: row_pixels = 8'b01100110;
            {5'd9, 3'd2}: row_pixels = 8'b01100110;
            {5'd9, 3'd3}: row_pixels = 8'b00111110;
            {5'd9, 3'd4}: row_pixels = 8'b00000110;
            {5'd9, 3'd5}: row_pixels = 8'b00001100;
            {5'd9, 3'd6}: row_pixels = 8'b00111000;
            {5'd9, 3'd7}: row_pixels = 8'b00000000;
            // 10: ' '
            {5'd10, 3'd0}, {5'd10, 3'd1}, {5'd10, 3'd2}, {5'd10, 3'd3},
            {5'd10, 3'd4}, {5'd10, 3'd5}, {5'd10, 3'd6}, {5'd10, 3'd7}:
                row_pixels = 8'b00000000;
            // 11: ':'
            {5'd11, 3'd0}: row_pixels = 8'b00000000;
            {5'd11, 3'd1}: row_pixels = 8'b00011000;
            {5'd11, 3'd2}: row_pixels = 8'b00011000;
            {5'd11, 3'd3}: row_pixels = 8'b00000000;
            {5'd11, 3'd4}: row_pixels = 8'b00011000;
            {5'd11, 3'd5}: row_pixels = 8'b00011000;
            {5'd11, 3'd6}: row_pixels = 8'b00000000;
            {5'd11, 3'd7}: row_pixels = 8'b00000000;
            // 12: '.'
            {5'd12, 3'd0}: row_pixels = 8'b00000000;
            {5'd12, 3'd1}: row_pixels = 8'b00000000;
            {5'd12, 3'd2}: row_pixels = 8'b00000000;
            {5'd12, 3'd3}: row_pixels = 8'b00000000;
            {5'd12, 3'd4}: row_pixels = 8'b00000000;
            {5'd12, 3'd5}: row_pixels = 8'b00011000;
            {5'd12, 3'd6}: row_pixels = 8'b00011000;
            {5'd12, 3'd7}: row_pixels = 8'b00000000;
            // 13: '/'
            {5'd13, 3'd0}: row_pixels = 8'b00000110;
            {5'd13, 3'd1}: row_pixels = 8'b00001100;
            {5'd13, 3'd2}: row_pixels = 8'b00011000;
            {5'd13, 3'd3}: row_pixels = 8'b00110000;
            {5'd13, 3'd4}: row_pixels = 8'b01100000;
            {5'd13, 3'd5}: row_pixels = 8'b11000000;
            {5'd13, 3'd6}: row_pixels = 8'b00000000;
            {5'd13, 3'd7}: row_pixels = 8'b00000000;
            // 14: '-'
            {5'd14, 3'd0}: row_pixels = 8'b00000000;
            {5'd14, 3'd1}: row_pixels = 8'b00000000;
            {5'd14, 3'd2}: row_pixels = 8'b00000000;
            {5'd14, 3'd3}: row_pixels = 8'b01111110;
            {5'd14, 3'd4}: row_pixels = 8'b00000000;
            {5'd14, 3'd5}: row_pixels = 8'b00000000;
            {5'd14, 3'd6}: row_pixels = 8'b00000000;
            {5'd14, 3'd7}: row_pixels = 8'b00000000;
            // 15: 'S'
            {5'd15, 3'd0}: row_pixels = 8'b00111100;
            {5'd15, 3'd1}: row_pixels = 8'b01100110;
            {5'd15, 3'd2}: row_pixels = 8'b01100000;
            {5'd15, 3'd3}: row_pixels = 8'b00111100;
            {5'd15, 3'd4}: row_pixels = 8'b00000110;
            {5'd15, 3'd5}: row_pixels = 8'b01100110;
            {5'd15, 3'd6}: row_pixels = 8'b00111100;
            {5'd15, 3'd7}: row_pixels = 8'b00000000;
            // 16: 'P'
            {5'd16, 3'd0}: row_pixels = 8'b01111100;
            {5'd16, 3'd1}: row_pixels = 8'b01100110;
            {5'd16, 3'd2}: row_pixels = 8'b01100110;
            {5'd16, 3'd3}: row_pixels = 8'b01111100;
            {5'd16, 3'd4}: row_pixels = 8'b01100000;
            {5'd16, 3'd5}: row_pixels = 8'b01100000;
            {5'd16, 3'd6}: row_pixels = 8'b01100000;
            {5'd16, 3'd7}: row_pixels = 8'b00000000;
            // 17: 'D'
            {5'd17, 3'd0}: row_pixels = 8'b01111000;
            {5'd17, 3'd1}: row_pixels = 8'b01101100;
            {5'd17, 3'd2}: row_pixels = 8'b01100110;
            {5'd17, 3'd3}: row_pixels = 8'b01100110;
            {5'd17, 3'd4}: row_pixels = 8'b01100110;
            {5'd17, 3'd5}: row_pixels = 8'b01101100;
            {5'd17, 3'd6}: row_pixels = 8'b01111000;
            {5'd17, 3'd7}: row_pixels = 8'b00000000;
            // 18: 'K'
            {5'd18, 3'd0}: row_pixels = 8'b01100110;
            {5'd18, 3'd1}: row_pixels = 8'b01101100;
            {5'd18, 3'd2}: row_pixels = 8'b01111000;
            {5'd18, 3'd3}: row_pixels = 8'b01110000;
            {5'd18, 3'd4}: row_pixels = 8'b01111000;
            {5'd18, 3'd5}: row_pixels = 8'b01101100;
            {5'd18, 3'd6}: row_pixels = 8'b01100110;
            {5'd18, 3'd7}: row_pixels = 8'b00000000;
            // 19: 'M'
            {5'd19, 3'd0}: row_pixels = 8'b11000110;
            {5'd19, 3'd1}: row_pixels = 8'b11101110;
            {5'd19, 3'd2}: row_pixels = 8'b11111110;
            {5'd19, 3'd3}: row_pixels = 8'b11010110;
            {5'd19, 3'd4}: row_pixels = 8'b11000110;
            {5'd19, 3'd5}: row_pixels = 8'b11000110;
            {5'd19, 3'd6}: row_pixels = 8'b11000110;
            {5'd19, 3'd7}: row_pixels = 8'b00000000;
            // 20: 'H'
            {5'd20, 3'd0}: row_pixels = 8'b01100110;
            {5'd20, 3'd1}: row_pixels = 8'b01100110;
            {5'd20, 3'd2}: row_pixels = 8'b01100110;
            {5'd20, 3'd3}: row_pixels = 8'b01111110;
            {5'd20, 3'd4}: row_pixels = 8'b01100110;
            {5'd20, 3'd5}: row_pixels = 8'b01100110;
            {5'd20, 3'd6}: row_pixels = 8'b01100110;
            {5'd20, 3'd7}: row_pixels = 8'b00000000;
            // 21: 'N'
            {5'd21, 3'd0}: row_pixels = 8'b01100110;
            {5'd21, 3'd1}: row_pixels = 8'b01110110;
            {5'd21, 3'd2}: row_pixels = 8'b01111110;
            {5'd21, 3'd3}: row_pixels = 8'b01111110;
            {5'd21, 3'd4}: row_pixels = 8'b01101110;
            {5'd21, 3'd5}: row_pixels = 8'b01100110;
            {5'd21, 3'd6}: row_pixels = 8'b01100110;
            {5'd21, 3'd7}: row_pixels = 8'b00000000;
            // 22: 'O'
            {5'd22, 3'd0}: row_pixels = 8'b00111100;
            {5'd22, 3'd1}: row_pixels = 8'b01100110;
            {5'd22, 3'd2}: row_pixels = 8'b01100110;
            {5'd22, 3'd3}: row_pixels = 8'b01100110;
            {5'd22, 3'd4}: row_pixels = 8'b01100110;
            {5'd22, 3'd5}: row_pixels = 8'b01100110;
            {5'd22, 3'd6}: row_pixels = 8'b00111100;
            {5'd22, 3'd7}: row_pixels = 8'b00000000;
            // 23: 'R'
            {5'd23, 3'd0}: row_pixels = 8'b01111100;
            {5'd23, 3'd1}: row_pixels = 8'b01100110;
            {5'd23, 3'd2}: row_pixels = 8'b01100110;
            {5'd23, 3'd3}: row_pixels = 8'b01111100;
            {5'd23, 3'd4}: row_pixels = 8'b01111000;
            {5'd23, 3'd5}: row_pixels = 8'b01101100;
            {5'd23, 3'd6}: row_pixels = 8'b01100110;
            {5'd23, 3'd7}: row_pixels = 8'b00000000;
            // 24: 'A'
            {5'd24, 3'd0}: row_pixels = 8'b00011000;
            {5'd24, 3'd1}: row_pixels = 8'b00111100;
            {5'd24, 3'd2}: row_pixels = 8'b01100110;
            {5'd24, 3'd3}: row_pixels = 8'b01100110;
            {5'd24, 3'd4}: row_pixels = 8'b01111110;
            {5'd24, 3'd5}: row_pixels = 8'b01100110;
            {5'd24, 3'd6}: row_pixels = 8'b01100110;
            {5'd24, 3'd7}: row_pixels = 8'b00000000;
            // 25: 'L'
            {5'd25, 3'd0}: row_pixels = 8'b01100000;
            {5'd25, 3'd1}: row_pixels = 8'b01100000;
            {5'd25, 3'd2}: row_pixels = 8'b01100000;
            {5'd25, 3'd3}: row_pixels = 8'b01100000;
            {5'd25, 3'd4}: row_pixels = 8'b01100000;
            {5'd25, 3'd5}: row_pixels = 8'b01100000;
            {5'd25, 3'd6}: row_pixels = 8'b01111110;
            {5'd25, 3'd7}: row_pixels = 8'b00000000;
            // 26: 'V'
            {5'd26, 3'd0}: row_pixels = 8'b01100110;
            {5'd26, 3'd1}: row_pixels = 8'b01100110;
            {5'd26, 3'd2}: row_pixels = 8'b01100110;
            {5'd26, 3'd3}: row_pixels = 8'b01100110;
            {5'd26, 3'd4}: row_pixels = 8'b01100110;
            {5'd26, 3'd5}: row_pixels = 8'b00111100;
            {5'd26, 3'd6}: row_pixels = 8'b00011000;
            {5'd26, 3'd7}: row_pixels = 8'b00000000;
            // 27: 'E'
            {5'd27, 3'd0}: row_pixels = 8'b01111110;
            {5'd27, 3'd1}: row_pixels = 8'b01100000;
            {5'd27, 3'd2}: row_pixels = 8'b01100000;
            {5'd27, 3'd3}: row_pixels = 8'b01111100;
            {5'd27, 3'd4}: row_pixels = 8'b01100000;
            {5'd27, 3'd5}: row_pixels = 8'b01100000;
            {5'd27, 3'd6}: row_pixels = 8'b01111110;
            {5'd27, 3'd7}: row_pixels = 8'b00000000;
            // 28: 'B'
            {5'd28, 3'd0}: row_pixels = 8'b01111100;
            {5'd28, 3'd1}: row_pixels = 8'b01100110;
            {5'd28, 3'd2}: row_pixels = 8'b01100110;
            {5'd28, 3'd3}: row_pixels = 8'b01111100;
            {5'd28, 3'd4}: row_pixels = 8'b01100110;
            {5'd28, 3'd5}: row_pixels = 8'b01100110;
            {5'd28, 3'd6}: row_pixels = 8'b01111100;
            {5'd28, 3'd7}: row_pixels = 8'b00000000;
            // 29: 'J'
            {5'd29, 3'd0}: row_pixels = 8'b00011110;
            {5'd29, 3'd1}: row_pixels = 8'b00000110;
            {5'd29, 3'd2}: row_pixels = 8'b00000110;
            {5'd29, 3'd3}: row_pixels = 8'b00000110;
            {5'd29, 3'd4}: row_pixels = 8'b01100110;
            {5'd29, 3'd5}: row_pixels = 8'b01100110;
            {5'd29, 3'd6}: row_pixels = 8'b00111100;
            {5'd29, 3'd7}: row_pixels = 8'b00000000;
            // 30: 'C'
            {5'd30, 3'd0}: row_pixels = 8'b00111100;
            {5'd30, 3'd1}: row_pixels = 8'b01100110;
            {5'd30, 3'd2}: row_pixels = 8'b01100000;
            {5'd30, 3'd3}: row_pixels = 8'b01100000;
            {5'd30, 3'd4}: row_pixels = 8'b01100000;
            {5'd30, 3'd5}: row_pixels = 8'b01100110;
            {5'd30, 3'd6}: row_pixels = 8'b00111100;
            {5'd30, 3'd7}: row_pixels = 8'b00000000;
            // 31: 'T'
            {5'd31, 3'd0}: row_pixels = 8'b01111110;
            {5'd31, 3'd1}: row_pixels = 8'b00011000;
            {5'd31, 3'd2}: row_pixels = 8'b00011000;
            {5'd31, 3'd3}: row_pixels = 8'b00011000;
            {5'd31, 3'd4}: row_pixels = 8'b00011000;
            {5'd31, 3'd5}: row_pixels = 8'b00011000;
            {5'd31, 3'd6}: row_pixels = 8'b00011000;
            {5'd31, 3'd7}: row_pixels = 8'b00000000;

            default: row_pixels = 8'b00000000;
        endcase
    end

endmodule