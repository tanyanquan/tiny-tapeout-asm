#!/usr/bin/env python3
"""
Dinner Roulette - asset generator.

Everything you might want to personalise lives at the top of this file:
the food list, the pixel art, the colours and the messages on screen.

After editing, run (from the project folder):

    python3 tools/make_assets.py

It rewrites src/assets.v (the chip's built-in pictures and text) and saves a
preview of every icon to docs/icons_preview.png so you can check the art.
Do not edit src/assets.v by hand - your changes would be overwritten.
"""
import os
import sys

# ---------------------------------------------------------------------------
# 1. Messages (max 7 characters per line, letters/digits/space/!?.'-:@)
#    '@' draws a small heart.
# ---------------------------------------------------------------------------
LOCKED_LINES = ["LOCKED", "ENTER", "CODE"]     # before the secret code
HELLO_LINES  = ["HI YQ @", "FLIP 8", "TO SPIN"]  # after unlocking
SPIN_HEADER   = "HMMM..."                     # while the roulette spins
RESULT_HEADER = "TONIGHT"                     # when it lands

# ---------------------------------------------------------------------------
# 2. Foods. Each one has:
#    name   - up to 2 lines of 7 characters, split with "|"
#    colors - 3 colours (hex), used by the digits 1, 2, 3 in the art
#    art    - 16 rows x 16 columns. "." = background, 1/2/3 = colours above
#    The roulette picks between however many foods are listed (2 to 14).
# ---------------------------------------------------------------------------
FOODS = [
    dict(name="LEFT|RIGHT", colors=["#9aa3ad", "#f4efe6", "#d9453b"], art=[   # 左庭右院 beef hotpot
        "................",
        "....2.....2.....",
        ".....2.....2....",
        "....2.....2.....",
        "................",
        ".11111111111111.",
        "1123322222332221",
        "1122222332222221",
        ".11111111111111.",
        ".11111111111111.",
        "..111111111111..",
        "..1..........1..",
        "................",
        "................",
        "................",
        "................",
    ]),
    dict(name="PIZZA", colors=["#d9902b", "#ffd34d", "#d63a2f"], art=[
        "................",
        "................",
        ".11111111111111.",
        ".11111111111111.",
        "..222222222222..",
        "..233222222332..",
        "...3322222332...",
        "...2222332222...",
        "....22233222....",
        "....22222222....",
        ".....233222.....",
        ".....233222.....",
        "......2222......",
        "......2222......",
        ".......22.......",
        "................",
    ]),
    dict(name="XIAO|YANG", colors=["#fbf3e2", "#c9822f", "#4caf50"], art=[   # 小杨生煎
        "................",
        "................",
        "................",
        "................",
        "................",
        "....3.......3...",
        "..11311...11311.",
        ".1111111.1111111",
        ".1131111.1113111",
        ".1111111.1111111",
        ".2222222.2222222",
        "..22222...22222.",
        "................",
        "................",
        "................",
        "................",
    ]),
    dict(name="SHAKE|SHACK", colors=["#e8a33d", "#6b3a1e", "#5cc243"], art=[
        "................",
        "................",
        "................",
        ".....111111.....",
        "...1111111111...",
        "..111111111111..",
        "..111111111111..",
        "..333333333333..",
        ".3.33333333.3.3.",
        "..222222222222..",
        "..222222222222..",
        "..111111111111..",
        "...1111111111...",
        "................",
        "................",
        "................",
    ]),
    dict(name="BLUE|FROG", colors=["#d8352a", "#ffd54a", "#e0a82e"], art=[
        "................",
        "......2...3.....",
        "....3.2.2.3.2...",
        "....3.2.2.3.2...",
        "...23.232.3.23..",
        "..111111111111..",
        "..111111111111..",
        "...1111111111...",
        "...1111111111...",
        "...1111111111...",
        "....11111111....",
        "....11111111....",
        "................",
        "................",
        "................",
        "................",
    ]),
    dict(name="JIAO|GUOGUO", colors=["#5b5f6b", "#e8572a", "#7cc242"], art=[   # 椒锅锅
        "................",
        "................",
        "................",
        "................",
        "...1111111111...",
        "..122332223322..",
        "1123322233222331",
        "1122223322332211",
        ".11111111111111.",
        ".11111111111111.",
        "..111111111111..",
        "...1111111111...",
        "................",
        "................",
        "................",
        "................",
    ]),
    dict(name="SUSHI", colors=["#f4f1e8", "#ff8a4c", "#ffd2b8"], art=[
        "................",
        "................",
        "................",
        "................",
        "................",
        "..2222....2222..",
        ".223222..223222.",
        ".222322..222322.",
        ".232223..232223.",
        ".111111..111111.",
        ".111111..111111.",
        ".111111..111111.",
        "................",
        "................",
        "................",
        "................",
    ]),
    dict(name="TAI ER", colors=["#f2f2f2", "#f2c94c", "#6aa84f"], art=[   # 太二酸菜鱼
        "................",
        "................",
        "................",
        "................",
        "................",
        ".11111111111111.",
        "1122211223322221",
        "1123322211222331",
        ".11111111111111.",
        "..111111111111..",
        "...1111111111...",
        "....11111111....",
        "................",
        "................",
        "................",
        "................",
    ]),
    dict(name="BEEF|NOODLES", colors=["#3f7fd8", "#f6e3a1", "#8b4a2b"], art=[
        "................",
        "...........2..2.",
        "..........2..2..",
        ".........2..2...",
        "........2..2....",
        "..333..2..2.333.",
        ".33222332222333.",
        ".11111111111111.",
        ".11111111111111.",
        "..111111111111..",
        "..111111111111..",
        "...1111111111...",
        "....11111111....",
        ".....111111.....",
        "................",
        "................",
    ]),
    dict(name="TAIWAN|FOOD", colors=["#c0392b", "#fdfaf2", "#7a4420"], art=[   # braised pork rice
        "................",
        "................",
        "................",
        "......3333......",
        "....33333333....",
        "...3332332333...",
        "..222222222222..",
        ".11111111111111.",
        ".11111111111111.",
        "..111111111111..",
        "..111111111111..",
        "...1111111111...",
        "....11111111....",
        "................",
        "................",
        "................",
    ]),
    dict(name="CHICKEN|RICE", colors=["#9fc3ea", "#ffffff", "#f2b04c"], art=[
        "................",
        "................",
        "................",
        "......3333......",
        "....33333333....",
        "...3333333333...",
        "..222222222222..",
        "..222222222222..",
        ".22222222222222.",
        ".22222222222222.",
        "1111111111111111",
        ".11111111111111.",
        "..111111111111..",
        "................",
        "................",
        "................",
    ]),
    dict(name="RAMEN", colors=["#e0402f", "#ffd166", "#fff6e0"], art=[
        "................",
        "...........3..3.",
        "..........3..3..",
        ".........3..3...",
        "........3..3....",
        "..333..3..3.....",
        ".33223322222222.",
        ".11111111111111.",
        ".11111111111111.",
        "..111111111111..",
        "..111111111111..",
        "...1111111111...",
        "....11111111....",
        ".....111111.....",
        "................",
        "................",
    ]),
]

