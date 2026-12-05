![](../../workflows/gds/badge.svg) ![](../../workflows/docs/badge.svg) ![](../../workflows/test/badge.svg)

# Dinner Roulette

A Tiny Tapeout chip (GF180, 1 tile) that picks what to have for dinner from
12 favourites and shows it on a 0.96" colour screen, with pixel-art food. It starts locked:
setting switches 1-7 to the secret code unlocks it, then switch 8 spins the
roulette. An optional speaker ticks with the wheel and plays a rising two-note
chime when it lands. The LCD works with no audio module attached.

![What the screen shows](docs/screens.png)

## Files

| File | What it is |
|------|------------|
| `src/project.v` | The top level: secret code, the roulette and its slow-down. **The secret code is set here.** |
| `src/lcd_driver.v` | Wakes the screen up and streams every pixel to it over SPI. |
| `src/screen.v` | Works out the colour of each pixel: picture on the left, 3 lines of text on the right. |
| `src/assets.v` | The built-in pixel art, font and text. **Generated, don't edit by hand.** |
| `tools/make_assets.py` | **Change foods, pixel art, colours and messages here**, then run it to regenerate `src/assets.v`. |
| `test/test.py` | Automatic tests (run by GitHub on every push). |
| `test/preview.py` | Makes pictures of the screen from the simulated chip. |

## Changing the foods or messages

1. Edit the lists at the top of `tools/make_assets.py`. Each food has a name
   (2 lines of up to 7 characters, split with `|`), 3 colours and a 16x16
   picture drawn with `.` `1` `2` `3`. You can have 2 to 14 foods, but each
   one takes chip space: rerun the 1×1 layout checks after making changes.
2. Run `python3 tools/make_assets.py`. It rewrites `src/assets.v` and saves
   `docs/icons_preview.png` so you can check your drawings.
3. Commit and push both files.

## Changing the secret code

Change `SECRET_CODE` in `src/project.v` (1-127). The tests read it from
there. Remember that Tiny Tapeout projects are public, so anyone who reads
the code can see it.

## Running the tests on your own computer (optional)

You need Icarus Verilog, Python 3, `pip install -r test/requirements.txt pillow`.

```sh
cd test
mkdir -p sim_build
iverilog -g2012 -s switches_tb -o sim_build/switches.vvp switches_tb.sv ../src/*.v
vvp sim_build/switches.vvp                # quick RTL switch and outcome checks
make -B                                   # full LCD and gameplay tests
make -B COCOTB_TEST_MODULES=preview       # pictures in test/preview/
```

## Hardware

* Muse Lab PMOD-LCD-0.96 (ST7735S, 160x80 IPS) across **both rows**
  of the output Pmod header. Power off before fitting it. Align ground and
  3.3 V and check that RESET# is opposite SCK on the second row.
  See the [module schematic](https://github.com/wuxx/icesugar/blob/master/schematic/pmod-lcd-0.96-v1.0.pdf).
* Optional [TT Audio Pmod](https://github.com/MichaelBell/tt-audio-pmod)
  on the **bidirectional** header. Only `uio[7]` is driven. Leave the
  downstream connector empty and keep QSPI modules off this header.
  Start at low volume. Never drive a bare speaker from a GPIO.
* Clock: 12 MHz.

The screen set-up commands come from Muse Lab's open-source example for the
same module: <https://github.com/wuxx/icesugar/tree/master/src/basic/verilog/pmod-lcd-0.96>

## About Tiny Tapeout

Tiny Tapeout is an educational project that aims to make it easier and
cheaper than ever to get your digital and analog designs manufactured on a
real chip. To learn more and get started, visit https://tinytapeout.com.
