//==============================================================================
// File: rtl/speed_threshold.v
// Description: Strict greater-than overspeed comparator (> 40.0 km/h).
//==============================================================================
`timescale 1ns / 1ps

module speed_threshold #(
    parameter [15:0] LIMIT_KMH_X10 = 16'd400 // 40.0 km/h
)(
    input  wire [15:0] speed_kmh_x10,
    input  wire        result_valid,
    output wire        overspeed
);

    assign overspeed = result_valid && (speed_kmh_x10 > LIMIT_KMH_X10);

endmodule