# Pictures for the lock screen and the hello screen.
LOCK_ICON = dict(colors=["#f2b632", "#c3cad8", "#4a3410"], art=[
    "................",
    "................",
    ".....222222.....",
    "....22222222....",
    "...222....222...",
    "...22......22...",
    "...22......22...",
    "..111111111111..",
    "..111111111111..",
    "..111113311111..",
    "..111113311111..",
    "..111111311111..",
    "..111111311111..",
    "..111111111111..",
    "..111111111111..",
    "................",
])
HEART_ICON = dict(colors=["#ff4d79", "#ffc2d4", "#c8184e"], art=[
    "................",
    "................",
    "..1111....1111..",
    ".111111..111111.",
    "1122111111111113",
    "1121111111111113",
    "1111111111111113",
    "1111111111111113",
    ".11111111111113.",
    "..111111111113..",
    "...1111111113...",
    "....11111113....",
    ".....111113.....",
    "......1113......",
    ".......13.......",
    "................",
])

# ---------------------------------------------------------------------------
# 3. Screen colours (hex)
# ---------------------------------------------------------------------------
BACKGROUND   = "#161a36"
TEXT_COLOR   = "#ffffff"
LOCKED_TITLE = "#9aa0b4"
HELLO_TITLE  = "#ff7aa8"
SPIN_TITLE   = "#ffd23f"
BORDER_A     = "#ff7aa8"   # result screen border blinks between these two
BORDER_B     = "#ffd23f"

