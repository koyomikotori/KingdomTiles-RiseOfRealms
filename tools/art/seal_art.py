"""The carved seals of the decree scroll (DecreeScroll, GDD §51c): a square of ink with a chữ Nôm cut out
of it, worn at the edges, 36×36. 𢧚 (U+229DA, 年 + 成) "nên": it is done; 𥖖 (U+25596, 破 + 把) "vỡ":
broken; 𤤰 (U+24930, 王 over 布) "vua": the ruler's own seal. All were made in Vietnam. Called by generate.py."""

import random

from PIL import Image, ImageDraw

from pixel import Canvas, hex_color

SIZE = 36
INSIDE = 27
CINNABAR = (hex_color("b3261c"), hex_color("941a14"))
INK = (hex_color("4a4744"), hex_color("35322f"))
# Strokes as lines through (x, y) points on the INSIDE×INSIDE field, and their thickness.
GLYPHS = {
    "success": (2, [
        # 年
        [(3, 0), (0, 6)], [(2, 4), (11, 4)], [(2, 10), (11, 10)], [(2, 10), (2, 17)], [(0, 17), (12, 17)],
        [(7, 4), (7, 26)],
        # 成
        [(14, 6), (26, 6)], [(14, 6), (14, 19), (12, 26)], [(14, 13), (19, 13), (19, 21), (17, 21)],
        [(21, 0), (21, 10), (23, 19), (26, 25)], [(26, 11), (24, 17), (19, 25)], [(24, 1), (26, 3)], [(26, 22), (26, 25)],
    ]),
    "royal": (2, [
        # 王
        [(3, 0), (24, 0)], [(5, 5), (22, 5)], [(0, 10), (26, 10)], [(13, 0), (13, 10)],
        # 布
        [(1, 14), (26, 14)], [(10, 12), (6, 19), (0, 23)], [(7, 18), (21, 18)], [(7, 18), (7, 25)],
        [(21, 18), (21, 24), (18, 24)], [(14, 16), (14, 26)],
    ]),
    "failure": (1, [
        # 石
        [(0, 3), (7, 3)], [(4, 3), (2, 10), (0, 15)], [(2, 12), (6, 12)], [(2, 12), (2, 23)], [(6, 12), (6, 23)],
        [(2, 22), (6, 22)],
        # 皮
        [(9, 5), (15, 5), (14, 8)], [(9, 5), (9, 17), (7, 26)], [(12, 0), (12, 12)], [(9, 12), (15, 12), (13, 19), (9, 26)],
        [(10, 14), (12, 20), (16, 26)],
        # 扌
        [(16, 7), (20, 7)], [(18, 0), (18, 25), (16, 24)], [(16, 17), (20, 14)],
        # 巴
        [(22, 3), (26, 3), (26, 13)], [(22, 13), (26, 13)], [(24, 3), (24, 13)], [(22, 3), (22, 25), (26, 25), (26, 20)],
    ]),
}


def seal(kind: str) -> Canvas:
    fill, dark = INK if kind == "failure" else CINNABAR
    rng = random.Random(kind)
    c = Canvas(SIZE, SIZE)
    c.rect(0, 0, SIZE, SIZE, fill)
    clear = (0, 0, 0, 0)
    for i in range(2, SIZE - 2):  # a carved line inside the border
        for x, y in ((i, 2), (i, SIZE - 3), (2, i), (SIZE - 3, i)):
            c.px(x, y, clear)
    thick, strokes = GLYPHS[kind]
    glyph = Image.new("1", (SIZE, SIZE))
    pen = ImageDraw.Draw(glyph)
    for points in strokes:
        for (x0, y0), (x1, y1) in zip(points, points[1:]):
            for dx in range(thick):
                for dy in range(thick):
                    pen.line((4 + x0 + dx, 4 + y0 + dy, 4 + x1 + dx, 4 + y1 + dy), 1)
    for y in range(SIZE):
        for x in range(SIZE):
            if glyph.getpixel((x, y)):
                c.px(x, y, clear)
    for x, y in ((0, 0), (1, 0), (0, 1), (SIZE - 1, 0), (0, SIZE - 1), (SIZE - 1, SIZE - 1), (SIZE - 2, SIZE - 1)):
        c.px(x, y, clear)
    for _ in range(16):  # chipped edges
        i = rng.randrange(SIZE)
        c.px(*rng.choice(((i, 0), (i, SIZE - 1), (0, i), (SIZE - 1, i))), clear)
    for _ in range(110):  # uneven ink
        x, y = rng.randrange(SIZE), rng.randrange(SIZE)
        if c.get(x, y)[3]:
            c.px(x, y, dark)
    return c


def draw_all() -> None:
    for kind in GLYPHS:
        seal(kind).save(f"ui/seal_{kind}.png")
