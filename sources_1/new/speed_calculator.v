//==============================================================================
// File: rtl/speed_calculator.v
// Description: Physical Speed Estimator (km/h * 10) & Overspeed Detection
//==============================================================================
`timescale 1ns / 1ps

module speed_calculator #(
    parameter [15:0] OVERSPEED_LIMIT_X10 = 16'd400 // 40.0 km/h
)(
    input  wire        clk,
    input  wire        rst,
    input  wire        start,
    input  wire        valid_objects,
    input  wire [7:0]  f1_cx,
    input  wire [6:0]  f1_cy,
    input  wire [7:0]  f2_cx,
    input  wire [6:0]  f2_cy,
    input  wire [15:0] elapsed_time_ms,
    input  wire [15:0] um_per_px,
    output reg  [7:0]  delta_x,
    output reg  [15:0] speed_kmh_x10,
    output wire        overspeed,
    output reg         result_valid,
    output reg         zero_dt_error,
    output reg         calc_done
);

    localparam [2:0] S_IDLE = 3'd0,
                     S_PREP = 3'd1,
                     S_MUL  = 3'd2,
                     S_DIV  = 3'd3,
                     S_DONE = 3'd4;

    reg [2:0]  state;
    reg [23:0] dx_times_um;
    reg [31:0] numerator;
    reg [31:0] denominator;

    reg [4:0]  div_bit;
    reg [31:0] div_rem;
    reg [31:0] div_quot;

    wire [31:0] next_rem = {div_rem[30:0], numerator[div_bit]};

    speed_threshold #(
        .LIMIT_KMH_X10(OVERSPEED_LIMIT_X10)
    ) u_speed_threshold (
        .speed_kmh_x10(speed_kmh_x10),
        .result_valid (result_valid),
        .overspeed    (overspeed)
    );

    always @(posedge clk) begin
        if (rst) begin
            state         <= S_IDLE;
            delta_x       <= 8'd0;
            dx_times_um   <= 24'd0;
            numerator     <= 32'd0;
            denominator   <= 32'd1;
            div_bit       <= 5'd0;
            div_rem       <= 32'd0;
            div_quot      <= 32'd0;
            speed_kmh_x10 <= 16'd0;
            result_valid  <= 1'b0;
            zero_dt_error <= 1'b0;
            calc_done     <= 1'b0;
        end else begin
            calc_done <= 1'b0;

            case (state)
                S_IDLE: begin
                    if (start) begin
                        if (!valid_objects) begin
                            delta_x       <= 8'd0;
                            speed_kmh_x10 <= 16'd0;
                            result_valid  <= 1'b0;
                            zero_dt_error <= (elapsed_time_ms == 16'd0);
                            state         <= S_DONE;
                        end else if (elapsed_time_ms == 16'd0) begin
                            delta_x       <= (f2_cx >= f1_cx) ? (f2_cx - f1_cx) : (f1_cx - f2_cx);
                            speed_kmh_x10 <= 16'd0;
                            result_valid  <= 1'b0;
                            zero_dt_error <= 1'b1;
                            state         <= S_DONE;
                        end else begin
                            delta_x       <= (f2_cx >= f1_cx) ? (f2_cx - f1_cx) : (f1_cx - f2_cx);
                            zero_dt_error <= 1'b0;
                            state         <= S_PREP;
                        end
                    end
                end

                S_PREP: begin
                    dx_times_um <= delta_x * um_per_px;
                    denominator <= {16'd0, elapsed_time_ms} * 32'd250;
                    state       <= S_MUL;
                end

                S_MUL: begin
                    numerator <= {8'd0, dx_times_um} * 32'd9;
                    div_bit   <= 5'd31;
                    div_rem   <= 32'd0;
                    div_quot  <= 32'd0;
                    state     <= S_DIV;
                end

                S_DIV: begin
                    if (next_rem >= denominator) begin
                        div_rem           <= next_rem - denominator;
                        div_quot[div_bit] <= 1'b1;
                    end else begin
                        div_rem           <= next_rem;
                        div_quot[div_bit] <= 1'b0;
                    end

                    if (div_bit == 5'd0) begin
                        if (|div_quot[31:16]) begin
                            speed_kmh_x10 <= 16'hFFFF;
                        end else begin
                            speed_kmh_x10 <= (next_rem >= denominator) ?
                                             {div_quot[15:1], 1'b1} : {div_quot[15:1], 1'b0};
                        end
                        result_valid <= 1'b1;
                        state        <= S_DONE;
                    end else begin
                        div_bit <= div_bit - 5'd1;
                    end
                end

                S_DONE: begin
                    calc_done <= 1'b1;
                    state     <= S_IDLE;
                end

                default: state <= S_IDLE;
            endcase
        end
    end

endmodule