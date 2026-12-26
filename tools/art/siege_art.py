"""Sieges (GDD §58b, M31b): the wall our armies storm and the streets behind it, one set per nation and one
for the kingdom's own towns ("home"). All in assets/siege/, drawn ×3 like the battlefield:
<style>_wall.png   a piece of the wall that repeats sideways: battlements (CRENEL rows) and the face
<style>_gate.png   the gatehouse with an open passage (PASSAGE), its foot on the wall's foot
<style>_door.png   one leaf of the door, three pictures: whole, cracked, splintered
<style>_city.png   houses along a street, repeats sideways
<style>_floor.png  the paving of the streets, repeats both ways
ladder.png, ram.png

generate.py calls it last; also runs by itself: python siege_art.py"""

import random

from castle_art import (BASALT, BRICK, CASTLE_ROOF, CASTLE_STONE, CASTLE_WALL, CREAM, CROW_ROOF, EARTH, FELT, GOLD_ROOF,
                        GRANITE, INK, JADE_ROOF, MARBLE, MOSS_WALL, PLUM_ROOF, RED_ROOF, SEA_ROOF, TEAL_ROOF, TIMBER, Castle, tones, yurt)
from pixel import Canvas, P, hex_color
from scene import mix

WALL_W, WALL_H, CRENEL = 64, 56, 9
GATE_W, GATE_H = 88, 96
PASSAGE = (28, 32, 38)  # its left edge, width and height, from the foot up
DOOR_W, DOOR_H = 16, 38
CITY_W, CITY_H = 288, 66
FLOOR = 32

PLUM_ROCK = tones("6a6780", "8f8ca2", "b6b3c6")
# style: wall tones, how the wall is laid, house walls, roofs, paving
STYLES = {
    "home": (CASTLE_STONE, "brick", CASTLE_WALL, CASTLE_ROOF, tones("a8987a", "c4b594", "d8cbae")),
    "xich_viem": (BRICK, "brick", CREAM, RED_ROOF, tones("a5785c", "c49878", "d8b094")),
    "bac_mac": (TIMBER, "logs", FELT, TIMBER, tones("8fa258", "a9ba6e", "bfce86")),
    "thuong_lan": (GRANITE, "block", CREAM, SEA_ROOF, tones("8c98a2", "aab6be", "c4ced4")),
    "hoang_tho": (EARTH, "earth", EARTH, GOLD_ROOF, tones("b8935a", "d4b078", "e6c894")),
    "tu_van": (PLUM_ROCK, "block", CREAM, PLUM_ROOF, tones("8a8698", "aaa6b6", "c4c0ce")),
    "thanh_khau": (MOSS_WALL, "brick", CREAM, JADE_ROOF, tones("7c8a68", "9cab86", "b6c4a0")),
    "hac_phong": (BASALT, "block", tones("4a4650", "6a6672", "8a8692"), CROW_ROOF, tones("4c4a56", "64626e", "7c7a88")),
    "bach_ngoc": (MARBLE, "smooth", MARBLE, TEAL_ROOF, tones("b4b8b6", "d4d8d4", "e8ece8")),
}


