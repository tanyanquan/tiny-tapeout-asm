// SPDX-License-Identifier: Apache-2.0
// From test/ after mkdir -p sim_build: iverilog -g2012 -s switches_tb -o sim_build/switches.vvp switches_tb.sv ../src/*.v
//             vvp sim_build/switches.vvp
// RTL only. Shorten the frame interval while preserving the counter phase.
`timescale 1ns/1ps
module switches_tb;
  reg clk = 0, rst_n = 0;
  reg [7:0] ui = 0;
  always #5 clk = ~clk;
  tt_um_huiting_dinner_roulette dut (
    .clk(clk), .rst_n(rst_n), .ena(1'b1), .ui_in(ui), .uio_in(8'b0),
    .uo_out(), .uio_out(), .uio_oe()
  );
  wire [7:0] code = {1'b0, dut.SECRET_CODE};
  wire [7:0] spin = code | 8'h80;

  integer foods, period;
  task reset;
    begin
      rst_n = 0; ui = 0;
      repeat (4) @(negedge clk);
      if (dut.state !== dut.LOCKED) $fatal(1, "Reset failed");
      rst_n = 1;
    end
  endtask

  // Pulse at the exact sampling edge after the two input flops. Changing
  // 'after_sample' lets us present a one-clock glitch instead of a held input.
  task frame(input [7:0] sampled, input [7:0] after_sample);
    begin
      repeat (period - 3) @(negedge clk);
      ui = sampled; @(negedge clk);
      ui = after_sample; @(negedge clk);
      force dut.frame_start = 1'b1;
      @(negedge clk);
      force dut.frame_start = 1'b0;
    end
  endtask

  task check_state(input [2:0] wanted);
    if (dut.state !== wanted)
      $fatal(1, "At %0t expected state %0d, got %0d", $time, wanted, dut.state);
  endtask

  integer hold, elapsed;
  reg [13:0] seen = 0;
  integer seed;
  initial begin
    force dut.frame_start = 1'b0;
    reset;
    foods = dut.last_food + 1;
    // 25,600 pixel bytes and one RAMWR, 17 clocks per byte.
    period = 12 * foods + (25601 * 17) % foods;
    frame(code ^ 1, code ^ 1);
    frame(code, code ^ 2); check_state(dut.LOCKED);
    frame(code ^ 2, code ^ 2); check_state(dut.LOCKED);
    frame(code, code); check_state(dut.LOCKED);
    frame(code, code); check_state(dut.HELLO);
    frame(spin, code); check_state(dut.HELLO);
    frame(code, code); check_state(dut.HELLO);
    frame(spin, spin); check_state(dut.HELLO);
    frame(spin, spin); check_state(dut.SPINNING);
    frame(code, spin); check_state(dut.SPINNING);
    frame(spin, spin); check_state(dut.SPINNING);
    $display("PASS: isolated code matches and S8 glitches rejected");

    for (hold = 0; hold < foods; hold = hold + 1) begin
      reset;
      frame(spin, spin); check_state(dut.LOCKED);
      frame(spin, spin); check_state(dut.HELLO);
      frame(spin, spin); check_state(dut.SPINNING);
      repeat (hold) frame(spin, spin);
      frame(code, code); check_state(dut.SPINNING);
      seed = (dut.random + period - 1) % foods;
      frame(code, code); check_state(dut.SLOWING);
      if (dut.food !== seed) $fatal(1, "Incorrect release sample");
      elapsed = 0;
      while (dut.state === dut.SLOWING && elapsed < 45) begin
        frame(code, code);
        elapsed = elapsed + 1;
      end
      check_state(dut.RESULT);
      if (elapsed < 37 || elapsed > 44 || dut.food !== (seed + 10) % foods)
        $fatal(1, "Incorrect slowdown or final food");
      seen[dut.food] = 1;
    end
    if (seen !== (1 << foods) - 1) $fatal(1, "Missing results, got mask %h", seen);
    $display("PASS: S8 held at unlock, qualified release and all %0d foods", foods);
    $finish;
  end
endmodule
