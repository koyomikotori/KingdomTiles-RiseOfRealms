"""The five wonders (GDD §47e, M21e): 64×64 pictures for a 3×3 footprint, each with a small idle
loop. Called by generate.py, which lends its roof and smoke helpers."""

import math
import random

from pixel import Canvas, P, hex_color

SIZE = 64
WATER = hex_color("5aa0c8")
WATER_DARK = hex_color("3f7ca6")
WATER_LIGHT = hex_color("bfe3f2")


def ground(c: Canvas, x: int, y: int, w: int, h: int, color: str = "courtyard", seed: int = 3) -> None:
    """A paved yard with a stone edge in front."""
    rng = random.Random(seed)
    c.rect(x, y, w, h, P[color])
    for _ in range(w * h // 14):
        c.px(rng.randrange(x, x + w), rng.randrange(y, y + h), P["courtyard_dark"])
    c.rect(x, y + h - 2, w, 2, P["stone"])
    c.hline(x, x + w - 1, y + h - 1, P["stone_dark"])


def roof(c: Canvas, cx: int, y: int, w: int, h: int, shades: tuple) -> None:
    """A wide tiled roof centred on cx, eave tips curling up. shades = (dark, mid, light)."""
    dark, mid, light = shades
    left = cx - w // 2
    for row in range(h):
        inset = (h - 1 - row) * 2
        c.hline(left + inset, left + w - 1 - inset, y + row, mid)
        for x in range(left + inset + 1, left + w - 1 - inset, 3):
            c.px(x, y + row, dark)
    top_inset = (h - 1) * 2
    c.hline(left + top_inset, left + w - 1 - top_inset, y, light)
    c.hline(left, left + w - 1, y + h - 1, dark)
    for x in (left - 1, left + w):
        c.px(x, y + h - 2, dark)
        c.px(x + (-1 if x < cx else 1), y + h - 3, dark)


def storey(c: Canvas, cx: int, y: int, w: int, h: int, pillar: str = "red", lit: bool = False) -> None:
    left = cx - w // 2
    c.rect(left, y, w, h, P["wall"])
    c.hline(left, left + w - 1, y, P["wall_shade"])
    for x in range(left, left + w, 5):
        c.vline(x, y, y + h - 1, P[pillar])
        if h >= 4 and x + 3 < left + w:
            c.rect(x + 2, y + 1, 2, h - 2, P["gold"] if lit else P["door"])
    c.vline(left + w - 1, y, y + h - 1, P[pillar])


BLUE = (P["roof_dark"], P["roof"], P["roof_light"])
GOLD = (P["gold_dark"], P["gold"], P["gold_light"])
RED = (P["red_dark"], P["red"], P["red_light"])


def great_dike(frame: int = 0) -> Canvas:
    """A long stone dam with three sluices, a pavilion on top, water behind it and paddies below."""
    c = Canvas(SIZE, SIZE)
    c.rect(2, 10, 60, 22, WATER)
    for i, y in enumerate((13, 17, 21, 25)):
        for x in range(3 + (i * 5 + frame * 2) % 12, 58, 12):
            c.hline(x, min(x + 4, 61), y, WATER_LIGHT)
    c.rect(2, 28, 60, 14, P["stone"])
    c.rect(2, 28, 60, 3, P["stone_light"])
    for row, y in enumerate((33, 36, 39)):
        for x in range(3 + row % 2 * 3, 60, 6):
            c.hline(x, x + 3, y, P["stone_dark"])
    c.rect(2, 42, 60, 20, P["paddy"])
    for y in range(45, 61, 3):
        for x in range(3, 61, 2):
            c.px(x, y, P["paddy_dark"])
            c.px(x, y - 1, P["grass_light"])
    for y in (51, 61):
        c.hline(2, 61, y, P["bund_dark"])
    for x in (12, 30, 48):  # sluices and the channels they feed
        c.rect(x - 1, 32, 8, 10, P["stone_dark"])
        c.rect(x, 34, 6, 28, WATER)
        for y in range(34 + (frame + x) % 4, 61, 4):
            c.hline(x + 1, x + 3, y, WATER_LIGHT)
        c.vline(x, 34, 61, WATER_DARK)
    storey(c, 32, 20, 18, 8)
    roof(c, 32, 14, 24, 6, BLUE)
    storey(c, 32, 10, 10, 4)
    roof(c, 32, 5, 16, 5, BLUE)
    c.outline()
    return c


def great_wall(frame: int = 0) -> Canvas:
    """A wall climbing over a ridge, with two watchtowers, a great gate and banners."""
    c = Canvas(SIZE, SIZE)
    for x in range(2, 62):  # the ridge
        top = 24 + round(8 * math.sin(x / 10.0))
        c.vline(x, top, 60, P["leaf"] if (x // 3) % 3 else P["leaf_dark"])
        c.px(x, top, P["leaf_light"])
    for x in range(2, 62):  # the far wall following it
        top = 18 + round(8 * math.sin(x / 10.0))
        c.vline(x, top, top + 8, P["stone"])
        c.px(x, top + 8, P["stone_dark"])
        c.px(x, top, P["stone_light"])
        if x % 4 < 2:
            c.vline(x, top - 2, top - 1, P["stone"])
    c.rect(2, 42, 60, 18, P["stone"])  # the near wall
    for row, y in enumerate((46, 50, 54, 58)):
        for x in range(3 + row % 2 * 4, 59, 8):
            c.hline(x, x + 5, y, P["stone_dark"])
    for x in range(2, 62, 4):
        c.rect(x, 39, 2, 3, P["stone_light"])
    c.hline(2, 61, 42, P["stone_light"])
    for x in (4, 48):  # watchtowers
        c.rect(x, 26, 12, 35, P["stone"])
        c.vline(x + 11, 27, 60, P["stone_dark"])
        c.hline(x, x + 11, 35, P["stone_dark"])
        c.rect(x + 4, 38, 4, 5, P["door"])
        c.rect(x + 2, 28, 8, 5, P["wall"])
        c.rect(x + 5, 29, 2, 4, P["door"])
        roof(c, x + 6, 21, 16, 4, BLUE)
    c.rect(26, 46, 12, 15, P["stone_dark"])  # the gate
    c.rect(28, 48, 8, 13, P["door"])
    c.vline(32, 48, 60, P["wood_dark"])
    storey(c, 32, 35, 18, 7)
    roof(c, 32, 29, 24, 6, RED)
    for x in (10, 54):
        c.vline(x, 11, 20, P["wood_dark"])
        for i in range(6):
            c.rect(x + 1 + i if x < 32 else x - 1 - i, 11 + (1 if (i + frame) % 4 < 2 else 0), 1, 4, P["red"])
    c.outline()
    return c


def arsenal(frame: int = 0) -> Canvas:
    """A great armoury: two forges glowing at the sides, weapon racks and a giant sword on top."""
    c = Canvas(SIZE, SIZE)
    ground(c, 2, 40, 60, 22)
    storey(c, 32, 32, 40, 18, "hardwood")
    c.rect(27, 38, 10, 12, P["door"])
    c.rect(29, 41, 6, 9, P["red"] if frame % 2 else P["gold_dark"])  # the furnace inside
    c.rect(30, 45, 4, 5, P["gold"] if frame % 2 else P["gold_light"])
    roof(c, 32, 25, 48, 7, RED)
    storey(c, 32, 19, 22, 6, "hardwood", True)
    roof(c, 32, 13, 28, 6, RED)
    for x in (4, 50):  # brick chimneys with fire below
        c.rect(x, 30, 10, 24, P["red_dark"])
        for y in range(32, 53, 3):
            c.hline(x + y % 2, x + 8, y, P["red"])
        c.rect(x + 2, 46, 6, 8, P["door"])
        c.rect(x + 3, 49, 4, 5, P["red_light"] if (frame + x) % 2 else P["gold"])
    c.rect(31, 2, 3, 12, P["stone_light"])  # the sword, point up
    c.vline(33, 3, 13, P["stone"])
    c.px(32, 1, P["stone_light"])
    c.rect(28, 11, 9, 2, P["gold"])
    for x in (17, 21, 42, 46):  # spears and halberds on racks
        c.vline(x, 47, 59, P["wood"])
        c.rect(x - 1, 45, 3, 3, P["stone_light"])
    c.hline(15, 23, 53, P["wood_dark"])
    c.hline(40, 48, 53, P["wood_dark"])
    c.outline()
    return c


def grand_temple(frame: int = 0) -> Canvas:
    """A five-storey golden pagoda between two small shrines, incense burning in the yard."""
    c = Canvas(SIZE, SIZE)
    ground(c, 2, 46, 60, 16)
    for x in (11, 53):
        storey(c, x, 43, 12, 8)
        roof(c, x, 38, 16, 5, RED)
    c.rect(18, 53, 28, 4, P["stone_light"])
    c.hline(18, 45, 56, P["stone_dark"])
    y, width = 47, 24
    for tier in range(5):
        storey(c, 32, y, width, 6, "red", (tier + frame) % 4 == 0)
        roof(c, 32, y - 4, width + 8, 4, GOLD)
        y -= 9
        width -= 4
    c.vline(32, 1, 8, P["gold"])
    c.hline(31, 33, 4, P["gold_light"])
    c.hline(30, 34, 6, P["gold"])
    c.rect(30, 48, 5, 5, P["door"])
    c.rect(29, 58, 7, 2, P["ore_dark"])
    c.px(31, 57, P["red_light"])
    c.px(33, 57, P["gold_light"] if frame % 2 else P["red_light"])
    c.outline()
    return c


def world_pavilion(frame: int = 0) -> Canvas:
    """A tall three-storey hall on a terrace, flags of many lands along the stairs, lanterns lit."""
    c = Canvas(SIZE, SIZE)
    ground(c, 2, 48, 60, 14)
    c.rect(6, 45, 52, 8, P["stone_light"])
    c.hline(6, 57, 52, P["stone_dark"])
    storey(c, 32, 35, 44, 10)
    roof(c, 32, 29, 52, 6, BLUE)
    storey(c, 32, 22, 30, 7, "red", True)
    roof(c, 32, 16, 38, 6, BLUE)
    storey(c, 32, 11, 16, 5, "red", True)
    roof(c, 32, 5, 24, 6, GOLD)
    c.vline(32, 2, 5, P["gold"])
    c.rect(28, 37, 8, 8, P["door"])
    for i in range(5):  # the stairs
        c.hline(26 - i, 37 + i, 46 + i * 3, P["stone"])
        c.hline(26 - i, 37 + i, 47 + i * 3, P["stone_dark"])
    flags = ("red", "gold", "leaf", "ore", "hardwood", "roof")
    for i, x in enumerate((7, 13, 19, 43, 49, 55)):
        c.vline(x, 44, 59, P["wood_dark"])
        c.rect(x + 1, 44 + (frame + i) % 2, 4, 4, P[flags[i]])
    for x in (12, 51):
        c.rect(x, 36, 2, 3, P["gold_light"] if (frame + x) % 2 else P["red_light"])
    c.outline()
    return c


WONDERS = (("great_dike", great_dike), ("great_wall", great_wall), ("arsenal", arsenal),
           ("grand_temple", grand_temple), ("world_pavilion", world_pavilion))


def draw_all(anim_strip) -> None:
    for name, draw in WONDERS:
        draw().save(f"buildings/{name}.png")
        anim_strip(draw).save(f"buildings/{name}_anim.png")
