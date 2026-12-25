"""The pictures of the Học quán's techniques (GDD §56b, M30a): one 60×30 scene each. Uses the finished
sprites in assets/, so generate.py calls it last; also runs by itself: python tech_art.py"""

import math
import random

from pixel import Canvas, P, hex_color
from scene import (BLUE, GREEN, INK, PLUM, RED, glow, ground, house, image, lantern, man, mix, put, ridge, sky, stand,
                   walker)

W, H = 60, 30


def day(seed: int, horizon: int = 17) -> Canvas:
    c = Canvas(W, H)
    sky(c, "7cc4ea", "f4f0d0", horizon, 4)
    ridge(c, seed, horizon + 1, 8, "86b3a4", "a6cbb2", 13)
    return c


def room(wall: str = "6a4638", floor: str = "8a6248") -> Canvas:
    c = Canvas(W, H)
    c.rect(0, 0, W, H, hex_color(wall))
    for x in range(0, W, 10):
        c.vline(x, 0, 21, mix(hex_color(wall), (20, 10, 10), 0.3))
    c.rect(0, 22, W, 8, hex_color(floor))
    c.hline(0, W - 1, 22, mix(hex_color(floor), (20, 10, 10), 0.35))
    return c


def wheel(c: Canvas, cx: int, cy: int, r: int) -> None:
    for i in range(120):
        a = i / 120 * math.tau
        c.px(round(cx + math.cos(a) * r), round(cy + math.sin(a) * r), P["wood_dark"])
        c.px(round(cx + math.cos(a) * (r - 1)), round(cy + math.sin(a) * (r - 1)), P["wood"])
    for i in range(8):
        a = i / 8 * math.tau
        for d in range(r):
            c.px(round(cx + math.cos(a) * d), round(cy + math.sin(a) * d), P["wood"])
        c.rect(round(cx + math.cos(a) * r) - 1, round(cy + math.sin(a) * r) - 1, 3, 3, P["wood_light"])
    c.rect(cx - 1, cy - 1, 3, 3, P["wood_dark"])


def irrigation() -> Canvas:
    c = day(3, 14)
    c.rect(0, 14, W, 16, P["paddy"])
    for y in range(16, H, 4):
        c.rect(0, y, W, 1, P["bund_dark"])
        for x in range(y % 3, W, 3):
            c.px(x, y - 1, P["leaf_light"])
    c.rect(26, 14, 9, 16, P["paddy_water"])
    c.rect(0, 22, 30, 4, P["paddy_water"])
    for x, y in ((28, 17), (31, 21), (4, 23), (14, 24), (29, 27)):
        c.hline(x, x + 3, y, hex_color("d8f0f4"))
    wheel(c, 40, 16, 11)
    stand(c, walker("villager_a"), 12, 21, half=3)
    return c


