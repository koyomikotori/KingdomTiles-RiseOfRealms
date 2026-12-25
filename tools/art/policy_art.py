"""The pictures of the national policies (GDD §56a, M30a): one 120×54 scene each, a painted sky and
ground with the game's own soldiers, officers and buildings on it. Uses the finished sprites in
assets/, so generate.py calls it last; also runs by itself: python policy_art.py"""

import math
import random

from pixel import Canvas, P, hex_color
from scene import (BLUE, GOLD, GREEN, INK, PLUM, RED, banner, glow, ground, house, image, lantern, man, mix, put, ridge,
                   shadow, sky, sprite, stand, tent, walker)

W, H = 120, 54


BUFFALO = [
    "................hh...",
    "...............h.....",
    "..bbbbbbbbbb..hbbb...",
    ".bbllllllbbbbbbbbbbb.",
    ".bblbbbbbbbbbbbbwbbb.",
    "bbbbbbbbbbbbbbbbbbmm.",
    "b.bbbbbbbbbbbb..bbmm.",
    "b.bbbdbbbbdbbb.......",
    "..bbd.....dbbb.......",
    "..bb.......bbb.......",
    "..bb.......b.b.......",
    "..kk.......k.k.......",
]
BUFFALO_COLORS = {"b": "6a6275", "l": "8d86a0", "d": "4d465a", "h": "e8dcc0", "w": "ffffff", "m": "a08c98", "k": "35303f"}