# ---------------------------------------------------------------------------
# Font: 5 x 7 pixels per character. Only characters actually used are built
# into the chip, so unused letters cost nothing.
# ---------------------------------------------------------------------------
FONT = {
    ' ': ".....|.....|.....|.....|.....|.....|.....",
    'A': ".###.|#...#|#...#|#####|#...#|#...#|#...#",
    'B': "####.|#...#|#...#|####.|#...#|#...#|####.",
    'C': ".###.|#...#|#....|#....|#....|#...#|.###.",
    'D': "###..|#..#.|#...#|#...#|#...#|#..#.|###..",
    'E': "#####|#....|#....|####.|#....|#....|#####",
    'F': "#####|#....|#....|####.|#....|#....|#....",
    'G': ".###.|#...#|#....|#.###|#...#|#...#|.####",
    'H': "#...#|#...#|#...#|#####|#...#|#...#|#...#",
    'I': ".###.|..#..|..#..|..#..|..#..|..#..|.###.",
    'J': "..###|...#.|...#.|...#.|...#.|#..#.|.##..",
    'K': "#...#|#..#.|#.#..|##...|#.#..|#..#.|#...#",
    'L': "#....|#....|#....|#....|#....|#....|#####",
    'M': "#...#|##.##|#.#.#|#.#.#|#...#|#...#|#...#",
    'N': "#...#|#...#|##..#|#.#.#|#..##|#...#|#...#",
    'O': ".###.|#...#|#...#|#...#|#...#|#...#|.###.",
    'P': "####.|#...#|#...#|####.|#....|#....|#....",
    'Q': ".###.|#...#|#...#|#...#|#.#.#|#..#.|.##.#",
    'R': "####.|#...#|#...#|####.|#.#..|#..#.|#...#",
    'S': ".####|#....|#....|.###.|....#|....#|####.",
    'T': "#####|..#..|..#..|..#..|..#..|..#..|..#..",
    'U': "#...#|#...#|#...#|#...#|#...#|#...#|.###.",
    'V': "#...#|#...#|#...#|#...#|#...#|.#.#.|..#..",
    'W': "#...#|#...#|#...#|#.#.#|#.#.#|#.#.#|.#.#.",
    'X': "#...#|#...#|.#.#.|..#..|.#.#.|#...#|#...#",
    'Y': "#...#|#...#|.#.#.|..#..|..#..|..#..|..#..",
    'Z': "#####|....#|...#.|..#..|.#...|#....|#####",
    '0': ".###.|#...#|#..##|#.#.#|##..#|#...#|.###.",
    '1': "..#..|.##..|..#..|..#..|..#..|..#..|.###.",
    '2': ".###.|#...#|....#|...#.|..#..|.#...|#####",
    '3': "####.|....#|....#|.###.|....#|....#|####.",
    '4': "...#.|..##.|.#.#.|#..#.|#####|...#.|...#.",
    '5': "#####|#....|####.|....#|....#|#...#|.###.",
    '6': "..##.|.#...|#....|####.|#...#|#...#|.###.",
    '7': "#####|....#|...#.|..#..|.#...|.#...|.#...",
    '8': ".###.|#...#|#...#|.###.|#...#|#...#|.###.",
    '9': ".###.|#...#|#...#|.####|....#|...#.|.##..",
    '!': "..#..|..#..|..#..|..#..|..#..|.....|..#..",
    '?': ".###.|#...#|....#|...#.|..#..|.....|..#..",
    '.': ".....|.....|.....|.....|.....|.##..|.##..",
    "'": "..#..|..#..|.#...|.....|.....|.....|.....",
    '-': ".....|.....|.....|#####|.....|.....|.....",
    ':': ".....|.##..|.##..|.....|.##..|.##..|.....",
    '@': ".....|.#.#.|#####|#####|.###.|..#..|.....",
}

LINE_LEN = 7


# ---------------------------------------------------------------------------
# Nothing below here needs editing.
# ---------------------------------------------------------------------------
def fail(msg):
    sys.exit("ERROR: " + msg)


def rgb565(hexcol):
    h = hexcol.lstrip("#")
    r, g, b = int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)
    return ((r >> 3) << 11) | ((g >> 2) << 5) | (b >> 3)


