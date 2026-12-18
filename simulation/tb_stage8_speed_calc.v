//==============================================================================
// File: tb/tb_stage8_speed_calc.v
// Description: Self-checking testbench for speed_calculator & speed_threshold
//==============================================================================
`timescale 1ns / 1ps

module tb_stage8_speed_calc;

    localparam real CLK_PERIOD = 10.0;

    reg         clk;
    reg         rst;
    reg         start;
    reg         valid_objects;
    reg  [7:0]  f1_cx;
    reg  [6:0]  f1_cy;
    reg  [7:0]  f2_cx;
    reg  [6:0]  f2_cy;
    reg  [15:0] elapsed_time_ms;
    reg  [15:0] um_per_px;

    wire [7:0]  delta_x;
    wire [15:0] speed_kmh_x10;
    wire        overspeed;
    wire        result_valid;
    wire        zero_dt_error;
    wire        calc_done;

    speed_calculator #(
        .OVERSPEED_LIMIT_X10(16'd400) // Strict > 40.0 km/h
    ) dut (
        .clk            (clk),
        .rst            (rst),
        .start          (start),
        .valid_objects  (valid_objects),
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

    initial clk = 1'b0;
    always #(CLK_PERIOD / 2.0) clk = ~clk;

    task run_speed_case;
        input        v_obj;
        input [7:0]  x1;
        input [7:0]  x2;
        input [15:0] dt;
        input [15:0] um;
        input [7:0]  exp_dx;
        input [15:0] exp_spd;
        input        exp_over;
        input        exp_valid;
        begin
            @(posedge clk);
            valid_objects   <= v_obj;
            f1_cx           <= x1;
            f1_cy           <= 7'd60;
            f2_cx           <= x2;
            f2_cy           <= 7'd60;
            elapsed_time_ms <= dt;
            um_per_px       <= um;
            start           <= 1'b1;
            @(posedge clk);
            start           <= 1'b0;

            wait (calc_done == 1'b1);
            @(posedge clk);
            #1;

            if (delta_x !== exp_dx || speed_kmh_x10 !== exp_spd ||
                overspeed !== exp_over || result_valid !== exp_valid) begin
                $display("[FAIL] Case x1=%0d x2=%0d dt=%0d um=%0d -> got dx=%0d spd=%0d over=%b valid=%b (exp dx=%0d spd=%0d over=%b valid=%b)",
                         x1, x2, dt, um, delta_x, speed_kmh_x10, overspeed, result_valid,
                         exp_dx, exp_spd, exp_over, exp_valid);
                $finish;
            end
            $display("[PASS] x1=%0d -> x2=%0d, dt=%0dms, um=%0d => dx=%0d, spd=%0d.%0d km/h, overspeed=%b",
                     x1, x2, dt, um, delta_x, speed_kmh_x10 / 10, speed_kmh_x10 % 10, overspeed);
        end
    endtask

    initial begin
        rst             = 1'b1;
        start           = 1'b0;
        valid_objects   = 1'b0;
        f1_cx           = 8'd0;
        f1_cy           = 7'd0;
        f2_cx           = 8'd0;
        f2_cy           = 7'd0;
        elapsed_time_ms = 16'd100;
        um_per_px       = 16'd25000;

        #(CLK_PERIOD * 10);
        rst = 1'b0;
        #(CLK_PERIOD * 5);

        // 1. Stationary object (0.0 km/h -> overspeed = 0)
        run_speed_case(1'b1, 8'd50, 8'd50, 16'd100, 16'd25000, 8'd0,  16'd0,   1'b0, 1'b1);

        // 2. Normal speed: dx=50, um=25000 (2.5 cm/px), dt=125ms -> 36.0 km/h (overspeed = 0)
        run_speed_case(1'b1, 8'd40, 8'd90, 16'd125, 16'd25000, 8'd50, 16'd360, 1'b0, 1'b1);

        // 3. Strict boundary: dx=50, um=20000 (2.0 cm/px), dt=90ms -> 40.0 km/h (MUST be overspeed = 0)
        run_speed_case(1'b1, 8'd30, 8'd80, 16'd90,  16'd20000, 8'd50, 16'd400, 1'b0, 1'b1);

        // 4. Overspeed: dx=50, um=25000, dt=100ms -> 45.0 km/h (overspeed = 1)
        run_speed_case(1'b1, 8'd40, 8'd90, 16'd100, 16'd25000, 8'd50, 16'd450, 1'b1, 1'b1);

        // 5. Reverse direction (leftward movement): x1=100 -> x2=40, dx=60, dt=100ms, um=25000 -> 54.0 km/h
        run_speed_case(1'b1, 8'd100, 8'd40, 16'd100, 16'd25000, 8'd60, 16'd540, 1'b1, 1'b1);

        // 6. Zero elapsed_time_ms guard (must not divide by zero, result_valid = 0)
        run_speed_case(1'b1, 8'd40, 8'd90, 16'd0,   16'd25000, 8'd50, 16'd0,   1'b0, 1'b0);

        $display("=========================================================");
        $display("[PASS] STAGE 8 SPEED CALCULATOR & OVERSPEED THRESHOLD VERIFIED!");
        $display("=========================================================");
        $finish;
    end

endmodule