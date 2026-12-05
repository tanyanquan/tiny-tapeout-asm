/*
 * Copyright (c) 2026 Yang Hui Ting
 * SPDX-License-Identifier: Apache-2.0
 *
 * Dinner Roulette
 * ===============
 * A tiny chip that decides what to have for dinner, shown on a 0.96" colour
 * screen (Muse Lab PMOD-LCD-0.96) plugged into the OUTPUT Pmod header.
 *
 * How to use it:
 *   1. Power on. The screen shows a padlock.
 *   2. Set DIP switches 1-7 to the secret code (as a binary number,
 *      switch 1 = 1, switch 2 = 2, switch 3 = 4 ... switch 7 = 64).
 *      The screen unlocks and says hello.
 *   3. Flip switch 8 ON: the foods spin. Flip it OFF: the roulette slows
 *      down and lands on tonight's dinner.
 *
 * Pins:
 *   uio[7]      optional square-wave audio on the BIDIR header
 *   ui_in[6:0]  secret code switches        uo_out[0]  LCD chip select (Pmod pin 1)
 *   ui_in[7]    spin switch                 uo_out[1]  LCD data        (Pmod pin 2)
 *                                           uo_out[2]  LCD data/command(Pmod pin 3)
 *                                           uo_out[3]  LCD clock       (Pmod pin 4)
 *                                           uo_out[7:4] LCD reset, in case your
 *                                                      module has a reset pin
 */