def lay(c: Canvas, x0: int, y0: int, w: int, h: int, look: tuple, kind: str, seed: int = 1) -> None:
    """Fills a stretch of wall; seamless sideways over multiples of 16 (logs: 64)."""
    dark, base, light = look
    rng = random.Random(seed)
    shade = mix(base, dark, 0.45)
    c.rect(x0, y0, w, h, base)
    if kind == "logs":
        for x in range(w):
            step = x % 8
            color = (dark, light, light, base, base, base, shade, dark)[step]
            c.vline(x0 + x, y0, y0 + h - 1, color)
        for x in range(3, w, 8):
            for y in range(y0 + rng.randint(3, 9), y0 + h - 2, 13):
                c.vline(x0 + x, y, y + 1, dark)
        for y in (y0 + 5, y0 + h - 12):
            c.rect(x0, y, w, 3, mix(base, dark, 0.7))
            c.hline(x0, x0 + w - 1, y, base)
    elif kind == "earth":
        for y in range(h):
            if y % 6 == 0:
                c.hline(x0, x0 + w - 1, y0 + y, shade)
            elif y % 6 == 1:
                c.hline(x0, x0 + w - 1, y0 + y, mix(base, light, 0.6))
        for _ in range(w * h // 40):
            c.px(x0 + rng.randrange(w), y0 + rng.randrange(h), rng.choice((shade, light)))
        for x in range(6, w, 16):  # the holes the frame's beams left
            for y in range(y0 + 9, y0 + h - 4, 12):
                c.rect(x0 + x, y, 2, 2, dark)
    elif kind == "smooth":
        for y in range(0, h, 14):
            c.hline(x0, x0 + w - 1, y0 + y, shade)
            for x in range((y // 14 % 2) * 16, w, 32):
                c.vline(x0 + x, y0 + y, min(y0 + y + 13, y0 + h - 1), shade)
        c.hline(x0, x0 + w - 1, y0 + 3, P["gold"])
        c.hline(x0, x0 + w - 1, y0 + 4, P["gold_dark"])
    else:
        high, wide = (5, 8) if kind == "brick" else (8, 16)
        for row, y in enumerate(range(0, h, high)):
            for x in range(-wide, w + wide, wide):
                left = x + (row % 2) * (wide // 2)
                tone = rng.choice((base, base, base, mix(base, light, 0.5), mix(base, dark, 0.25))) if 0 <= left <= w - wide else base
                for yy in range(y, min(y + high, h)):
                    for xx in range(max(0, left), min(w, left + wide)):
                        color = dark if yy == y + high - 1 or xx == left + wide - 1 else light if yy == y else tone
                        c.px(x0 + xx, y0 + yy, mix(base, color, 0.6) if color in (dark, light) else color)
    c.rect(x0, y0 + h - 4, w, 4, shade)
    c.hline(x0, x0 + w - 1, y0 + h - 1, dark)


def battlements(c: Canvas, x0: int, top: int, w: int, look: tuple, kind: str) -> None:
    dark, base, light = look
    if kind == "logs":  # sharpened trunks
        for x in range(w):
            step = x % 8
            start = top + (4 - step if step < 4 else step - 3)
            c.vline(x0 + x, start, top + CRENEL - 1, (dark, light, light, base, base, base, dark, dark)[step])
            c.px(x0 + x, start - 1, INK)
        return
    for x in range(0, w, 16):
        c.rect(x0 + x + 1, top + 1, 10, CRENEL - 1, base)
        c.rect(x0 + x + 1, top + 1, 10, 2, light)
        c.vline(x0 + x + 10, top + 2, top + CRENEL - 1, dark)
        c.hline(x0 + x + 1, x0 + x + 10, top, INK)
        c.vline(x0 + x, top + 1, top + CRENEL - 4, INK)
        c.vline(x0 + x + 11, top + 1, top + CRENEL - 4, INK)
        c.rect(x0 + x + 5, top + 4, 2, 4, INK)  # a loophole
        c.rect(x0 + x + 11, top + CRENEL - 3, 6 if x + 16 <= w else 5, 3, base)
        c.hline(x0 + x + 12, min(x0 + x + 15, x0 + w - 1), top + CRENEL - 4, INK)
    c.rect(x0, top + CRENEL - 3, 1, 3, base)
    c.hline(x0, x0 + w - 1, top + CRENEL - 1, dark)


def dress(c: Canvas, style: str) -> None:
    """What makes this nation's wall its own."""
    look = STYLES[style][0]
    rng = random.Random(3)
    if style == "xich_viem":
        for x in (20, 52):
            c.rect(x - 2, 20, 5, 2, P["wood_deep"])
            c.vline(x, 22, 26, P["wood_deep"])
            c.rect(x - 1, 16, 3, 4, hex_color("f07a28"))
            c.px(x, 14, hex_color("f07a28"))
            c.vline(x, 17, 19, hex_color("ffe27a"))
    elif style == "thanh_khau":
        for x in range(0, WALL_W):
            drop = rng.choice((0, 0, 1, 2, 3, 5))
            c.vline(x, CRENEL, CRENEL + drop, P["leaf"] if drop % 2 else P["leaf_light"])
        for x in (16, 48):
            c.ellipse(x + 0.5, 27.5, 6, 6, INK)
            c.ellipse(x + 0.5, 27.5, 5, 5, JADE_ROOF[0])
            c.ellipse(x + 0.5, 27.5, 3.4, 3.4, JADE_ROOF[2])
            c.ellipse(x + 0.5, 27.5, 1.4, 1.4, P["gold"])
    elif style == "hac_phong":
        for x in range(3, WALL_W, 8):
            for i in range(15):  # stakes at the foot, leaning out
                c.px(x + (i % 5 == 0), WALL_H - 1 - i, TIMBER[2] if i > 11 else TIMBER[1])
                c.px(x + 1, WALL_H - 1 - i, TIMBER[0])
        c.rect(30, 20, 4, 6, hex_color("f0b040"))
        c.rect(31, 19, 2, 1, hex_color("f0b040"))
    elif style == "thuong_lan":
        for y in range(WALL_H - 8, WALL_H):  # the moat
            c.hline(0, WALL_W - 1, y, hex_color("3f7fa8"))
        for i, x in enumerate(range(2, WALL_W, 11)):
            c.hline(x, min(WALL_W - 1, x + 4), WALL_H - 7 + i % 3 * 2, hex_color("9fd0e0"))
        c.rect(0, CRENEL, WALL_W, 3, SEA_ROOF[1])
        c.hline(0, WALL_W - 1, CRENEL + 2, SEA_ROOF[0])
    elif style == "tu_van":
        c.rect(0, CRENEL, WALL_W, 4, PLUM_ROOF[1])
        for x in range(0, WALL_W, 4):
            c.vline(x, CRENEL, CRENEL + 3, PLUM_ROOF[0])
        c.hline(0, WALL_W - 1, CRENEL + 4, look[0])
    elif style == "home":
        for x in (24,):
            c.rect(x, 16, 16, 24, P["red_dark"])
            c.rect(x + 1, 16, 14, 23, P["red"])
            c.ellipse(x + 8, 27, 4, 4, P["gold"])
            c.ellipse(x + 8, 27, 2, 2, P["red"])


def wall(style: str) -> Canvas:
    look, kind = STYLES[style][:2]
    c = Canvas(WALL_W, WALL_H)
    lay(c, 0, CRENEL, WALL_W, WALL_H - CRENEL, look, kind, 7)
    battlements(c, 0, 0, WALL_W, look, kind)
    dress(c, style)
    return c


def gate(style: str) -> Canvas:
    look, kind, houses, roofs, _floor = STYLES[style]
    c = Canvas(GATE_W, GATE_H)
    top = GATE_H - WALL_H - 8
    lay(c, 4, top, GATE_W - 8, WALL_H + 8, look, kind, 11)
    c.vline(4, top, GATE_H - 1, INK)
    c.vline(GATE_W - 5, top, GATE_H - 1, INK)
    # The gatehouse over the passage: a hall, or a watch platform of logs.
    k = Castle(GATE_W, GATE_H)
    if style == "bac_mac":
        for x in (10, 30, 56, 76):
            k.c.rect(x, 12, 3, top - 11, TIMBER[0])
            k.c.vline(x, 12, top, TIMBER[2])
        k.c.rect(6, top - 7, GATE_W - 12, 3, TIMBER[1])
        k.c.rect(6, top - 2, GATE_W - 12, 3, TIMBER[1])
        k.roof(k.mid - 0.5, 14, 40, 10, FELT)
        for x in range(10, 78, 9):
            k.c.rect(x, 14, 4, 3, hex_color("b8462e"))
    else:
        dark, base, light = houses
        k.c.rect(10, top - 14, GATE_W - 20, 15, base)
        k.c.rect(10, top - 1, GATE_W - 20, 2, dark)
        for x in range(13, GATE_W - 16, 10):
            k.c.rect(x + 1, top - 10, 5, 6, P["door"])
            k.c.vline(x + 3, top - 10, top - 5, roofs[2])
        for x in (10, GATE_W - 12):
            k.c.rect(x, top - 14, 2, 14, roofs[0])
        k.roof(k.mid - 0.5, top - 14, 41, 9, roofs)
        k.c.rect(25, top - 27, 38, 5, base)
        k.roof(k.mid - 0.5, top - 27, 24, 6, roofs)
        k.c.rect(28, top - 34, 32, 2, roofs[0])
        if style in ("bach_ngoc", "hoang_tho", "home"):
            k.c.hline(28, 59, top - 34, P["gold"])
    k.c.outline(INK)
    c.paste(k.c, 0, 0)
    x, w, h = PASSAGE
    foot = GATE_H - 1
    c.rect(x - 3, foot - h - 2, w + 6, h + 3, mix(look[0], INK, 0.35))
    c.rect(x - 2, foot - h - 1, w + 4, h + 2, look[2])
    c.rect(x, foot - h + 1, w, h, hex_color("2a1c16"))
    for i in range(w // 2):  # light at the far end
        reach = w // 2 - i
        if reach < 9:
            c.vline(x + i, foot - 20 + (8 - reach) // 3, foot, mix(hex_color("2a1c16"), STYLES[style][4][1], 0.55))
            c.vline(x + w - 1 - i, foot - 20 + (8 - reach) // 3, foot, mix(hex_color("2a1c16"), STYLES[style][4][1], 0.55))
    return c


def door(style: str) -> Canvas:
    planks = tones("3b2617", "6b4423", "8a5a30") if style != "hac_phong" else tones("24242c", "3e3e4a", "5c5c6c")
    if style in ("xich_viem", "bach_ngoc", "home"):
        planks = tones("5e1c14", "96301f", "b84a34")
    c = Canvas(DOOR_W * 3, DOOR_H)
    for stage in range(3):
        rng = random.Random(stage * 5 + 2)
        x0 = stage * DOOR_W
        for x in range(DOOR_W):
            c.vline(x0 + x, 0, DOOR_H - 1, planks[0] if x % 5 == 4 or x == 0 else planks[2] if x % 5 == 0 else planks[1])
        for y in (5, 18, 31):  # iron bands and studs
            c.rect(x0, y, DOOR_W, 3, hex_color("4a4e5c"))
            c.hline(x0, x0 + DOOR_W - 1, y, hex_color("7d8496"))
            for x in range(2, DOOR_W, 4):
                c.px(x0 + x, y + 1, P["gold"])
        c.rect(x0 + 11, 13, 3, 4, P["gold_dark"])
        for _ in range((0, 5, 12)[stage]):  # cracks, then holes
            x, y = rng.randrange(2, DOOR_W - 2), rng.randrange(3, DOOR_H - 6)
            for i in range(rng.randint(4, 8)):
                c.px(x0 + min(DOOR_W - 1, max(0, x + rng.randint(-1, 1))), min(DOOR_H - 1, y + i), INK)
        if stage == 2:
            for x, y, w, h in ((3, 10, 4, 6), (8, 23, 5, 6)):
                c.rect(x0 + x, y, w, h, INK)
                c.px(x0 + x, y + h - 1, planks[1])
    return c


def house(style: str, seed: int):
    """A house of the town in the nation's own style, cut to its size."""
    _look, _kind, walls, roofs, _floor = STYLES[style]
    rng = random.Random(seed)
    k = Castle(56, 62)
    m = k.mid
    half = rng.choice((11, 13, 15))
    if style == "bac_mac":
        yurt(k, m, k.foot, half + 1, seed % 5 == 0)
    else:
        top = k.hall(k.foot, half, 13, walls, roofs, 6, True)
        k.c.rect(m - 3, k.foot - 9, 7, 10, P["door"])
        k.c.vline(m, k.foot - 9, k.foot, P["wood_dark"])
        for x in (m - half + 2, m + half - 6):
            k.c.rect(x, k.foot - 9, 5, 5, P["door"])
            k.c.rect(x + 1, k.foot - 8, 3, 3, hex_color("f4c25a") if style == "hac_phong" or rng.random() < 0.3 else roofs[2])
        if seed % 3 != 1 or style == "tu_van":
            top = k.hall(top, half - 4, 9, walls, roofs, 5)
        if style == "tu_van" and seed % 3 == 0:
            top = k.hall(top, half - 8, 6, walls, roofs, 4)
        if seed % 2:  # an awning over a shop
            for x in range(m - half, m + half + 1):
                k.c.rect(x, k.foot - 12, 1, 3, roofs[1] if x // 3 % 2 else hex_color("f6ecd2"))
        for x in (m - half - 2, m + half + 1):
            k.c.rect(x, k.foot - 11, 2, 3, hex_color("f0a030") if style != "bach_ngoc" else P["gold"])
    k.c.outline(INK)
    return k.c.image.crop(k.c.image.getbbox())


def city(style: str) -> Canvas:
    c = Canvas(CITY_W, CITY_H)
    look, _kind, _walls, roofs, floor = STYLES[style]

    def put(art, mid: int, foot: int) -> None:
        for shift in (-CITY_W, 0, CITY_W):  # over the edge and in again on the other side
            x = mid - art.width // 2 + shift
            if -art.width < x < CITY_W:
                part = Canvas(CITY_W + 2 * art.width, CITY_H)
                part.image.paste(art, (x + art.width, foot - art.height + 1))
                c.image.alpha_composite(part.image.crop((art.width, 0, art.width + CITY_W, CITY_H)))

    c.rect(0, CITY_H - 6, CITY_W, 6, floor[1])
    # Far roofs in haze, then the street's own houses.
    haze = Canvas(CITY_W, CITY_H)
    haze.paste(c, 0, 0)
    for i, x in enumerate(range(12, CITY_W, 36)):
        put(house(style, i * 7 + 3), x, CITY_H - 16 - i % 2 * 4)
    for y in range(CITY_H):
        for x in range(CITY_W):
            color = c.get(x, y)
            if color[3] and y < CITY_H - 6:
                c.px(x, y, mix(color, hex_color("cfe0ec"), 0.42))
    rng = random.Random(9)
    at = 18
    i = 0
    while at < CITY_W:
        put(house(style, i * 5 + 1), at, CITY_H - 3 - i % 2 * 2)
        at += 36
        i += 1
    for x in range(CITY_W):  # the kerb
        c.px(x, CITY_H - 2, floor[0])
        c.px(x, CITY_H - 1, mix(floor[0], floor[1], 0.5))
    for x in range(0, CITY_W, 36):  # lamps, barrels and greens between the doors
        if rng.random() < 0.5:
            c.rect(x - 2, CITY_H - 8, 5, 6, P["wood"])
            c.hline(x - 2, x + 2, CITY_H - 7, P["wood_deep"])
            c.hline(x - 2, x + 2, CITY_H - 4, P["wood_deep"])
        else:
            c.vline(x, CITY_H - 18, CITY_H - 2, P["wood_deep"])
            c.rect(x - 2, CITY_H - 18, 5, 5, hex_color("e8583a"))
            c.rect(x - 1, CITY_H - 17, 3, 3, hex_color("ffd070"))
    return c


def floor(style: str) -> Canvas:
    dark, base, light = STYLES[style][4]
    c = Canvas(FLOOR, FLOOR, base)
    rng = random.Random(6)
    soft = mix(base, dark, 0.5)
    if style in ("bac_mac", "hoang_tho"):
        for _ in range(60):
            x, y = rng.randrange(FLOOR), rng.randrange(FLOOR)
            c.hline(x, min(FLOOR - 1, x + rng.randint(0, 2)), y, rng.choice((soft, mix(base, light, 0.6))))
        return c
    for row in range(4):
        y = row * 8
        c.hline(0, FLOOR - 1, y + 7, soft)
        for x in range(row % 2 * 8, FLOOR + 1, 16):
            c.vline(x % FLOOR, y, y + 6, soft)
        for x in range(row % 2 * 8, FLOOR, 16):
            if rng.random() < 0.4:
                tone = mix(base, rng.choice((light, dark)), 0.18)
                for yy in range(y, y + 7):
                    for xx in range(x + 1, x + 16):
                        c.px(xx % FLOOR, yy, tone)
    return c


def ladder() -> Canvas:
    """As tall as the wall and a little more; the game draws it leaning on it."""
    c = Canvas(11, WALL_H + 4)
    for y in range(3, WALL_H + 3, 5):
        c.rect(2, y, 7, 2, TIMBER[2])
        c.hline(2, 8, y + 1, TIMBER[1])
    for x in (1, 8):
        c.vline(x, 1, WALL_H + 2, TIMBER[2])
        c.vline(x + 1, 1, WALL_H + 2, TIMBER[0])
    c.outline(INK)
    return c


def ram() -> Canvas:
    """The ram our front row swings at the gate, seen from behind its bearers (a trunk with an iron head)."""
    c = Canvas(20, 40)
    c.rect(5, 9, 10, 28, TIMBER[1])
    c.rect(6, 9, 3, 28, TIMBER[2])
    c.rect(13, 9, 2, 28, TIMBER[0])
    c.ellipse(10, 6.5, 6, 5.5, hex_color("4a4e5c"))
    c.ellipse(8.5, 5, 2.4, 2.4, hex_color("8d94a6"))
    for y in (14, 24, 33):
        c.rect(2, y, 16, 2, P["rope"])
    c.outline(INK)
    return c


def draw_all() -> None:
    for style in STYLES:
        wall(style).save(f"siege/{style}_wall.png")
        gate(style).save(f"siege/{style}_gate.png")
        door(style).save(f"siege/{style}_door.png")
        city(style).save(f"siege/{style}_city.png")
        floor(style).save(f"siege/{style}_floor.png")
    ladder().save("siege/ladder.png")
    ram().save("siege/ram.png")


if __name__ == "__main__":
    draw_all()
