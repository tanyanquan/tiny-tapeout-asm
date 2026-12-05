# SPDX-FileCopyrightText: © 2026 Yang Hui Ting
# SPDX-License-Identifier: Apache-2.0
#
# Makes pictures of what the screen will show, straight from the simulated
# chip:   make -B COCOTB_TEST_MODULES=preview
# Output: preview/*.png and preview/roulette.gif

import glob
import os
import re

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import ClockCycles, Timer
from PIL import Image, ImageDraw

W, H = 160, 80
with open(os.path.join(os.path.dirname(__file__), "..", "src", "project.v")) as _f:
    SECRET_CODE = int(re.search(r"SECRET_CODE\s*=\s*7'd(\d+)", _f.read()).group(1))
OUT = "preview"
SCALE = 4


def load_frame(path):
    with open(path) as fh:
        vals = [int(ln.split("//")[0], 16) for ln in fh if ln.split("//")[0].strip()]
    img = Image.new("RGB", (W, H))
    px = img.load()
    for i, v in enumerate(vals[: W * H]):
        r, g, b = (v >> 11) & 31, (v >> 5) & 63, v & 31
        px[i % W, i // W] = (r * 255 // 31, g * 255 // 63, b * 255 // 31)
    return img


def framed(img):
    """Draw the screen bigger, inside a black module border."""
    big = img.resize((W * SCALE, H * SCALE), Image.NEAREST)
    pad = 14
    out = Image.new("RGB", (big.width + 2 * pad, big.height + 2 * pad), (18, 18, 20))
    ImageDraw.Draw(out).rounded_rectangle(
        [2, 2, out.width - 3, out.height - 3], radius=10, outline=(60, 60, 66), width=2)
    out.paste(big, (pad, pad))
    return out


@cocotb.test()
async def make_preview(dut):
    os.makedirs(OUT, exist_ok=True)
    for f in glob.glob("frame_*.hex"):
        os.remove(f)

    cocotb.start_soon(Clock(dut.clk, 84, unit="ns", impl="gpi").start())
    dut.ena.value = 1
    dut.ui_in.value = 0
    dut.uio_in.value = 0
    dut.rst_n.value = 0
    await ClockCycles(dut.clk, 10)
    dut.rst_n.value = 1
    dut.lcd_model.dump_en.value = 1

    async def frames(n):
        names = []
        for _ in range(n):
            await dut.lcd_model.frame_tick.value_change
            await Timer(1, unit="ns")
            names.append("frame_%04d.hex" % int(dut.lcd_model.frames_done.value))
        return names

    shots = {}
    shots["1_locked"] = (await frames(2))[-1]
    dut.ui_in.value = SECRET_CODE
    shots["2_hello"] = (await frames(3))[-1]

    dut.ui_in.value = SECRET_CODE | 0x80          # spin
    await frames(2)                              # discard switch qualification
    gif = await frames(14)
    shots["3_spinning"] = gif[-1]
    dut.ui_in.value = SECRET_CODE                 # stop
    gif += await frames(62)
    shots["4_result"] = gif[-1]
    gif += await frames(14)                       # show the blinking border

    for name, f in shots.items():
        framed(load_frame(f)).save(os.path.join(OUT, f"{name}.png"))

    # A GIF at roughly real speed: hello screen, spin, slow down, result
    pics = [framed(load_frame(shots["2_hello"]))] + [framed(load_frame(f)) for f in gif]
    durations = [1200] + [40] * (len(pics) - 1)
    durations[-1] = 1500
    pics[0].save(os.path.join(OUT, "roulette.gif"), save_all=True,
                 append_images=pics[1:], duration=durations, loop=0)

    sheet = Image.new("RGB", (pics[0].width * 2 + 30, pics[0].height * 2 + 30), (255, 255, 255))
    for i, name in enumerate(sorted(shots)):
        sheet.paste(framed(load_frame(shots[name])),
                    (10 + (i % 2) * (pics[0].width + 10), 10 + (i // 2) * (pics[0].height + 10)))
    sheet.save(os.path.join(OUT, "screens.png"))
    dut._log.info(f"wrote {OUT}/")
