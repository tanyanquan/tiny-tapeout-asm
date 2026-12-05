# SPDX-FileCopyrightText: © 2026 Yang Hui Ting
# SPDX-License-Identifier: Apache-2.0
#
# Tests for Dinner Roulette. The testbench (tb.v) has a pretend screen that
# keeps a copy of the picture the chip draws; these tests look at it.

import os
import re
import sys

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import ClockCycles, Timer, with_timeout

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "tools"))
import make_assets as A  # noqa: E402  (the food list, art and colours)

W, H = 160, 80
CLOCK_NS = 84                     # ~12 MHz, like on the real board

# Read the secret code from src/project.v, so it only needs changing there.
with open(os.path.join(os.path.dirname(__file__), "..", "src", "project.v")) as _f:
    SECRET_CODE = int(re.search(r"SECRET_CODE\s*=\s*7'd(\d+)", _f.read()).group(1))
GATE_LEVEL = os.environ.get("GATES") == "yes"

# The setup bytes the chip must send before drawing: a software reset, then
# exactly the sequence from Muse Lab's working example for this screen.
EXPECTED_SETUP = (
    [("C", 0x01), ("C", 0x11),
     ("C", 0xB1), ("D", 0x05), ("D", 0x3C), ("D", 0x3C),
     ("C", 0xB2), ("D", 0x05), ("D", 0x3C), ("D", 0x3C),
     ("C", 0xB3), ("D", 0x05), ("D", 0x3C), ("D", 0x3C), ("D", 0x05), ("D", 0x3C), ("D", 0x3C),
     ("C", 0xB4), ("D", 0x03),
     ("C", 0xC0), ("D", 0xAB), ("D", 0x0B), ("D", 0x04),
     ("C", 0xC1), ("D", 0xC5),
     ("C", 0xC2), ("D", 0x0D), ("D", 0x00),
     ("C", 0xC3), ("D", 0x8D), ("D", 0x6A),
     ("C", 0xC4), ("D", 0x8D), ("D", 0xEE),
     ("C", 0xC5), ("D", 0x0F),
     ("C", 0xE0)] + [("D", b) for b in (0x07, 0x0E, 0x08, 0x07, 0x10, 0x07, 0x02, 0x07,
                                        0x09, 0x0F, 0x25, 0x36, 0x00, 0x08, 0x04, 0x10)] +
    [("C", 0xE1)] + [("D", b) for b in (0x0A, 0x0D, 0x08, 0x07, 0x0F, 0x07, 0x02, 0x07,
                                        0x09, 0x0F, 0x25, 0x35, 0x00, 0x09, 0x04, 0x10)] +
    [("C", 0xFC), ("D", 0x80),
     ("C", 0x3A), ("D", 0x05),
     ("C", 0x36), ("D", 0x78),
     ("C", 0x21),
     ("C", 0x29),
     ("C", 0x2A), ("D", 0x00), ("D", 0x01), ("D", 0x00), ("D", 0xA0),
     ("C", 0x2B), ("D", 0x00), ("D", 0x1A), ("D", 0x00), ("D", 0x69)]
)


# ---------------------------------------------------------------------------
# helpers
# ---------------------------------------------------------------------------
async def start(dut):
    cocotb.start_soon(Clock(dut.clk, CLOCK_NS, unit="ns", impl="gpi").start())
    dut.ena.value = 0
    dut.ui_in.value = 0
    dut.uio_in.value = 0
    dut.rst_n.value = 0
    await ClockCycles(dut.clk, 4)
    assert int(dut.uio_oe.value) == 0, "deselected chip must release the audio pin"
    dut.ena.value = 1
    await ClockCycles(dut.clk, 6)
    assert int(dut.uio_oe.value) == 0x80 and int(dut.uio_out.value) == 0
    assert int(dut.uo_out.value[7:4]) == 0, "all four RESET# outputs must assert"
    dut.rst_n.value = 1