def center(s):
    if len(s) > LINE_LEN:
        fail(f'"{s}" is longer than {LINE_LEN} characters')
    pad = LINE_LEN - len(s)
    return " " * (pad // 2) + s + " " * (pad - pad // 2)


def check_art(label, art):
    if len(art) != 16:
        fail(f"{label}: art must have 16 rows (has {len(art)})")
    for i, row in enumerate(art):
        if len(row) != 16:
            fail(f"{label}: row {i} must be 16 characters (is {len(row)})")
        for ch in row:
            if ch not in ".123":
                fail(f"{label}: row {i} has '{ch}', only . 1 2 3 allowed")


def select(signal, values):
    name, width = signal
    return "(" + " | ".join(f"({name} == {width}'d{v})" for v in values) + ")"


def plane(x, y, cells, bit):
    # A row is a set of active columns for one output bit. Rows with the
    # same set share one column expression, including disjoint runs.
    rows = {}
    for i, j, value in cells:
        if value & (1 << bit):
            rows.setdefault(i, []).append(j)
    groups = {}
    for i, cols in rows.items():
        groups.setdefault(tuple(sorted(cols)), []).append(i)
    terms = [f"({select(x, ids)} & {select(y, cols)})"
             for cols, ids in groups.items()]
    return " |\n      ".join(terms) or "1'b0"


def emit_table(w, target, width, x, y, cells):
    w("  always @(*) begin")
    for bit in range(width):
        w(f"    {target}[{bit}] = {plane(x, y, cells, bit)};")
    w("  end")


def main():
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    if not 2 <= len(FOODS) <= 14:
        fail("list between 2 and 14 foods")

    # --- strings -----------------------------------------------------------
    strings = [""]                                   # id 0 = blank
    strings += LOCKED_LINES + HELLO_LINES            # ids 1..6
    strings += [SPIN_HEADER, RESULT_HEADER]          # ids 7, 8
    for f in FOODS:                                  # ids 9.. (2 per food)
        parts = f["name"].split("|")
        if len(parts) > 2:
            fail(f'{f["name"]}: at most 2 lines')
        parts += [""] * (2 - len(parts))
        strings += parts
    strings = [center(s) for s in strings]

    chars = sorted(set("".join(strings)) | {" "}, key=lambda c: (c != " ", c))
    for c in chars:
        if c not in FONT:
            fail(f"character '{c}' is not in the font")
    code = {c: i for i, c in enumerate(chars)}       # space = 0

    # --- icons -------------------------------------------------------------
    icons = [(f["name"].replace("|", " "), f) for f in FOODS]
    while len(icons) < 14:                           # pad to 14 food slots
        icons.append(("(unused)", None))
    icons.append(("LOCK", LOCK_ICON))                # id 14
    icons.append(("HEART", HEART_ICON))              # id 15
    for label, ic in icons:
        if ic:
            check_art(label, ic["art"])

    v = []
    w = v.append
    w("// ============================================================================")
    w("//  assets.v - GENERATED by tools/make_assets.py. Do not edit by hand:")
    w("//  change the food list / art / messages in the script and re-run it.")
    w("// ============================================================================")
    w("`default_nettype none")
    w("")
    w(f"// Foods in the roulette: {len(FOODS)}")
    for i, f in enumerate(FOODS):
        w(f"//   {i}: {f['name'].replace('|', ' ')}")
    w("")

    # font
    w("// 5x7 font. Returns one row of a character; bit 4 = leftmost pixel.")
    w("module font_rom (")
    w("    input  wire [5:0] ch,")
    w("    input  wire [2:0] row,")
    w("    output reg  [4:0] bits")
    w(");")
    glyphs = [(code[c], r, int(pat.replace("#", "1").replace(".", "0"), 2))
              for c in chars for r, pat in enumerate(FONT[c].split("|"))]
    emit_table(w, "bits", 5, ("ch", 6), ("row", 3), glyphs)
    w("endmodule")
    w("")

    # strings
    w("// Text lines, 7 characters each. Returns the character code at position pos.")
    w("module string_rom (")
    w("    input  wire [5:0] id,")
    w("    input  wire [2:0] pos,")
    w("    output reg  [5:0] ch")
    w(");")
    # The string index is internal to this script. The hardware address
    # uses 0..27 for foods, 32..34 and 36..38 for greetings, 35/39 for titles.
    addresses = [None, 32, 33, 34, 36, 37, 38, 35, 39] + list(range(2 * len(FOODS)))
    letters = [(p, addr, code[c]) for addr, text in zip(addresses, strings)
               if addr is not None for p, c in enumerate(text)]
    emit_table(w, "ch", 6, ("pos", 3), ("id", 6), letters)
    w("endmodule")
    w("")

    # icons
    w("// 16x16 pictures, 2 bits per pixel: 0 = background, 1..3 = the icon's")
    w("// three colours (see icon_palette).")
    w("module icon_rom (")
    w("    input  wire [3:0] icon,")
    w("    input  wire [3:0] row,")
    w("    input  wire [3:0] col,")
    w("    output reg  [1:0] pix")
    w(");")
    for bit in range(2):
        terms = []
        for iid, (_, ic) in enumerate(icons):
            if not ic:
                continue
            pixels = [(r, c, int(ch)) for r, pat in enumerate(ic["art"])
                      for c, ch in enumerate(pat) if ch != "."]
            expr = plane(("row", 4), ("col", 4), pixels, bit)
            terms.append(f"((icon == 4'd{iid}) & ({expr}))")
        w(f"  wire plane{bit} = " + " |\n    ".join(terms) + ";")
    w("  always @(*) pix = {plane1, plane0};")
    w("endmodule")
    w("")

    # palette
    w("// The three colours of each icon, as RGB565.")
    w("module icon_palette (")
    w("    input  wire [3:0]  icon,")
    w("    input  wire [1:0]  idx,")
    w("    output reg  [15:0] color")
    w(");")
    palette = [(iid, k, rgb565(col)) for iid, (_, ic) in enumerate(icons)
               if ic for k, col in enumerate(ic["colors"], 1)]
    emit_table(w, "color", 16, ("icon", 4), ("idx", 2), palette)
    w("endmodule")
    w("")

    # constants
    w("// How many foods are in the roulette.")
    w("module food_count (")
    w("    output wire [3:0] last_food   // number of foods minus 1")
    w(");")
    w(f"  assign last_food = 4'd{len(FOODS) - 1};")
    w("endmodule")
    w("")
    w("// Screen colours (RGB565).")
    w("module screen_constants (")
    w("    output wire [15:0] col_background,")
    w("    output wire [15:0] col_text,")
    w("    output wire [15:0] col_locked_title,")
    w("    output wire [15:0] col_hello_title,")
    w("    output wire [15:0] col_spin_title,")
    w("    output wire [15:0] col_border_a,")
    w("    output wire [15:0] col_border_b")
    w(");")
    w(f"  assign col_background   = 16'h{rgb565(BACKGROUND):04x};")
    w(f"  assign col_text         = 16'h{rgb565(TEXT_COLOR):04x};")
    w(f"  assign col_locked_title = 16'h{rgb565(LOCKED_TITLE):04x};")
    w(f"  assign col_hello_title  = 16'h{rgb565(HELLO_TITLE):04x};")
    w(f"  assign col_spin_title   = 16'h{rgb565(SPIN_TITLE):04x};")
    w(f"  assign col_border_a     = 16'h{rgb565(BORDER_A):04x};")
    w(f"  assign col_border_b     = 16'h{rgb565(BORDER_B):04x};")
    w("endmodule")
    w("")

    out = os.path.join(root, "src", "assets.v")
    with open(out, "w") as fh:
        fh.write("\n".join(v) + "\n")
    print(f"wrote {out}: {len(FOODS)} foods, {len(chars)} characters, {len(strings)} text lines")

    # --- preview of the art -------------------------------------------------
    try:
        from PIL import Image, ImageDraw
    except ImportError:
        print("(install pillow to also get docs/icons_preview.png)")
        return
    shown = [(l, ic) for l, ic in icons if ic]
    S = 8
    img = Image.new("RGB", (len(shown) * (16 * S + 12) + 12, 16 * S + 40), BACKGROUND)
    d = ImageDraw.Draw(img)
    for n, (label, ic) in enumerate(shown):
        x0 = 12 + n * (16 * S + 12)
        for r, pat in enumerate(ic["art"]):
            for c, ch in enumerate(pat):
                if ch != ".":
                    d.rectangle([x0 + c * S, 12 + r * S, x0 + c * S + S - 1, 12 + r * S + S - 1],
                                fill=ic["colors"][int(ch) - 1])
        d.text((x0, 16 * S + 18), label, fill="#ffffff")
    os.makedirs(os.path.join(root, "docs"), exist_ok=True)
    img.save(os.path.join(root, "docs", "icons_preview.png"))
    print("wrote docs/icons_preview.png")


if __name__ == "__main__":
    main()
