/*
 * Copyright (c) 2026 Yang Hui Ting
 * SPDX-License-Identifier: Apache-2.0
 *
 * lcd_driver - drives the Muse Lab PMOD-LCD-0.96 (ST7735S, 160x80 IPS).
 *
 * What it does, in order:
 *   1. Holds the screen in reset, then wakes it up by sending the setup
 *      commands in the table below. These are the exact commands from Muse
 *      Lab's own working example for this screen (github.com/wuxx/icesugar,
 *      src/basic/verilog/pmod-lcd-0.96), plus a software reset at the start
 *      after releasing the hardware reset opposite SCK on the second row.
 *   2. Then repeats forever: "start writing pixels" (command 0x2C), followed
 *      by 160 x 80 pixels, left to right, top to bottom, 2 bytes per pixel.
 *
 * For every pixel it tells the rest of the chip which pixel it is about to
 * send (px, py) and reads back the colour to draw there (color, RGB565).
 *
 * How bytes are sent (SPI, same as the Muse Lab example):
 *   the clock line (sck) rests high; for each bit we pull sck low and put
 *   the bit on mosi, then raise sck - the screen reads the bit on that rising
 *   edge. Most significant bit first. dc says whether the byte is a command
 *   (0) or data (1). cs_n goes low while a byte is being sent.
 *   One bit takes 2 clock cycles, so at 12 MHz the screen gets 6 Mbit/s and
 *   a full screen takes about 36 ms (27 pictures a second).
 *
 * Waiting: the screen needs pauses during setup (e.g. 120 ms after waking
 * up). Instead of a separate timer, the driver "draws" whole frames with the
 * screen not selected (cs_n high) - the screen ignores them - and counts
 * those. One frame is about 36 ms at 12 MHz.
 */