async def wait_frames(dut, n):
    """Return audio pin edge counts for n complete pictures."""
    edges = []
    for _ in range(n):
        # Includes the initial ~0.55 s setup. Fail cleanly on a stuck bus.
        await with_timeout(dut.lcd_model.frame_tick.value_change, 1, "sec")
        await Timer(1, unit="ns")
        assert int(dut.uio_oe.value) == 0x80 and int(dut.uio_out.value) == 0
        edges.append(int(dut.frame_edges.value))
    return edges


async def screen(dut):
    """Return the picture currently on the pretend screen (list of RGB565)."""
    dut.lcd_model.snapshot.value = 1
    await Timer(1, unit="ns")
    dut.lcd_model.snapshot.value = 0
    await Timer(1, unit="ns")
    with open("snapshot.hex") as fh:
        return [int(ln.split("//")[0], 16) for ln in fh if ln.split("//")[0].strip()]


def icon_pixel_xy(r, c):
    """Screen position of the middle of art pixel (row r, column c)."""
    return 4 + 4 * c + 1, 8 + 4 * r + 1


def icon_matches(pic, icon):
    """True if every art pixel of the icon is on the screen."""
    bg = A.rgb565(A.BACKGROUND)
    for r, row in enumerate(icon["art"]):
        for c, ch in enumerate(row):
            x, y = icon_pixel_xy(r, c)
            want = bg if ch == "." else A.rgb565(icon["colors"][int(ch) - 1])
            if pic[y * W + x] != want:
                return False
    return True


def which_food(pic):
    """Return the index of the food whose icon is on screen, or None."""
    for i, f in enumerate(A.FOODS):
        if icon_matches(pic, f):
            return i
    return None


def check_title(pic, text, color):
    """Compare every glyph and space. HMMM... and TONIGHT share a colour."""
    for row in range(7):
        bits = "".join(A.FONT[c].split("|")[row] + "." for c in A.center(text))
        expected = [A.rgb565(color if b == "#" else A.BACKGROUND) for b in bits for _ in range(2)]
        for y in (10 + 2 * row, 11 + 2 * row):
            assert pic[y * W + 72:y * W + 156] == expected, f"{text!r}, row {y}"


# ---------------------------------------------------------------------------
# tests
# ---------------------------------------------------------------------------
@cocotb.test()
async def test_setup_sequence(dut):
    """The chip wakes the screen up with the right commands and window."""
    await start(dut)
    assert await wait_frames(dut, 1) == [0], "audio during LCD setup or lock"

    with open("spi_setup_log.txt") as fh:
        got = [(k, int(v, 16)) for k, v in (ln.split() for ln in fh if ln.strip())]
    assert got == EXPECTED_SETUP, "setup bytes differ from the Muse Lab example"
    assert int(dut.lcd_model.xs.value) == 1 and int(dut.lcd_model.xe.value) == 160
    assert int(dut.lcd_model.ys.value) == 26 and int(dut.lcd_model.ye.value) == 105
    assert int(dut.lcd_model.bad_pixels.value) == 0
    assert int(dut.lcd_model.pixel_writes.value) == W * H

    # the datasheet wants 120 ms after a reset and after waking up
    t0 = float(dut.lcd_model.t_swreset.value)
    t1 = float(dut.lcd_model.t_slpout.value)
    t2 = float(dut.lcd_model.t_after_slpout.value)
    low = float(dut.lcd_model.t_reset_low.value)
    high = float(dut.lcd_model.t_reset_high.value)
    assert int(dut.uo_out.value[7:4]) == 15, "all four RESET# outputs must release"
    assert high - low >= 30e6, "expected one blank frame with RESET# low"
    assert t0 - high >= 120e6, "SWRESET too soon after hardware reset"
    dut._log.info(f"waits: {(t1 - t0) / 1e6:.1f} ms, {(t2 - t1) / 1e6:.1f} ms")
    assert t1 - t0 >= 120e6 and t2 - t1 >= 120e6