def prospecting() -> Canvas:
    c = day(7)
    ground(c, 3, 18, "a99a83", "8a7d68", "c4b69c")
    for y in range(3, 26):
        half = 6 + round((y - 3) * 0.8)
        c.hline(22 - half, 22 + half, y, P["rock_light"] if (22 - half + y) % 7 == 0 else P["rock"])
        c.hline(24 + half // 3, 22 + half, y, P["rock_dark"])
    c.rect(15, 12, 14, 14, P["wood"])
    c.rect(17, 14, 10, 12, P["door"])
    c.hline(15, 28, 12, P["wood_light"])
    for x, y in ((9, 21), (33, 14), (36, 22), (20, 7)):  # veins of ore
        c.rect(x, y, 3, 3, P["ore_dark"])
        c.rect(x, y, 2, 2, P["ore"])
        c.px(x, y, P["ore_light"])
    c.rect(41, 20, 12, 5, P["wood_dark"])
    c.rect(42, 21, 10, 3, P["wood"])
    for x in (42, 45, 48):
        c.rect(x, 17, 4, 4, P["ore_dark"])
        c.rect(x, 18, 3, 2, P["ore"])
        c.px(x + 1, 17, P["ore_light"])
    for x in (43, 49):
        c.rect(x, 24, 3, 3, INK)
    c.hline(28, 59, 27, P["rock_dark"])
    return c


def architecture() -> Canvas:
    c = Canvas(W, H)
    c.rect(0, 0, W, H, P["wood_dark"])
    for y in range(4, H, 7):
        c.hline(0, W - 1, y, P["wood_deep"])
    c.rect(6, 3, 48, 25, hex_color("2c4f7c"))  # a plan in white lines
    c.rect(4, 2, 3, 27, P["wood_light"])
    c.rect(53, 2, 3, 27, P["wood_light"])
    line, dim = hex_color("dcecff"), hex_color("45709f")
    for x in range(10, 52, 5):
        c.vline(x, 3, 27, dim)
    for y in range(6, 28, 5):
        c.hline(7, 52, y, dim)
    for y, half in ((8, 7), (15, 11), (22, 15)):
        c.hline(24 - half, 24 + half, y, line)
        c.px(24 - half - 1, y - 1, line)
        c.px(24 + half + 1, y - 1, line)
        c.hline(24 - half + 3, 24 + half - 3, y - 2, line)
        c.vline(24 - half + 4, y, y + 4, line)
        c.vline(24 + half - 4, y, y + 4, line)
        c.vline(24, y + 1, y + 4, line)
    c.vline(24, 3, 5, line)
    c.hline(10, 38, 27, line)
    for i in range(12):  # dividers
        c.px(46 - i // 3, 9 + i, P["gold"])
        c.px(46 + i // 3, 9 + i, P["gold"])
    c.rect(45, 7, 3, 3, P["gold_dark"])
    return c


def logistics() -> Canvas:
    c = day(12)
    ground(c, 5, 18, "c4ab72", "a78f5a", "d9c48e")
    for x, y in ((9, 21), (24, 20)):
        put(c, house("granary"), x, y)
    cart = image("map", "cart")
    stand(c, cart.crop((0, 0, 15, cart.height)), 45, 27, half=7)
    for x, y in ((10, 24), (18, 24), (6, 28), (14, 28), (22, 28)):  # sacks of rice
        c.ellipse(x, y - 1, 4.2, 3.4, INK)
        c.ellipse(x, y - 1, 3.2, 2.4, P["paper"])
        c.px(x, y - 3, P["wood"])
    return c


def industry() -> Canvas:
    c = Canvas(W, H)
    sky(c, "f0a868", "fff0c8", 20, 4)
    ridge(c, 5, 20, 7, "b98472", "cf9c84", 13)
    ground(c, 9, 20, "b99c6a", "9a7f52", "cfb482")
    for x, y, r in ((13, 3, 3), (16, 6, 2), (43, 2, 3), (40, 5, 2)):
        c.ellipse(x, y, r + 0.5, r, hex_color("f3e6d8"))
    for name, x, y in (("forge", 11, 21), ("market", 29, 20), ("lumber_mill", 48, 21), ("academy", 20, 28), ("forge", 39, 29)):
        put(c, house(name), x, y)
    return c


def steel() -> Canvas:
    c = room("4a3038", "5f443c")
    glow(c, 30, 14, 34, (255, 140, 50), 0.55)
    c.rect(20, 22, 20, 6, P["wood_dark"])
    c.rect(14, 16, 32, 4, hex_color("5a6070"))
    c.hline(14, 45, 16, hex_color("a9b2c4"))
    c.rect(24, 20, 12, 3, hex_color("424756"))
    for x in range(12, 50):  # the blade, white hot at its tip
        c.vline(x, 12 if x < 46 else 13, 14, mix((255, 110, 40), (255, 250, 200), (x - 12) / 38))
    c.rect(8, 10, 3, 7, P["gold_dark"])
    c.rect(3, 12, 6, 3, P["wood_light"])
    for x, y in ((26, 6), (31, 3), (36, 7), (40, 4), (22, 9), (44, 9), (33, 8), (29, 10)):
        c.rect(x, y, 1, 2, hex_color("fff0a0"))
    return c


def armor() -> Canvas:
    c = room("41506a", "5a4a48")
    c.vline(29, 17, 27, P["wood_dark"])
    c.vline(30, 17, 27, P["wood"])
    c.rect(24, 26, 12, 2, P["wood"])
    plate, lit, dark = P["rock_light"], P["white"], P["rock_dark"]
    c.rect(21, 9, 18, 13, INK)
    c.rect(16, 9, 5, 7, INK)
    c.rect(39, 9, 5, 7, INK)
    c.rect(17, 10, 4, 5, P["red"])
    c.rect(39, 10, 4, 5, P["red"])
    for y in range(10, 21):
        for x in range(22, 38):
            c.px(x, y, dark if y % 3 == 0 else lit if (x + y // 3) % 4 == 0 else plate)
    c.rect(22, 16, 16, 2, P["red_dark"])
    c.rect(28, 15, 4, 4, P["gold"])
    c.ellipse(30, 5.5, 5.5, 4.5, INK)  # the helmet
    c.ellipse(30, 5.5, 4.5, 3.5, plate)
    c.rect(25, 7, 10, 1, P["gold"])
    c.rect(29, 0, 2, 3, P["red"])
    c.px(28, 4, lit)
    for x in (8, 51):  # round shields on the wall
        c.ellipse(x + 0.5, 12, 6, 6, INK)
        c.ellipse(x + 0.5, 12, 5, 5, P["red"])
        c.ellipse(x + 0.5, 12, 2, 2, P["gold"])
    return c


def bows() -> Canvas:
    c = day(18)
    ground(c, 4, 18, "8fbf66", "76a552", "aad67e")
    c.rect(50, 18, 2, 10, P["wood_dark"])
    for r, color in ((9, INK), (8, P["wall"]), (6, P["red"]), (3.6, P["wall"]), (1.8, P["red"])):
        c.ellipse(49, 14, r * 0.7, r, color)
    for x, y in ((40, 13), (43, 17)):
        c.hline(x - 5, x + 5, y, P["wood"])
        c.px(x - 6, y - 1, P["white"])
        c.px(x - 6, y + 1, P["white"])
    stand(c, man("crossbow_pro", BLUE, "attack", 2), 10, 26)
    stand(c, man("elite_archer", RED, "attack", 1), 23, 28)
    c.hline(29, 33, 15, P["wood"])
    return c


def cavalry() -> Canvas:
    c = Canvas(W, H)
    sky(c, "f0a060", "ffe9b4", 19, 4)
    ridge(c, 25, 20, 8, "c08468", "d69c7c", 15)
    ground(c, 6, 19, "c9a566", "ab8850", "dfc084")
    for x, foot, frame in ((15, 25, 1), (31, 28, 0), (47, 26, 1)):
        stand(c, man("lancer_cavalry", RED, "charge", frame), x, foot, half=8)
        for i in range(3):
            c.ellipse(x - 11 - i * 2, foot - 1 - i, 1.6, 1.3, hex_color("efd9a8"))
    return c


def gunpowder() -> Canvas:
    c = Canvas(W, H)
    sky(c, "2c2a52", "8a4a5c", 20, 5)
    ridge(c, 33, 21, 7, "3c2f4e", "", 13)
    ground(c, 7, 20, "5a4650", "483842", "6b5660")
    stand(c, man("light_artillery", RED, "attack", 0), 14, 27, half=9)
    glow(c, 40, 14, 24, (255, 150, 50), 0.8)
    for r, color in ((9, "c23a1e"), (7, "f0762e"), (5, "ffc04a"), (2.6, "fff6c8")):
        c.ellipse(42, 14, r * 1.1, r, hex_color(color))
    rng = random.Random(4)
    for _ in range(26):
        a, d = rng.random() * math.tau, rng.uniform(9, 16)
        c.px(int(42 + math.cos(a) * d * 1.1), int(14 + math.sin(a) * d * 0.8), hex_color(rng.choice(("ffd25a", "ff8a3a", "5a4048"))))
    return c


def schooling() -> Canvas:
    c = room("a8845c", "c9a676")
    c.rect(18, 3, 20, 13, P["wood_dark"])  # the lesson on the wall
    c.rect(19, 4, 18, 11, P["paper"])
    for x in (22, 27, 32):
        for y in range(6, 14, 2):
            c.rect(x, y, 2, 1, INK)
    stand(c, man("advisor_m_t1", BLUE), 47, 27, True)
    children = image("map", "child")
    for x, frame in ((8, 0), (18, 1), (28, 0)):
        stand(c, children.crop((frame * 13, 0, 7 + frame * 13, 9)), x, 24, half=3)
        c.rect(x - 4, 25, 9, 2, P["wood"])
        c.rect(x - 2, 24, 4, 1, P["white"])
    return c


def medicine() -> Canvas:
    c = room("5c7a5e", "8d6a4a")
    for x in range(3, 31, 7):  # drawers of herbs
        for y in range(2, 19, 6):
            c.rect(x, y, 6, 5, P["wood_dark"])
            c.rect(x, y, 5, 4, P["wood_light"])
            c.px(x + 2, y + 2, P["gold_dark"])
    for x in (36, 42, 48):  # bundles drying
        c.vline(x, 0, 3, P["rope"])
        for i in range(4):
            c.hline(x - i // 2 - 1, x + i // 2 + 1, 4 + i, P["leaf_light"] if i % 2 else P["leaf"])
    c.rect(33, 23, 24, 3, P["wood_light"])
    c.rect(35, 26, 2, 4, P["wood_dark"])
    c.rect(53, 26, 2, 4, P["wood_dark"])
    c.ellipse(41, 21, 5, 3.2, INK)
    c.rect(37, 17, 9, 3, INK)
    c.rect(38, 18, 7, 4, P["stone_light"])
    for i in range(7):
        c.px(43 + i // 2, 18 - i, P["wood"])
        c.px(44 + i // 2, 18 - i, P["wood_dark"])
    c.ellipse(51, 20, 2.8, 3, P["red_dark"])
    c.rect(50, 16, 2, 2, P["red"])
    stand(c, man("advisor_f_t1", GREEN), 20, 29)
    return c


def tactics() -> Canvas:
    c = Canvas(W, H)
    c.rect(0, 0, W, H, P["hardwood"])
    for y in range(5, H, 8):
        c.hline(0, W - 1, y, P["bowl_dark"])
    c.rect(5, 3, 50, 24, P["paper"])  # a campaign map
    for x in (3, 54):
        c.rect(x, 1, 3, 28, P["wood_dark"])
        c.vline(x + 1, 2, 27, P["wood"])
        c.rect(x, 0, 3, 2, P["gold"])
    for x in range(8, 53):
        y = round(15 + math.sin(x / 6.0) * 4)
        c.rect(x, y, 1, 3, hex_color("7fb0c9"))
    for x, y in ((12, 6), (18, 8), (42, 22), (47, 20)):
        for i in range(4):
            c.hline(x - i, x + i, y + i, P["rock_dark"] if i % 2 else P["rock"])
    for x, y, color in ((11, 21, "3e6fb0"), (17, 23, "3e6fb0"), (22, 20, "3e6fb0"), (40, 7, "c8412e"), (46, 9, "c8412e")):
        c.rect(x, y, 4, 4, INK)
        c.rect(x, y, 3, 3, hex_color(color))
    for i in range(12):  # the planned stroke
        if i % 3:
            c.rect(26 + i, 19 - i, 1, 2, P["red"])
    c.hline(34, 38, 8, P["red"])
    c.vline(38, 8, 12, P["red"])
    return c


def embassy() -> Canvas:
    c = Canvas(W, H)
    sky(c, "8a7cc0", "ffd0b0", 19, 4)
    ridge(c, 44, 20, 9, "8c7aa8", "a994bd", 16)
    ground(c, 8, 19, "b7a06c", "988455", "cbb682")
    for x in (34, 56):  # a gate
        c.rect(x, 5, 3, 21, P["red_dark"])
        c.vline(x, 5, 25, P["red"])
    c.rect(30, 3, 30, 3, P["roof"])
    c.hline(30, 59, 3, P["roof_light"])
    c.px(29, 2, P["roof_dark"])
    c.rect(37, 8, 19, 3, P["gold_dark"])
    lantern(c, 39, 12)
    lantern(c, 50, 12)
    stand(c, man("advisor_m_t3", BLUE), 13, 28, half=8)
    stand(c, man("advisor_f_t3", RED), 46, 28, True, 8)
    c.rect(23, 22, 9, 6, INK)
    c.rect(24, 23, 7, 4, P["red"])
    c.hline(24, 30, 24, P["gold"])
    c.vline(27, 22, 26, P["gold"])
    return c


def statecraft() -> Canvas:
    c = room("7c2c28", "9a6238")
    for x in (4, 52):
        c.rect(x, 0, 4, 24, P["red"])
        c.vline(x, 0, 23, P["red_light"])
        c.rect(x - 1, 22, 6, 3, P["gold_dark"])
    glow(c, 30, 12, 26, (255, 205, 110), 0.4)
    c.ellipse(30, 11, 10, 9, P["gold"])  # the throne
    c.rect(20, 11, 20, 12, P["gold"])
    c.ellipse(30, 11, 7.5, 7, P["red_dark"])
    c.rect(23, 11, 14, 9, P["red_dark"])
    c.rect(20, 19, 20, 4, P["gold_light"])
    c.rect(22, 20, 16, 2, P["red"])
    c.rect(28, 0, 4, 3, P["gold_light"])
    c.rect(18, 23, 24, 2, P["gold_dark"])
    c.rect(14, 25, 32, 2, P["wood_dark"])
    stand(c, man("advisor_m_t2", BLUE), 11, 29, half=7)
    stand(c, man("advisor_m_t3", PLUM), 49, 29, True, 7)
    return c


SCENES = {"irrigation": irrigation, "prospecting": prospecting, "architecture": architecture, "logistics": logistics,
          "industry": industry, "steel": steel, "armor": armor, "bows": bows, "cavalry": cavalry, "gunpowder": gunpowder,
          "schooling": schooling, "medicine": medicine, "tactics": tactics, "embassy": embassy, "statecraft": statecraft}


def draw_all() -> None:
    for name, scene in SCENES.items():
        scene().save(f"techs/{name}.png")


if __name__ == "__main__":
    draw_all()