`default_nettype none

module lcd_driver (
    input  wire        clk,
    input  wire        rst_n,

    input  wire [15:0] color,        // colour of pixel (px, py)
    output reg  [7:0]  px,           // pixel column being sent, 0..159
    output reg  [6:0]  py,           // pixel row being sent, 0..79
    output reg         frame_start,  // 1 for one clock at the start of each frame

    output reg         lcd_cs_n,
    output reg         lcd_sck,
    output reg         lcd_mosi,
    output reg         lcd_dc,
    output reg         lcd_rst_n
);

  // ---------------------------------------------------------------------
  // Setup sequence. Each entry is {kind, byte}:
  //   CMD = send byte as a command, DAT = send byte as data,
  //   DLY = wait this many frames (~36 ms each), END = start drawing.
  // ---------------------------------------------------------------------
  localparam [1:0] CMD = 2'd0, DAT = 2'd1, DLY = 2'd2, END = 2'd3;

  localparam [1:0] S_SETUP = 2'd0, S_FRAME = 2'd1, S_PIXEL = 2'd2;
  reg [1:0] state;
  reg  [6:0] rom_idx;
  reg  [9:0] rom_entry;
  wire [1:0] rom_kind = rom_entry[9:8];
  wire [7:0] rom_byte = rom_entry[7:0];

  always @(*) begin
    // Address 92 supplies RAMWR on frame headers and marks the end of setup.
    case (state == S_FRAME ? 7'd92 : rom_idx)
      // reset and wake-up
      7'd0:  rom_entry = {DLY, 8'd1};        // keep reset low for ~36 ms
      7'd1:  rom_entry = {DLY, 8'd4};        // reset released, ~145 ms to boot
      7'd2:  rom_entry = {CMD, 8'h01};       // SWRESET (software reset)
      7'd3:  rom_entry = {DLY, 8'd5};        //   ~180 ms (needs 120)
      7'd4:  rom_entry = {CMD, 8'h11};       // SLPOUT (wake up)
      7'd5:  rom_entry = {DLY, 8'd5};        //   ~180 ms (needs 120)
      // frame rate and power settings (from the Muse Lab example)
      7'd6:  rom_entry = {CMD, 8'hB1};
      7'd7:  rom_entry = {DAT, 8'h05};
      7'd8:  rom_entry = {DAT, 8'h3C};
      7'd9:  rom_entry = {DAT, 8'h3C};
      7'd10: rom_entry = {CMD, 8'hB2};
      7'd11: rom_entry = {DAT, 8'h05};
      7'd12: rom_entry = {DAT, 8'h3C};
      7'd13: rom_entry = {DAT, 8'h3C};
      7'd14: rom_entry = {CMD, 8'hB3};
      7'd15: rom_entry = {DAT, 8'h05};
      7'd16: rom_entry = {DAT, 8'h3C};
      7'd17: rom_entry = {DAT, 8'h3C};
      7'd18: rom_entry = {DAT, 8'h05};
      7'd19: rom_entry = {DAT, 8'h3C};
      7'd20: rom_entry = {DAT, 8'h3C};
      7'd21: rom_entry = {CMD, 8'hB4};
      7'd22: rom_entry = {DAT, 8'h03};
      7'd23: rom_entry = {CMD, 8'hC0};
      7'd24: rom_entry = {DAT, 8'hAB};
      7'd25: rom_entry = {DAT, 8'h0B};
      7'd26: rom_entry = {DAT, 8'h04};
      7'd27: rom_entry = {CMD, 8'hC1};
      7'd28: rom_entry = {DAT, 8'hC5};
      7'd29: rom_entry = {CMD, 8'hC2};
      7'd30: rom_entry = {DAT, 8'h0D};
      7'd31: rom_entry = {DAT, 8'h00};
      7'd32: rom_entry = {CMD, 8'hC3};
      7'd33: rom_entry = {DAT, 8'h8D};
      7'd34: rom_entry = {DAT, 8'h6A};
      7'd35: rom_entry = {CMD, 8'hC4};
      7'd36: rom_entry = {DAT, 8'h8D};
      7'd37: rom_entry = {DAT, 8'hEE};
      7'd38: rom_entry = {CMD, 8'hC5};
      7'd39: rom_entry = {DAT, 8'h0F};
      // gamma correction
      7'd40: rom_entry = {CMD, 8'hE0};
      7'd41: rom_entry = {DAT, 8'h07};
      7'd42: rom_entry = {DAT, 8'h0E};
      7'd43: rom_entry = {DAT, 8'h08};
      7'd44: rom_entry = {DAT, 8'h07};
      7'd45: rom_entry = {DAT, 8'h10};
      7'd46: rom_entry = {DAT, 8'h07};
      7'd47: rom_entry = {DAT, 8'h02};
      7'd48: rom_entry = {DAT, 8'h07};
      7'd49: rom_entry = {DAT, 8'h09};
      7'd50: rom_entry = {DAT, 8'h0F};
      7'd51: rom_entry = {DAT, 8'h25};
      7'd52: rom_entry = {DAT, 8'h36};
      7'd53: rom_entry = {DAT, 8'h00};
      7'd54: rom_entry = {DAT, 8'h08};
      7'd55: rom_entry = {DAT, 8'h04};
      7'd56: rom_entry = {DAT, 8'h10};
      7'd57: rom_entry = {CMD, 8'hE1};
      7'd58: rom_entry = {DAT, 8'h0A};
      7'd59: rom_entry = {DAT, 8'h0D};
      7'd60: rom_entry = {DAT, 8'h08};
      7'd61: rom_entry = {DAT, 8'h07};
      7'd62: rom_entry = {DAT, 8'h0F};
      7'd63: rom_entry = {DAT, 8'h07};
      7'd64: rom_entry = {DAT, 8'h02};
      7'd65: rom_entry = {DAT, 8'h07};
      7'd66: rom_entry = {DAT, 8'h09};
      7'd67: rom_entry = {DAT, 8'h0F};
      7'd68: rom_entry = {DAT, 8'h25};
      7'd69: rom_entry = {DAT, 8'h35};
      7'd70: rom_entry = {DAT, 8'h00};
      7'd71: rom_entry = {DAT, 8'h09};
      7'd72: rom_entry = {DAT, 8'h04};
      7'd73: rom_entry = {DAT, 8'h10};
      7'd74: rom_entry = {CMD, 8'hFC};
      7'd75: rom_entry = {DAT, 8'h80};
      // pixel format, orientation, colours on
      7'd76: rom_entry = {CMD, 8'h3A};       // COLMOD
      7'd77: rom_entry = {DAT, 8'h05};       //   16 bits per pixel
      7'd78: rom_entry = {CMD, 8'h36};       // MADCTL
      7'd79: rom_entry = {DAT, 8'h78};       //   landscape
      7'd80: rom_entry = {CMD, 8'h21};       // INVON (this IPS panel needs it)
      7'd81: rom_entry = {CMD, 8'h29};       // DISPON (display on)
      // drawing window: columns 1..160, rows 26..105 (where the visible
      // 160x80 area sits inside the controller's memory)
      7'd82: rom_entry = {CMD, 8'h2A};       // CASET
      7'd83: rom_entry = {DAT, 8'h00};
      7'd84: rom_entry = {DAT, 8'h01};
      7'd85: rom_entry = {DAT, 8'h00};
      7'd86: rom_entry = {DAT, 8'hA0};
      7'd87: rom_entry = {CMD, 8'h2B};       // RASET
      7'd88: rom_entry = {DAT, 8'h00};
      7'd89: rom_entry = {DAT, 8'h1A};
      7'd90: rom_entry = {DAT, 8'h00};
      7'd91: rom_entry = {DAT, 8'h69};
      default: rom_entry = {END, 8'h2C};
    endcase
  end

  // ---------------------------------------------------------------------

  // Hold the current byte source until the final SPI edge. The ROM and
  // pixel colour are combinational, so only MOSI needs an output register.
  reg drawing, second_byte;
  reg [2:0] frames_left;
  reg [3:0] bits_left;
  wire busy = |bits_left;
  wire last_pixel = (px == 8'd159) && (py == 7'd79);
  wire [7:0] pixel_byte = second_byte ? color[7:0] : color[15:8];
  wire [7:0] tx_byte = state == S_PIXEL ? pixel_byte : rom_byte;
  wire launch = state == S_PIXEL || (state == S_FRAME ? drawing : !rom_kind[1]);

  always @(posedge clk) begin
    if (!rst_n) begin
      state <= S_SETUP;
      rom_idx <= 7'd0;
      // Give the first blank frame a known starting pixel after mapping.
      px <= 8'd0;
      py <= 7'd0;
      second_byte <= 1'b0;
      drawing <= 1'b0;
      bits_left <= 4'd0;
      lcd_cs_n <= 1'b1;
      lcd_sck <= 1'b1;
      lcd_rst_n <= 1'b0;
      frame_start <= 1'b0;
    end else begin
      frame_start <= 1'b0;
      if (busy) begin
        if (!lcd_sck) begin
          lcd_sck <= 1'b1;
        end else begin
          bits_left <= bits_left - 4'd1;
          if (bits_left == 4'd1) begin
            lcd_cs_n <= 1'b1;
          end else begin
            lcd_sck <= 1'b0;
            // The first bit was launched with CS#. The 3-bit index
            // wraps from 0 (eight bits left) to 6 for the next bit.
            lcd_mosi <= tx_byte[bits_left[2:0] - 3'd2];
          end
        end
      end else if (launch) begin
        bits_left <= 4'd8;
        lcd_sck <= 1'b0;
        lcd_mosi <= tx_byte[7];
        lcd_dc <= state == S_PIXEL || rom_kind == DAT;
        lcd_cs_n <= state == S_PIXEL && !drawing;
        frame_start <= state == S_FRAME;
        // RESET# rises at the start of the last byte of the first blank frame.
        if (state == S_PIXEL && second_byte && last_pixel)
          lcd_rst_n <= 1'b1;
      end

      // A delay entry or a blank frame header consumes just one cycle.
      if ((!busy && !launch) || (lcd_sck && bits_left == 4'd1)) begin
        case (state)
          S_SETUP: begin
            if (rom_kind[1]) begin
              frames_left <= rom_byte[2:0];
              drawing <= rom_kind == END;
              state <= S_FRAME;
            end else begin
              rom_idx <= rom_idx + 7'd1;
            end
          end

          S_FRAME: begin
            px <= 8'd0;
            py <= 7'd0;
            second_byte <= 1'b0;
            state <= S_PIXEL;
          end

          default: begin
            second_byte <= !second_byte;
            if (second_byte) begin
              if (last_pixel) begin
                if (drawing || frames_left != 3'd1) begin
                  frames_left <= frames_left - 3'd1;
                  state <= S_FRAME;
                end else begin
                  rom_idx <= rom_idx + 7'd1;
                  state <= S_SETUP;
                end
              end else if (px == 8'd159) begin
                px <= 8'd0;
                py <= py + 7'd1;
              end else begin
                px <= px + 8'd1;
              end
            end
          end
        endcase
      end
    end
  end
endmodule