`default_nettype none

module tt_um_huiting_dinner_roulette (
    input  wire [7:0] ui_in,    // Dedicated inputs
    output wire [7:0] uo_out,   // Dedicated outputs
    input  wire [7:0] uio_in,   // IOs: Input path
    output wire [7:0] uio_out,  // IOs: Output path
    output wire [7:0] uio_oe,   // IOs: Enable path (active high: 0=input, 1=output)
    input  wire       ena,      // always 1 when the design is powered, so you can ignore it
    input  wire       clk,      // clock
    input  wire       rst_n     // reset_n - low to reset
);

  // =====================================================================
  //  Settings you can change
  // =====================================================================

  // The secret code (1..127) to set on switches 1-7. Remember that Tiny
  // Tapeout projects are public, so anyone reading this file can see it!
  localparam [6:0] SECRET_CODE = 7'd42;


  // =====================================================================

  // ---- LCD -------------------------------------------------------------
  wire [7:0]  px;
  wire [6:0]  py;
  wire        frame_start;
  wire [15:0] color;
  wire        lcd_cs_n, lcd_sck, lcd_mosi, lcd_dc, lcd_rst_n;

  lcd_driver lcd (
      .clk        (clk),
      .rst_n      (rst_n),
      .color      (color),
      .px         (px),
      .py         (py),
      .frame_start(frame_start),
      .lcd_cs_n   (lcd_cs_n),
      .lcd_sck    (lcd_sck),
      .lcd_mosi   (lcd_mosi),
      .lcd_dc     (lcd_dc),
      .lcd_rst_n  (lcd_rst_n)
  );

  assign uo_out  = {{4{lcd_rst_n}}, lcd_sck, lcd_dc, lcd_mosi, lcd_cs_n};

  // ---- Switches ----------------------------------------------------------
  // Synchronize each switch before comparing the code. The LCD setup
  // delay gives both stages time to settle before the first frame.
  (* ASYNC_REG = "TRUE" *) reg [7:0] switches_meta, switches;
  always @(posedge clk) begin
    switches_meta <= ui_in;
    switches      <= switches_meta;
  end

  // Require two matching frame samples (~36 ms apart). A single sample
  // of the right code or a brief change on switch 8 cannot trigger an action.
  wire code_match = switches[6:0] == SECRET_CODE;
  reg prev_match, prev_spin;
  always @(posedge clk) begin
    if (!rst_n) begin
      prev_match <= 1'b0;
      prev_spin  <= 1'b0;
    end else if (frame_start) begin
      prev_match <= code_match;
      prev_spin  <= switches[7];
    end
  end
  wire code_ok  = prev_match && code_match;
  wire spin_on  = prev_spin && switches[7];
  wire spin_off = !prev_spin && !switches[7];

  // ---- Roulette counter -------------------------------------------------
  // Sample on the second frame that sees switch 8 low. The 435217 clocks
  // per frame advance this counter by one modulo 12. Slowing adds 10 more.
  wire [3:0] last_food;   // number of foods minus 1 (from assets.v)
  food_count foods (.last_food(last_food));

  reg [3:0] random;
  always @(posedge clk) begin
    if (!rst_n || random == last_food) random <= 4'd0;
    else                               random <= random + 4'd1;
  end

  // ---- What's on screen --------------------------------------------------
  localparam [2:0] LOCKED   = 3'd0,  // padlock, waiting for the code
                   HELLO    = 3'd1,  // unlocked, waiting for a spin
                   SPINNING = 3'd2,  // switch 8 is on
                   SLOWING  = 3'd3,  // switch 8 just went off
                   RESULT   = 3'd4;  // landed on a food

  reg [2:0] state;
  reg [3:0] food;        // food on screen
  reg [3:0] step;        // slow-down step, 1..11
  reg [3:0] frame_count; // counts frames; used for timing and blinking

  wire [3:0] next_food = (food == last_food) ? 4'd0 : food + 4'd1;

  // While slowing down, move to the next food every frame at first, then
  // every 2nd frame, every 4th, every 8th - like a wheel losing speed.
  reg move_now;
  always @(*) begin
    if (step <= 4'd2)      move_now = 1'b1;
    else if (step <= 4'd5) move_now = (frame_count[0]   == 1'b0);
    else if (step <= 4'd8) move_now = (frame_count[1:0] == 2'b00);
    else                   move_now = (frame_count[2:0] == 3'b000);
  end

  always @(posedge clk) begin
    if (!rst_n) begin
      state       <= LOCKED;
      food        <= 4'd0;
      step        <= 4'd0;
      frame_count <= 4'd0;
    end else if (frame_start) begin            // once per frame
      frame_count <= frame_count + 4'd1;
      case (state)
        LOCKED:
          if (code_ok) state <= HELLO;

        HELLO, RESULT:
          if (spin_on) state <= SPINNING;

        SPINNING:
          if (!spin_off) begin
            if (frame_count[0]) food <= next_food;   // new food every 2 frames
          end else begin
            food  <= random;                         // seed the slow-down sequence
            step  <= 4'd1;
            state <= SLOWING;
          end

        default:                                     // SLOWING
          if (move_now) begin
            if (step == 4'd11) begin
              state <= RESULT;                       // stop here
            end else begin
              food <= next_food;
              step <= step + 4'd1;
            end
          end
      endcase
    end
  end

  // Audio uses the existing pixel rows. At 12 MHz each row takes
  // 160 * 34 clocks. Bits 0 and 1 give roughly 1103 Hz and 551 Hz.
  // Latch one short tick on each roulette step, including the release.
  // On landing, play three low frames, one silent frame, three high frames.
  reg tick;
  reg [2:0] chime;
  always @(posedge clk) begin
    if (!rst_n) begin
      tick <= 1'b0;
      chime <= 3'd0;
    end else if (frame_start) begin
      tick <= (state == SPINNING && (spin_off || frame_count[0])) ||
              (state == SLOWING && move_now && step != 4'd11);
      if (state == SLOWING && move_now && step == 4'd11)
        chime <= 3'd7;
      else if (spin_on || chime == 3'd0)
        chime <= 3'd0;
      else
        chime <= chime - 1'b1;
    end
  end

  // Invert the chime phases so row 79 is quiet across the frame header.
  // Register the pin to avoid glitches when multiple row bits change.
  reg audio;
  always @(posedge clk)
    audio <= rst_n && ((tick && py < 7'd16 && py[0]) ||
                       (chime > 3'd4 && !py[1]) ||
                       (chime > 3'd0 && chime < 3'd4 && !py[0]));

  assign uio_out = {audio, 7'b0};
  assign uio_oe  = {ena, 7'b0};

  reg [1:0] screen_mode;
  always @(*) begin
    case (state)
      LOCKED:   screen_mode = 2'd0;
      HELLO:    screen_mode = 2'd1;
      RESULT:   screen_mode = 2'd3;
      default:  screen_mode = 2'd2;   // spinning or slowing
    endcase
  end

  screen scr (
      .px   (px),
      .py   (py),
      .mode (screen_mode),
      .food (food),
      .blink(frame_count[3]),
      .color(color)
  );

  // List all unused inputs to prevent warnings
  wire _unused = &{uio_in, 1'b0};

endmodule
