/*
 * Copyright (c) 2026 Yang Hui Ting
 * SPDX-License-Identifier: Apache-2.0
 *
 * screen - decides the colour of every pixel.
 *
 * The chip has no picture memory: the LCD driver asks "what colour is pixel
 * (px, py)?" and this module works it out on the spot from the current
 * screen mode, the food being shown and the built-in art/text in assets.v.
 *
 * Layout of the 160 x 80 screen:
 *
 *    x: 4         68  72                       156  160
 *       +----------+   +---------------------------+
 *       |  16x16   |   | line 0  (title)    y 10   |
 *       |  icon    |   | line 1  (name)     y 34   |
 *       |  drawn   |   | line 2  (name)     y 52   |
 *       |  4x big  |   +---------------------------+
 *       +----------+  y 8..71
 *
 * Text is the 5x7 font drawn 2x big: each character is 12 pixels wide
 * (10 for the letter + 2 gap) and 14 pixels tall, 7 characters per line.
 */

`default_nettype none

module screen (
    input  wire [7:0]  px,
    input  wire [6:0]  py,
    input  wire [1:0]  mode,     // see MODE_* below
    input  wire [3:0]  food,     // which food to show (spin / result)
    input  wire        blink,    // toggles a few times a second
    output reg  [15:0] color
);

  localparam [1:0] MODE_LOCKED = 2'd0,
                   MODE_HELLO  = 2'd1,
                   MODE_SPIN   = 2'd2,
                   MODE_RESULT = 2'd3;

  // Icons 0..13 are foods, 14 is the padlock, 15 is the heart (see assets.v).
  localparam [3:0] ICON_LOCK = 4'd14, ICON_HEART = 4'd15;

  // Text line numbers in string_rom (see tools/make_assets.py).
  localparam [5:0] STR_LOCKED = 6'd1,    // 3 lines: 1, 2, 3
                   STR_HELLO  = 6'd4,    // 3 lines: 4, 5, 6
                   STR_SPIN   = 6'd7,
                   STR_RESULT = 6'd8,
                   STR_FOODS  = 6'd9;    // 2 lines per food

  // Colours from assets.v
  wire [15:0] col_background, col_text, col_locked_title, col_hello_title,
              col_spin_title, col_border_a, col_border_b;
  screen_constants constants (
      .col_background  (col_background),
      .col_text        (col_text),
      .col_locked_title(col_locked_title),
      .col_hello_title (col_hello_title),
      .col_spin_title  (col_spin_title),
      .col_border_a    (col_border_a),
      .col_border_b    (col_border_b)
  );

  // -----------------------------------------------------------------------
  // Icon: 16x16 art at x 4..67, y 8..71, each art pixel is 4x4 screen pixels
  // -----------------------------------------------------------------------
  wire [7:0] icon_dx = px - 8'd4;
  wire [6:0] icon_dy = py - 7'd8;
  wire       in_icon = (px >= 8'd4) && (px < 8'd68) && (py >= 7'd8) && (py < 7'd72);

  reg  [3:0] icon_id;
  always @(*) begin
    case (mode)
      MODE_LOCKED: icon_id = ICON_LOCK;
      MODE_HELLO:  icon_id = ICON_HEART;
      default:     icon_id = food;
    endcase
  end

  wire [1:0] icon_pix;        // 0 = background, 1..3 = colour number
  icon_rom icons (
      .icon(icon_id),
      .row (icon_dy[5:2]),
      .col (icon_dx[5:2]),
      .pix (icon_pix)
  );

  wire [15:0] icon_color;
  icon_palette palette (
      .icon (icon_id),
      .idx  (icon_pix),
      .color(icon_color)
  );

  // -----------------------------------------------------------------------
  // Text: 3 lines on the right, x 72..155
  // -----------------------------------------------------------------------
  // Characters are 12 pixels wide = 3 groups of 4 pixels. px[7:2] says
  // which group of 4 we're in; groups 18..38 are the text area (x 72..155).
  reg       in_textx;
  reg [2:0] char_pos;   // which character, 0..6
  reg [1:0] third;      // which third of the character, 0..2
  always @(*) begin
    case (px[7:2])
      6'd18: {in_textx, char_pos, third} = {1'b1, 3'd0, 2'd0};
      6'd19: {in_textx, char_pos, third} = {1'b1, 3'd0, 2'd1};
      6'd20: {in_textx, char_pos, third} = {1'b1, 3'd0, 2'd2};
      6'd21: {in_textx, char_pos, third} = {1'b1, 3'd1, 2'd0};
      6'd22: {in_textx, char_pos, third} = {1'b1, 3'd1, 2'd1};
      6'd23: {in_textx, char_pos, third} = {1'b1, 3'd1, 2'd2};
      6'd24: {in_textx, char_pos, third} = {1'b1, 3'd2, 2'd0};
      6'd25: {in_textx, char_pos, third} = {1'b1, 3'd2, 2'd1};
      6'd26: {in_textx, char_pos, third} = {1'b1, 3'd2, 2'd2};
      6'd27: {in_textx, char_pos, third} = {1'b1, 3'd3, 2'd0};
      6'd28: {in_textx, char_pos, third} = {1'b1, 3'd3, 2'd1};
      6'd29: {in_textx, char_pos, third} = {1'b1, 3'd3, 2'd2};
      6'd30: {in_textx, char_pos, third} = {1'b1, 3'd4, 2'd0};
      6'd31: {in_textx, char_pos, third} = {1'b1, 3'd4, 2'd1};
      6'd32: {in_textx, char_pos, third} = {1'b1, 3'd4, 2'd2};
      6'd33: {in_textx, char_pos, third} = {1'b1, 3'd5, 2'd0};
      6'd34: {in_textx, char_pos, third} = {1'b1, 3'd5, 2'd1};
      6'd35: {in_textx, char_pos, third} = {1'b1, 3'd5, 2'd2};
      6'd36: {in_textx, char_pos, third} = {1'b1, 3'd6, 2'd0};
      6'd37: {in_textx, char_pos, third} = {1'b1, 3'd6, 2'd1};
      6'd38: {in_textx, char_pos, third} = {1'b1, 3'd6, 2'd2};
      default: {in_textx, char_pos, third} = 6'd0;
    endcase
  end

  // Font column 0..5 (each is 2 pixels wide); column 5 is the gap.
  wire [2:0] font_col = {third, px[1]};

  // Which line are we on, and which font row (0..6)?
  wire [6:0] dy0 = py - 7'd10;
  wire [6:0] dy1 = py - 7'd34;
  wire [6:0] dy2 = py - 7'd52;
  reg  [1:0] line;      // 0..2, 3 = not on a text line
  reg  [2:0] font_row;
  always @(*) begin
    if (py >= 7'd10 && py < 7'd24) begin
      line = 2'd0; font_row = dy0[3:1];
    end else if (py >= 7'd34 && py < 7'd48) begin
      line = 2'd1; font_row = dy1[3:1];
    end else if (py >= 7'd52 && py < 7'd66) begin
      line = 2'd2; font_row = dy2[3:1];
    end else begin
      line = 2'd3; font_row = 3'd0;
    end
  end

  // Which text goes on this line?
  wire [5:0] food_line = STR_FOODS + {1'b0, food, 1'b0} + {5'd0, line[1]};
  reg  [5:0] str_id;
  always @(*) begin
    case (mode)
      MODE_LOCKED: str_id = STR_LOCKED + {4'd0, line};
      MODE_HELLO:  str_id = STR_HELLO + {4'd0, line};
      MODE_SPIN:   str_id = (line == 2'd0) ? STR_SPIN : food_line;
      default:     str_id = (line == 2'd0) ? STR_RESULT : food_line;
    endcase
  end

  wire [5:0] ch;
  string_rom strings (
      .id (str_id),
      .pos(char_pos),
      .ch (ch)
  );

  wire [4:0] font_bits;
  font_rom font (
      .ch  (ch),
      .row (font_row),
      .bits(font_bits)
  );

  wire text_pixel = in_textx && (line != 2'd3) && (font_col < 3'd5) &&
                    font_bits[3'd4 - font_col];

  reg [15:0] title_color;
  always @(*) begin
    case (mode)
      MODE_LOCKED: title_color = col_locked_title;
      MODE_HELLO:  title_color = col_hello_title;
      default:     title_color = col_spin_title;
    endcase
  end

  // -----------------------------------------------------------------------
  // Blinking border on the result screen
  // -----------------------------------------------------------------------
  wire on_border = (px < 8'd3) || (px > 8'd156) || (py < 7'd3) || (py > 7'd76);
  wire show_border = (mode == MODE_RESULT) && on_border;

  // -----------------------------------------------------------------------
  // Put it together: text on top, then icon, then border, then background
  // -----------------------------------------------------------------------
  always @(*) begin
    if (text_pixel)
      color = (line == 2'd0) ? title_color : col_text;
    else if (in_icon && icon_pix != 2'd0)
      color = icon_color;
    else if (show_border)
      color = blink ? col_border_a : col_border_b;
    else
      color = col_background;
  end

  // Bits that are calculated but not needed (keeps the linter quiet)
  wire _unused = &{icon_dx[7:6], icon_dx[1:0], icon_dy[6], icon_dy[1:0],
                   dy0[6:4], dy0[0], dy1[6:4], dy1[0], dy2[6:4], dy2[0], 1'b0};

endmodule
