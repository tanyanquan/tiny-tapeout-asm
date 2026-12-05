`default_nettype none
`timescale 1ns / 1ps

/* Testbench: the chip plus a pretend LCD screen (st7735_model below) that
   listens to the chip's SPI pins and keeps a picture of what a real screen
   would show. The cocotb tests in test.py look at that picture.
*/
module tb ();

  // Dump the signals to a FST file only when asked (make WAVES=1), since a
  // full screen refresh is ~500k clock cycles.
  initial begin
    if ($test$plusargs("waves")) begin
      $dumpfile("tb.fst");
      $dumpvars(0, tb);
    end
    #1;
  end

  // Wire up the inputs and outputs:
  reg clk;
  reg rst_n;
  reg ena;
  reg [7:0] ui_in;
  reg [7:0] uio_in;
  wire [7:0] uo_out;
  wire [7:0] uio_out;
  wire [7:0] uio_oe;
`ifdef GL_TEST
  wire VPWR = 1'b1;
  wire VGND = 1'b0;
`endif

  tt_um_huiting_dinner_roulette user_project (

      // Include power ports for the Gate Level test:
`ifdef GL_TEST
      .VPWR(VPWR),
      .VGND(VGND),
`endif

      .ui_in  (ui_in),    // Dedicated inputs
      .uo_out (uo_out),   // Dedicated outputs
      .uio_in (uio_in),   // IOs: Input path
      .uio_out(uio_out),  // IOs: Output path
      .uio_oe (uio_oe),   // IOs: Enable path (active high: 0=input, 1=output)
      .ena    (ena),      // enable - goes high when design is selected
      .clk    (clk),      // clock
      .rst_n  (rst_n)     // not reset
  );


  // RESET# is opposite SCK on the second row of the MuseLab module.
  st7735_model lcd_model (
      .cs_n(uo_out[0]),
      .mosi(uo_out[1]),
      .dc  (uo_out[2]),
      .sck (uo_out[3]),
      .reset_n(uo_out[7])
  );

  // Count both edges on the audio pin between completed LCD frames.
  // This also works with a gate-level netlist and arbitrary clock phase.
  integer audio_edges = 0, frame_edges = 0;
  always @(uio_out[7]) if (rst_n) audio_edges = audio_edges + 1;
  always @(negedge rst_n) audio_edges = 0;
  always @(lcd_model.frame_tick) begin
    frame_edges = audio_edges;
    audio_edges = 0;
  end

endmodule


// A simple model of the ST7735S screen controller: understands the
// commands the chip uses and stores the 160x80 picture in fb.
module st7735_model (
    input wire reset_n,
    input wire cs_n,
    input wire sck,
    input wire mosi,
    input wire dc
);
  localparam integer W = 160, H = 80;

  reg [15:0] fb [0:W*H-1];   // picture, index = y * 160 + x
  reg [7:0]  shift_in;
  integer    nbits = 0;
  reg [7:0]  cmd = 8'h00;
  integer    nargs = 0;
  integer    xs = 0, xe = 0, ys = 0, ye = 0;   // window from CASET / RASET
  integer    cx = 0, cy = 0;                   // write position
  reg        have_high = 1'b0;
  reg [7:0]  high_byte;
  integer    frames_done = 0;
  integer    setup_bytes = 0;    // command/data bytes outside pixel writes
  integer    pixel_writes = 0;
  integer    bad_pixels = 0;     // pixels written outside the 160x80 area
  reg        frame_tick = 1'b0;  // toggles at the end of every full picture
  reg        dump_en = 1'b0;     // set from the test to save frame_NNNN.hex
  reg [8*64:1] fname;
  integer    log_fd;
  integer    i;
  realtime   t_swreset = 0, t_slpout = 0, t_after_slpout = 0;
  realtime   t_reset_low = 0, t_reset_high = 0;

  always @(negedge reset_n) begin
    t_reset_low = $realtime;
    nbits = 0;
    have_high = 1'b0;
    cmd = 8'h00;
  end
  always @(posedge reset_n) t_reset_high = $realtime;

  initial begin
    for (i = 0; i < W * H; i = i + 1) fb[i] = 16'h0000;
    log_fd = $fopen("spi_setup_log.txt", "w");
  end

  // the test pulses this to save the current picture to snapshot.hex
  reg snapshot = 1'b0;
  always @(posedge snapshot) $writememh("snapshot.hex", fb);

  // raising chip select restarts the byte
  always @(posedge cs_n) nbits = 0;

  always @(posedge sck) begin
    if (reset_n && !cs_n) begin
      shift_in = {shift_in[6:0], mosi};
      nbits = nbits + 1;
      if (nbits == 8) begin
        nbits = 0;
        got_byte(dc, shift_in);
      end
    end
  end

  task got_byte(input is_data, input [7:0] b);
    integer px, py;
    begin
      if (!is_data) begin
        cmd = b;
        nargs = 0;
        have_high = 1'b0;
        if (b == 8'h2C) begin
          cx = xs;
          cy = ys;
        end else begin
          $fdisplay(log_fd, "C %02x", b);
          setup_bytes = setup_bytes + 1;
          if (b == 8'h01) t_swreset = $realtime;
          else if (b == 8'h11) t_slpout = $realtime;
          else if (t_after_slpout == 0 && t_slpout != 0) t_after_slpout = $realtime;
        end
      end else if (cmd == 8'h2C) begin
        if (!have_high) begin
          high_byte = b;
          have_high = 1'b1;
        end else begin
          have_high = 1'b0;
          px = cx - 1;        // visible area starts at column 1, row 26
          py = cy - 26;
          if (px >= 0 && px < W && py >= 0 && py < H)
            fb[py * W + px] = {high_byte, b};
          else
            bad_pixels = bad_pixels + 1;
          pixel_writes = pixel_writes + 1;
          cx = cx + 1;
          if (cx > xe) begin
            cx = xs;
            cy = cy + 1;
            if (cy > ye) begin
              cy = ys;
              frames_done = frames_done + 1;
              if (dump_en) begin
                $sformat(fname, "frame_%04d.hex", frames_done);
                $writememh(fname, fb);
              end
              frame_tick = ~frame_tick;
            end
          end
        end
      end else begin
        $fdisplay(log_fd, "D %02x", b);
        setup_bytes = setup_bytes + 1;
        case (cmd)
          8'h2A: case (nargs)
                   0: xs = b << 8;  1: xs = xs | b;
                   2: xe = b << 8;  3: xe = xe | b;
                   default: ;
                 endcase
          8'h2B: case (nargs)
                   0: ys = b << 8;  1: ys = ys | b;
                   2: ye = b << 8;  3: ye = ye | b;
                   default: ;
                 endcase
          default: ;
        endcase
        nargs = nargs + 1;
      end
      if (!is_data || cmd != 8'h2C) $fflush(log_fd);
    end
  endtask

endmodule