def farming() -> Canvas:
    c = Canvas(W, H)
    sky(c, "7cc4ea", "fdf0c4", 26)
    c.ellipse(94, 13, 6, 6, hex_color("fff6c8"))
    ridge(c, 3, 27, 15, "8fb6c4", "b2d2d4", 21)
    ridge(c, 9, 29, 8, "6da06f", "8dbd7c", 15)
    # Flooded paddies between earth banks, wider toward the front.
    c.rect(0, 28, W, H - 28, P["paddy_water"])
    y, tall = 28, 3
    rng = random.Random(5)
    while y < H:
        c.rect(0, y, W, 1, P["bund"])
        c.rect(0, y + 1, W, 1, P["bund_dark"])
        for x in range(rng.randint(0, 3), W, 4):
            if y + tall < H:
                c.vline(x, y + tall - 1, y + tall, P["paddy_dark"])
                c.px(x + 1, y + tall - 1, P["grass_light"])
        for x in range(0, W, 7):
            c.hline(x + y % 5, x + y % 5 + 2, y + 3, hex_color("bfe2ea"))
        tall += 1
        y += tall + 3
    put(c, house("farm", 1), 15, 34)
    put(c, image("battle", "broadleaf"), 110, 36)
    for x, y0 in ((78, 34), (90, 35)):
        put(c, walker("villager_a", x % 2), x, y0)
    # The ruler opens the season's first furrow.
    c.rect(28, 48, 64, 4, P["dirt"])
    for x in range(28, 92, 3):
        c.px(x, 48 + x % 3, P["dirt_dark"])
        c.px(x + 1, 49, P["dirt_light"])
    for i in range(20):  # the plough beam to the yoke
        c.px(57 + i, 44 - i // 8, P["wood"])
        c.px(57 + i, 45 - i // 8, P["wood_dark"])
    c.rect(54, 44, 4, 5, P["wood_dark"])
    c.rect(56, 48, 5, 2, P["rock_light"])
    sprite(c, BUFFALO, BUFFALO_COLORS, 70, 36)
    stand(c, man("advisor_m_t3", GOLD, "walk"), 48, 51)
    return c


def crafts() -> Canvas:
    c = Canvas(W, H)
    c.rect(0, 0, W, H, hex_color("4a3038"))
    for y in range(3, 36, 6):  # a brick wall
        c.rect(0, y, W, 1, hex_color("38232c"))
        for x in range((y // 6 % 2) * 6, W, 12):
            c.rect(x, y, 1, 6, hex_color("38232c"))
    c.rect(0, 0, W, 4, P["wood_deep"])
    for x in (4, 58, 112):
        c.rect(x, 0, 4, 38, P["wood_dark"])
        c.rect(x, 0, 1, 38, P["wood"])
    c.rect(0, 37, W, H - 37, hex_color("6b4c40"))
    rng = random.Random(4)
    for _ in range(60):
        c.px(rng.randrange(W), rng.randrange(38, H), hex_color(rng.choice(("553a32", "82604e"))))
    # Weapons on the wall.
    for x in (66, 74, 82):
        c.vline(x, 9, 24, P["rock_light"])
        c.vline(x + 1, 9, 22, P["rock"])
        c.hline(x - 2, x + 3, 24, P["gold"])
        c.vline(x, 25, 28, P["wood"])
    for x in (94, 105):
        c.ellipse(x, 17, 5, 6, P["red_dark"])
        c.ellipse(x, 17, 4, 5, P["red"])
        c.ellipse(x, 17, 1.6, 2, P["gold"])
    # The furnace.
    c.rect(12, 10, 32, 34, INK)
    c.rect(13, 11, 30, 32, P["stone_dark"])
    for y in range(12, 42, 5):
        c.rect(13, y, 30, 1, hex_color("665c4c"))
    c.rect(20, 0, 16, 11, P["stone_dark"])
    c.rect(19, 24, 18, 17, INK)
    for y in range(25, 41):
        t = (y - 25) / 15
        half = 4 + int(4 * t)
        c.rect(28 - half, y, half * 2, 1, mix((255, 120, 30), (255, 244, 170), t))
    glow(c, 28, 34, 58, (255, 140, 50), 0.5)
    # Anvil, hot blade and sparks.
    c.rect(56, 45, 12, 5, P["wood_dark"])
    c.rect(53, 40, 18, 3, hex_color("5a6070"))
    c.rect(53, 40, 18, 1, hex_color("a9b2c4"))
    c.rect(58, 43, 8, 2, hex_color("424756"))
    c.rect(56, 39, 16, 1, hex_color("ffd25a"))
    for x, y in ((62, 33), (58, 35), (66, 34), (70, 36), (55, 32), (64, 29), (72, 32), (60, 30)):
        c.px(x, y, hex_color("fff0a0"))
        c.px(x, y + 1, hex_color("ff9a3a"))
    stand(c, man("bandit_thug", (150, 90, 60), "attack", 1), 46, 51)
    stand(c, man("swordsman", (110, 130, 90), "attack", 1), 82, 51, True)
    stand(c, man("advisor_f_t1", PLUM), 106, 52, True)
    return c


def works() -> Canvas:
    c = Canvas(W, H)
    sky(c, "5fa9df", "d6eef4", 34)
    for x, y in ((14, 14), (100, 9)):
        put(c, image("battle", "cloud"), x, y)
    ridge(c, 14, 34, 12, "8db4c6", "a8cad4", 19)
    ground(c, 2, 34, "d2b483", "b99a68", "e2c99a")
    # A tower going up, its upper floors still behind scaffolding.
    put(c, house("grand_temple"), 60, 51)
    pole, light = P["wood_dark"], P["wood_light"]
    for x in (34, 46, 73, 85):
        c.vline(x, 5, 50, pole)
        c.vline(x + 1, 5, 50, light)
    for y in (9, 20, 31):
        for x0, x1 in ((31, 49), (71, 89)):
            c.rect(x0, y, x1 - x0, 2, light)
            c.hline(x0, x1 - 1, y + 2, pole)
    for i in range(10):
        c.px(35 + i, 30 - i, pole)
        c.px(84 - i, 30 - i, pole)
    for x, y, look in ((80, 20, "villager_b"), (39, 31, "villager_b")):
        put(c, walker(look), x, y)
    # A crane lifting a beam.
    for i in range(34):
        c.rect(108 - i // 2, 48 - i, 2, 1, pole)
    c.hline(80, 104, 14, pole)
    c.vline(97, 15, 24, P["rope"])
    c.rect(91, 25, 13, 3, P["wood"])
    c.hline(91, 103, 25, light)
    for x, y in ((8, 46), (14, 46), (11, 42)):  # cut stone
        c.rect(x, y, 6, 4, INK)
        c.rect(x, y, 5, 3, P["stone_light"])
    for x, look in ((24, "villager_a"), (94, "villager_b")):
        stand(c, walker(look, 1), x, 51, half=3)
    c.rect(20, 40, 8, 2, P["wood"])
    stand(c, man("advisor_m_t2", BLUE), 109, 52, True)
    return c


def levy() -> Canvas:
    c = Canvas(W, H)
    sky(c, "e98a5c", "ffe2a0", 30)
    ridge(c, 21, 31, 13, "a9697a", "c98682", 20)
    ground(c, 6, 31, "b5a35c", "988647", "cbbb74")
    put(c, image("battle", "broadleaf"), 4, 35, dim=0.15, tint=(120, 50, 40))
    for x, foot in ((18, 34), (36, 33), (27, 37)):
        put(c, house("house"), x, foot, dim=0.1, tint=(120, 50, 40))
    for x, foot in ((84, 35), (106, 36)):
        tent(c, x, foot, 11)
    banner(c, 95, 14, 34, RED)
    # Villagers queue at the officer's table and leave as soldiers.
    for x, look in ((8, "villager_a"), (19, "villager_b"), (30, "villager_a"), (41, "villager_b")):
        stand(c, walker(look, x % 2), x, 46, half=3)
    banner(c, 60, 12, 40, RED)
    stand(c, man("advisor_m_t1", BLUE), 62, 45, True)
    c.rect(48, 41, 14, 2, P["wood_light"])
    c.rect(49, 43, 2, 5, P["wood_dark"])
    c.rect(59, 43, 2, 5, P["wood_dark"])
    c.rect(51, 39, 6, 2, P["rice"])
    c.hline(52, 55, 40, P["rock_dark"])
    for i, x in enumerate((78, 90, 102, 114)):
        stand(c, man("spearman", RED, "walk", i % 2), x, 50)
    return c


def drill() -> Canvas:
    c = Canvas(W, H)
    sky(c, "8bbfe6", "f4ecd2", 25)
    ridge(c, 31, 26, 12, "86aec0", "a6c8cf", 18)
    ground(c, 8, 26, "cdb07c", "b2935e", "dfc697")
    for x in range(0, W, 5):  # a palisade
        c.rect(x, 20, 4, 9, P["wood"])
        c.px(x + 1, 19, P["wood"])
        c.px(x + 2, 19, P["wood"])
        c.vline(x + 3, 20, 28, P["wood_dark"])
    c.rect(0, 23, W, 1, P["wood_dark"])
    for x in (9, 40, 71):
        banner(c, x, 6, 27, RED)
    for row, foot in enumerate((36, 43, 50)):
        for i in range(5):
            stand(c, man("elite_spearman", RED, "attack", 2), 12 + i * 14 + row * 3, foot)
    # Straw men to strike at, and the instructor.
    for x, foot in ((88, 36), (113, 37)):
        shadow(c, x, foot, 4)
        c.rect(x, foot - 5, 2, 5, P["wood_dark"])
        c.hline(x - 5, x + 6, foot - 11, P["wood_dark"])
        c.rect(x - 3, foot - 13, 8, 9, INK)
        c.rect(x - 2, foot - 12, 6, 7, P["thatch"])
        c.hline(x - 2, x + 3, foot - 9, P["red"])
        c.ellipse(x + 1, foot - 16, 3.4, 3.4, INK)
        c.ellipse(x + 1, foot - 16, 2.5, 2.5, P["thatch"])
    stand(c, man("general_foot_m_dao_t2", BLUE), 101, 53, True)
    return c


def valor() -> Canvas:
    c = Canvas(W, H)
    sky(c, "1d1b3f", "5b3f78", 34)
    rng = random.Random(8)
    for _ in range(26):
        c.px(rng.randrange(W), rng.randrange(20), hex_color(rng.choice(("fff6d0", "b9b4e6"))))
    c.ellipse(98, 9, 5, 5, hex_color("fdf3c6"))
    ridge(c, 41, 34, 11, "332c57", "", 18)
    c.rect(0, 30, W, H - 30, hex_color("3a2c40"))
    # The crowd behind the ring.
    for i in range(24):
        x = 2 + i * 5 + i % 2
        y = 27 + i % 3
        c.ellipse(x, y, 2.4, 2.6, hex_color(("2a2036", "34283f")[i % 2]))
        c.rect(x - 3, y + 2, 6, 8, hex_color(("41304a", "4d3444", "374060")[i % 3]))
        if i % 4 == 1:
            c.vline(x + 3, y - 3, y + 2, hex_color("4d3444"))
    c.rect(18, 37, 84, 3, P["red_light"])  # the ring
    c.rect(18, 40, 84, 9, P["red"])
    c.rect(18, 49, 84, 5, P["wood_dark"])
    c.rect(18, 49, 84, 1, P["gold"])
    for x in range(21, 102, 8):
        c.rect(x, 51, 4, 1, P["gold_dark"])
    for x in (12, 107):  # torches
        glow(c, x + 1, 25, 26, (255, 150, 60), 0.6)
        c.rect(x, 28, 3, 26, P["wood_dark"])
        c.rect(x - 1, 27, 5, 2, P["gold_dark"])
        put(c, image("effects", "fire").crop((0, 0, 8, 12)), x + 1, 28)
    for i, (x, flip, team) in enumerate(((47, False, BLUE), (73, True, RED))):
        stand(c, man(("general_foot_m_dao_t2", "general_foot_m_thuong_t2")[i], team, "attack", 2 - i), x, 47, flip, 6)
    for x, y in ((60, 30), (58, 27), (62, 27), (60, 25), (56, 30), (64, 30), (60, 33)):
        c.px(x, y, hex_color("fff6c0"))
    return c


def harmony() -> Canvas:
    c = Canvas(W, H)
    sky(c, "8fb8ec", "ffdfe0", 30)
    ridge(c, 52, 31, 16, "9d9cc8", "bdb7d8", 23)
    ridge(c, 55, 33, 8, "7fa58a", "a0c39a", 14)
    c.rect(0, 33, W, H - 33, hex_color("6fb0cf"))
    rng = random.Random(3)
    for _ in range(36):
        x, y = rng.randrange(W), rng.randrange(35, H)
        c.hline(x, x + rng.randint(2, 6), y, hex_color(rng.choice(("a5d6e6", "5c9cc0"))))
    # An arched stone bridge.
    for x in range(8, 112):
        rise = round(9 * math.sin(math.pi * (x - 8) / 103))
        top = 47 - rise
        c.vline(x, top, min(H - 1, top + 5), P["stone"])
        c.px(x, top, P["stone_light"])
        c.px(x, top + 5, P["stone_dark"])
        if x < 16 or x > 103:
            c.vline(x, top + 6, H - 1, P["stone_dark"])
    for x in range(12, 110, 8):
        top = 47 - round(9 * math.sin(math.pi * (x - 8) / 103))
        c.rect(x, top - 5, 2, 5, P["red_dark"])
    for x in range(12, 108):
        c.px(x, 42 - round(9 * math.sin(math.pi * (x - 8) / 103)), P["red_light"])
    # Peach trees in bloom on both banks.
    for tx in (7, 113):
        for x in range(-1, 2):
            c.vline(tx + x, 26, 48, P["trunk"])
        blossom = random.Random(tx)
        for _ in range(95):
            a, r = blossom.random() * math.tau, 13 * math.sqrt(blossom.random())
            x, y = int(tx + math.cos(a) * r), int(19 + math.sin(a) * r * 0.75)
            c.rect(x, y, 2, 2, hex_color(blossom.choice(("ffb3c6", "ff8fab", "ffd6e0", "f0708f"))))
    put(c, man("advisor_f_t3", RED), 50, 38)
    put(c, man("advisor_m_t3", BLUE), 72, 38, True)
    c.rect(59, 27, 5, 4, P["paper"])
    c.rect(58, 26, 1, 6, P["wood"])
    c.rect(64, 26, 1, 6, P["wood"])
    c.px(62, 29, P["red"])
    for x, y in ((38, 9), (60, 6), (81, 11)):  # doves
        c.hline(x, x + 4, y + 1, P["white"])
        c.px(x + 1, y, P["white"])
        c.px(x - 1, y - 1, P["white"])
        c.px(x + 2, y - 1, P["white"])
        c.px(x + 5, y + 1, P["gold"])
    for _ in range(18):
        c.px(rng.randrange(20, 100), rng.randrange(10, H), hex_color("ffb3c6"))
    return c


def trade() -> Canvas:
    c = Canvas(W, H)
    sky(c, "f2b06a", "fff0c2", 30)
    c.ellipse(30, 14, 7, 7, hex_color("fff7d6"))
    ridge(c, 61, 36, 26, "c78d62", "dfab78", 26)
    ridge(c, 64, 38, 12, "a86e4c", "bf855c", 17)
    ground(c, 12, 37, "d9b676", "c09a5c", "eacb92")
    put(c, house("great_wall"), 98, 45)
    c.rect(66, 45, 54, 1, hex_color("a07a48"))
    # A string of pack horses with their drivers.
    for i, x in enumerate((74, 51, 28)):
        shadow(c, x, 51, 9)
        horse = man("light_cavalry", RED, "walk", i % 2)
        sprite(c, HORSE, HORSE_COLORS[i], x - 11, 37)
        if i < 2:
            c.hline(x - 14, x - 9, 43, P["rope"])
    stand(c, walker("villager_a", 0), 91, 51, half=3)
    stand(c, walker("villager_b", 1), 9, 51, half=3)
    return c


HORSE = [
    "..........ggg......kk..",
    ".......grrrrrrg...kbbb.",
    ".......rrrrrrrr..kbbwbb",
    "...bbbbrrssssrrbbkbbbbb",
    "..bbbbbrrsyysrrbbbbb.bb",
    ".kbbbbbrrssssrrbbbb....",
    ".kbbbbbbrrrrrrbbbbb....",
    "kk.bbbbbbbbbbbbbbb.....",
    "k..bbb.......bbbb......",
    "...bb.b......b.bb......",
    "...b..b......b..b......",
    "...b..b......b..b......",
    "...d..d......d..d......",
]
HORSE_COLORS = [
    {"b": "8a5a34", "k": "2e1e14", "w": "ffffff", "r": "c8412e", "s": "f2c23c", "y": "fff0a0", "g": "e8664c", "d": "2e1e14"},
    {"b": "d9c7a4", "k": "8d7350", "w": "2b1d14", "r": "3e6ca8", "s": "f0e2bf", "y": "c8412e", "g": "7fb0dc", "d": "5a4630"},
    {"b": "5f4030", "k": "241610", "w": "ffffff", "r": "4f8f54", "s": "f2c23c", "y": "fff0a0", "g": "8cc67e", "d": "241610"},
]


def envoys() -> Canvas:
    c = Canvas(W, H)
    sky(c, "2f3f78", "f0a27c", 33)
    c.ellipse(24, 30, 8, 8, hex_color("ffe0a0"))
    ridge(c, 71, 34, 9, "54497c", "", 15)
    c.rect(0, 33, W, H - 33, hex_color("3f5f94"))
    rng = random.Random(13)
    for _ in range(46):
        x, y = rng.randrange(W), rng.randrange(35, H)
        c.hline(x, x + rng.randint(2, 7), y, hex_color(rng.choice(("5c80b4", "324c7e", "5c80b4"))))
    for y in range(34, H, 2):  # the sun's road on the water
        half = max(1, 9 - (y - 34) // 3)
        c.hline(24 - half + y % 4, 24 + half - y % 3, y, hex_color("f7c08a"))
    # The envoy's ship: ribbed sails like fans, a high stern and lanterns.
    for x, top, foot, half, color, dark in ((52, 6, 34, 11, "c8412e", "8e2a1e"), (76, 2, 35, 15, "d9563c", "9a3022")):
        c.vline(x, top - 2, foot + 6, P["wood_dark"])
        for y in range(top, foot):
            t = (y - top) / (foot - top)
            left, right = x - round(half * (0.5 + 0.5 * t)), x + round(half * (0.75 + 0.35 * math.sin(t * 3.0)))
            c.hline(left, right, y, hex_color(dark if (y - top) % 6 == 5 else color))
            c.px(left, y, INK)
            c.px(right, y, INK)
            c.hline(left + 1, left + 3, y, hex_color("f08a62" if (y - top) % 6 != 5 else dark))
        c.hline(x - half // 2, x + round(half * 0.75), top - 1, INK)
    for y in range(36, 48):
        t = (y - 36) / 11
        left, right = 32 + round(12 * t), 104 - round(9 * t * t)
        c.hline(left, right, y, P["wood"] if y % 3 else P["wood_dark"])
        c.px(left - 1, y, INK)
        c.px(right + 1, y, INK)
    c.hline(31, 105, 36, P["gold"])
    c.hline(31, 105, 37, P["red_dark"])
    c.hline(44, 95, 48, INK)
    c.rect(94, 27, 12, 9, P["wall"])
    c.rect(92, 24, 16, 3, P["roof"])
    c.hline(93, 106, 24, P["roof_light"])
    c.rect(98, 30, 4, 6, P["door"])
    lantern(c, 107, 27)
    lantern(c, 30, 28)
    put(c, man("advisor_m_t3", GREEN), 42, 37, True)
    put(c, man("spearman", RED), 64, 37, True)
    for x in range(36, 104, 5):
        c.hline(x, x + 3, 48 + x % 3, hex_color("cfe4f2"))
    return c


SCENES = {"farming": farming, "crafts": crafts, "works": works, "levy": levy, "drill": drill, "valor": valor,
          "harmony": harmony, "trade": trade, "envoys": envoys}


def draw_all() -> None:
    for name, scene in SCENES.items():
        scene().save(f"policies/{name}.png")


if __name__ == "__main__":
    draw_all()