@cocotb.test()
async def test_lock_and_unlock(dut):
    """Padlock until the secret code is set, then the hello screen."""
    await start(dut)
    await wait_frames(dut, 1)
    pic = await screen(dut)
    assert icon_matches(pic, A.LOCK_ICON), "padlock at start"
    check_title(pic, A.LOCKED_LINES[0], A.LOCKED_TITLE)

    # wrong codes keep it locked
    for wrong in (0, SECRET_CODE ^ 1, SECRET_CODE ^ 64, 127 if SECRET_CODE != 127 else 1):
        dut.ui_in.value = wrong
        await wait_frames(dut, 2)
        assert icon_matches(await screen(dut), A.LOCK_ICON), f"still locked with code {wrong}"

    # Change well inside a frame to avoid a race at the sampling boundary.
    # A correct code spanning just one frame_start must not latch an unlock.
    await Timer(1, unit="us")
    dut.ui_in.value = SECRET_CODE
    await wait_frames(dut, 1)
    await Timer(1, unit="us")
    dut.ui_in.value = 0
    await wait_frames(dut, 2)
    assert icon_matches(await screen(dut), A.LOCK_ICON), "transient code unlocked"

    dut.ui_in.value = SECRET_CODE
    await wait_frames(dut, 3)
    pic = await screen(dut)
    assert icon_matches(pic, A.HEART_ICON), "hello screen"
    check_title(pic, A.HELLO_LINES[0], A.HELLO_TITLE)

    # and it stays unlocked if the switches move again
    dut.ui_in.value = 0
    await wait_frames(dut, 2)
    assert icon_matches(await screen(dut), A.HEART_ICON), "hello screen after switches moved"

    # A high sampled only once must not start a spin.
    await Timer(1, unit="us")
    dut.ui_in.value = 0x80
    await wait_frames(dut, 1)
    await Timer(1, unit="us")
    dut.ui_in.value = 0
    await wait_frames(dut, 2)
    assert icon_matches(await screen(dut), A.HEART_ICON), "transient S8 started a spin"


@cocotb.test()
async def test_spin(dut):
    """Spinning shows foods; letting go lands on one, with a blinking border."""
    await start(dut)
    await wait_frames(dut, 1)
    dut.ui_in.value = SECRET_CODE
    assert await wait_frames(dut, 3) == [0] * 3, "audio before spin"

    results = []
    # Keep the gate-level run to one complete spin, including the result.
    holds = (300_123,) if GATE_LEVEL else (300_123, 1_700_777, 905_311)
    for n, hold_ns in enumerate(holds):
        dut.ui_in.value = SECRET_CODE | 0x80          # switch 8 on
        seen = set()
        ticks = []
        for _ in range(8):
            ticks.extend(await wait_frames(dut, 1))
            seen.add(which_food(await screen(dut)))
        assert set(ticks) == {0, 16} and ticks.count(16) >= 2, ticks
        assert len(seen - {None}) >= min(3, len(A.FOODS)), "foods should change while spinning"
        await Timer(hold_ns, unit="ns")               # vary when we let go

        dut.ui_in.value = SECRET_CODE                 # switch 8 off
        edges = await wait_frames(dut, 52)            # ~2 s to slow down
        # Row-derived tones have 16 transitions per tick, then a low note,
        # a silent frame and a high note. Allow for the release sampling phase.
        assert 40 in edges, "no result chime"
        onset = edges.index(40)
        assert set(edges[:onset]) <= {0, 16} and edges[:onset].count(16) >= 11, edges
        assert edges[onset:onset + 7] == [40, 40, 40, 0, 80, 80, 80], edges
        assert not any(edges[onset + 7:]), "chime did not stop"
        pic = await screen(dut)
        food = which_food(pic)
        assert food is not None, "a food icon should be on screen"
        check_title(pic, A.RESULT_HEADER, A.SPIN_TITLE)
        border = pic[1 * W + 1]
        assert border in (A.rgb565(A.BORDER_A), A.rgb565(A.BORDER_B)), "border"
        # Eight frames always flip the border phase, leaving the food intact.
        assert await wait_frames(dut, 8) == [0] * 8, "result should stay quiet"
        later = await screen(dut)
        assert which_food(later) == food
        assert {border, later[W + 1]} == {A.rgb565(A.BORDER_A), A.rgb565(A.BORDER_B)}
        results.append(A.FOODS[food]["name"])
        dut._log.info(f"spin {n + 1}: {A.FOODS[food]['name'].replace('|', ' ')}")

    dut._log.info(f"results: {results}")
