//==============================================================================
// File: rtl/image_packet_rx.v
// Description: UART Image Packet Receiver FSM (19,207 bytes, Big-Endian)
//==============================================================================
`timescale 1ns / 1ps

module image_packet_rx #(
    parameter IMG_BYTES = 19200
)(
    input  wire        clk,
    input  wire        rst,
    input  wire [7:0]  rx_byte,
    input  wire        rx_valid,
    input  wire        uart_frame_err,
    output reg  [1:0]  wr_img_id,
    output reg  [14:0] wr_addr,
    output reg  [7:0]  wr_data,
    output reg         wr_en,
    output reg  [15:0] elapsed_time_ms,
    output reg  [15:0] um_per_px,
    output reg  [2:0]  frame_rx_done,
    output reg         pkt_done_pulse,
    output reg         pkt_error,
    output reg         pkt_active
);

    localparam [7:0] SYNC_BYTE = 8'hA5;

    localparam [2:0] P_WAIT_SYNC = 3'd0,
                     P_IMG_ID    = 3'd1,
                     P_DT_H      = 3'd2,
                     P_DT_L      = 3'd3,
                     P_UM_H      = 3'd4,
                     P_UM_L      = 3'd5,
                     P_PAYLOAD   = 3'd6,
                     P_CHECKSUM  = 3'd7;

    reg [2:0]  state;
    reg [7:0]  xor_accum;
    reg [15:0] dt_tmp;
    reg [15:0] um_tmp;
    reg [14:0] byte_cnt;

    always @(posedge clk) begin
        if (rst) begin
            state           <= P_WAIT_SYNC;
            wr_img_id       <= 2'd0;
            wr_addr         <= 15'd0;
            wr_data         <= 8'd0;
            wr_en           <= 1'b0;
            elapsed_time_ms <= 16'd100;
            um_per_px       <= 16'd1000;
            frame_rx_done   <= 3'b000;
            pkt_done_pulse  <= 1'b0;
            pkt_error       <= 1'b0;
            pkt_active      <= 1'b0;
            xor_accum       <= 8'd0;
            dt_tmp          <= 16'd0;
            um_tmp          <= 16'd0;
            byte_cnt        <= 15'd0;
        end else begin
            wr_en          <= 1'b0;
            pkt_done_pulse <= 1'b0;

            if (uart_frame_err) begin
                pkt_error  <= 1'b1;
                pkt_active <= 1'b0;
                state      <= P_WAIT_SYNC;
            end else if (rx_valid) begin
                case (state)
                    P_WAIT_SYNC: begin
                        if (rx_byte == SYNC_BYTE) begin
                            xor_accum  <= 8'd0;
                            pkt_error  <= 1'b0;
                            pkt_active <= 1'b1;
                            byte_cnt   <= 15'd0;
                            state      <= P_IMG_ID;
                        end
                    end

                    P_IMG_ID: begin
                        if (rx_byte <= 8'd2) begin
                            wr_img_id                   <= rx_byte[1:0];
                            xor_accum                   <= xor_accum ^ rx_byte;
                            frame_rx_done[rx_byte[1:0]] <= 1'b0;
                            state                       <= P_DT_H;
                        end else begin
                            pkt_error  <= 1'b1;
                            pkt_active <= 1'b0;
                            state      <= P_WAIT_SYNC;
                        end
                    end

                    P_DT_H: begin
                        dt_tmp[15:8] <= rx_byte;
                        xor_accum    <= xor_accum ^ rx_byte;
                        state        <= P_DT_L;
                    end

                    P_DT_L: begin
                        dt_tmp[7:0] <= rx_byte;
                        xor_accum   <= xor_accum ^ rx_byte;
                        state       <= P_UM_H;
                    end

                    P_UM_H: begin
                        um_tmp[15:8] <= rx_byte;
                        xor_accum    <= xor_accum ^ rx_byte;
                        state        <= P_UM_L;
                    end

                    P_UM_L: begin
                        um_tmp[7:0] <= rx_byte;
                        xor_accum   <= xor_accum ^ rx_byte;
                        byte_cnt    <= 15'd0;
                        state       <= P_PAYLOAD;
                    end

                    P_PAYLOAD: begin
                        if (byte_cnt < IMG_BYTES) begin
                            wr_addr   <= byte_cnt;
                            wr_data   <= rx_byte;
                            wr_en     <= 1'b1;
                            xor_accum <= xor_accum ^ rx_byte;
                        end

                        if (byte_cnt == IMG_BYTES - 1) begin
                            byte_cnt <= 15'd0;
                            state    <= P_CHECKSUM;
                        end else begin
                            byte_cnt <= byte_cnt + 15'd1;
                        end
                    end

                    P_CHECKSUM: begin
                        pkt_active <= 1'b0;
                        state      <= P_WAIT_SYNC;
                        if (rx_byte == xor_accum) begin
                            frame_rx_done[wr_img_id] <= 1'b1;
                            pkt_done_pulse           <= 1'b1;
                            if (wr_img_id == 2'd2) begin
                                elapsed_time_ms <= dt_tmp;
                                um_per_px       <= um_tmp;
                            end
                        end else begin
                            pkt_error <= 1'b1;
                        end
                    end

                    default: begin
                        pkt_active <= 1'b0;
                        state      <= P_WAIT_SYNC;
                    end
                endcase
            end
        end
    end

endmodule