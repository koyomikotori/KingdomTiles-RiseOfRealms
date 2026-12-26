"""Castles (GDD §58a, M31a). Every nation of the realm map builds in its own style: a town and a bigger
capital each (assets/world/castle_<nation>_<town|capital>.png, the banners in a "_team" layer tinted
with whoever holds the place). Then the main castle's pictures, one per level and season
(assets/castles/level_<n>_<season>.png), painted like the policy pictures; the roof and banner
shades of pixel.py in them take the kingdom's color (GameArt.team_tinted).

generate.py calls it last; also runs by itself: python castle_art.py"""

import random

from pixel import Canvas, P, hex_color
from scene import ground, image, man, mix, put, ridge, shadow, sky, stand, walker

INK = hex_color("33211a")
GRAY, GRAY_DARK = hex_color("e0e0e0"), hex_color("909090")


def tones(dark: str, base: str, light: str) -> tuple:
    return hex_color(dark), hex_color(base), hex_color(light)


BRICK = tones("7c3226", "a94a36", "c96a4c")
RED_ROOF = tones("7d1f1a", "b8322a", "e05a44")
CREAM = tones("cfc4aa", "f1ead8", "fffaf0")
TIMBER = tones("5e3a1e", "8a5a30", "b57f48")
FELT = tones("c4b795", "ece2c6", "fff8e2")
GRANITE = tones("6d6a66", "96938c", "bdb9af")
SEA_ROOF = tones("1d4a72", "2f72a4", "5ba4cc")
EARTH = tones("9a7440", "c79c5c", "e2bf80")
GOLD_ROOF = tones("9a6a1c", "d09a2e", "f2c650")
PLUM_ROOF = tones("4b2a6a", "7a4a9c", "a678c4")
MOSS_WALL = tones("5f6b56", "87937a", "adb79b")
JADE_ROOF = tones("1d5a44", "2f8562", "5cb488")
BASALT = tones("25252d", "3d3d49", "5a5a69")
CROW_ROOF = tones("15151b", "2a2a34", "4a4a58")
MARBLE = tones("c3c8c6", "ecefec", "ffffff")
TEAL_ROOF = tones("2f7f80", "57b3ae", "93dcd2")


class Castle:
    """The picture and its banner layer, drawn side by side; `mid` is the middle column, `foot` the
    row the walls stand on."""

    def __init__(self, width: int, height: int):
        self.c = Canvas(width, height)
        self.team = Canvas(width, height)
        self.mid = width // 2
        self.foot = height - 2

    def wall(self, x: int, w: int, h: int, look: tuple, foot: int = None, crenels: bool = True, bricks: bool = True) -> None:
        dark, base, light = look
        foot = self.foot if foot is None else foot
        top = foot - h + 1
        self.c.rect(x, top, w, h, base)
        self.c.hline(x, x + w - 1, top, light)
        self.c.hline(x, x + w - 1, foot, dark)
        if bricks:
            for y in range(top + 2, foot - 1, 2):
                for xx in range(x + 1 + (y // 2) % 2 * 2, x + w - 1, 4):
                    self.c.px(xx, y, dark)
        if crenels:
            for xx in range(x, x + w, 3):
                self.c.rect(xx, top - 1, min(2, x + w - xx), 1, base)

    def tower(self, x: int, w: int, h: int, look: tuple, roof: tuple = None, foot: int = None, window: bool = True) -> None:
        """A tower with its left edge at x, a roof or battlements on it."""
        foot = self.foot if foot is None else foot
        self.wall(x, w, h, look, foot, roof is None, False)
        self.c.vline(x + w - 1, foot - h + 1, foot, look[0])
        if window:
            self.c.rect(x + w // 2 - (1 - w % 2), foot - h + 4, 1 + (1 - w % 2), 2, P["door"])
        if roof is not None:
            self.roof(x + (w - 1) / 2, foot - h, w // 2 + 2, 3, roof)

    def roof(self, mid: float, low: int, half: int, rows: int, look: tuple, tips: bool = True) -> None:
        """A curved roof whose eaves are on row `low`."""
        dark, base, light = look
        for row in range(rows):
            y = low - row
            reach = half - round(row * (half * 0.62) / max(1, rows - 1))
            color = dark if row == 0 else light if row == rows - 1 else base
            self.c.hline(round(mid - reach), round(mid + reach), y, color)
        if tips:
            self.c.px(round(mid - half) - 1, low - 1, dark)
            self.c.px(round(mid + half) + 1, low - 1, dark)

    def hall(self, low: int, half: int, h: int, look: tuple, roof: tuple, rows: int = 3, door: bool = False) -> int:
        """A storey: its wall down to row `low` and a roof over it. Returns the row above the roof."""
        dark, base, _light = look
        self.c.rect(self.mid - half, low - h + 1, half * 2 + 1, h, base)
        self.c.hline(self.mid - half, self.mid + half, low, dark)
        if door:
            self.c.rect(self.mid - 1, low - h + 2, 3, h - 1, P["door"])
        for x in range(2, half, 3):
            if not door or x > 2:
                self.c.px(self.mid - x, low - h // 2, P["door"])
                self.c.px(self.mid + x, low - h // 2, P["door"])
        self.roof(self.mid, low - h, half + 2, rows, roof)
        return low - h - rows

    def gate(self, w: int, h: int, frame=None) -> None:
        left = self.mid - w // 2
        if frame is not None:
            self.c.rect(left - 1, self.foot - h, w + 2, h + 1, frame)
        self.c.rect(left, self.foot - h + 1, w, h, P["door"])
        self.c.px(left, self.foot - h + 1, frame or INK)
        self.c.px(left + w - 1, self.foot - h + 1, frame or INK)
        self.c.vline(self.mid, self.foot - h + 2, self.foot, P["wood_dark"])

    def banner(self, x: int, top: int, foot: int, big: bool = False, left: bool = False) -> None:
        w, h = (8, 5) if big else (6, 4)
        self.c.vline(x, top, foot, P["wood_dark"])
        start = x - w if left else x + 1
        self.team.rect(start, top, w, h, GRAY)
        self.team.hline(start, start + w - 1, top + h - 1, GRAY_DARK)
        end = start if left else start + w - 1
        for y in range(top + 1, top + h - 1):  # a swallowtail notch
            self.team.px(end, y, (0, 0, 0, 0))

    def save(self, name: str) -> None:
        full = Canvas(self.c.width, self.c.height)
        full.paste(self.c, 0, 0)
        full.paste(self.team, 0, 0)
        before = full.image.copy()
        full.outline(INK)
        for y in range(full.height):  # the outline goes in the base layer only
            for x in range(full.width):
                if before.getpixel((x, y))[3] == 0 and full.get(x, y)[3] > 0:
                    self.c.px(x, y, INK)
        self.c.save(f"world/castle_{name}.png")
        self.team.save(f"world/castle_{name}_team.png")


def blank(big: bool) -> Castle:
    return Castle(48, 46) if big else Castle(32, 32)


def flame(k: Castle, x: int, y: int) -> None:
    k.c.hline(x - 1, x + 1, y, P["wood_deep"])
    k.c.rect(x - 1, y - 2, 3, 2, hex_color("f07a28"))
    k.c.px(x, y - 3, hex_color("f07a28"))
    k.c.px(x, y - 1, hex_color("ffe27a"))


def xich_viem(big: bool) -> Castle:
    """Red brick, red roofs, fire bowls on the gate towers."""
    k = blank(big)
    m = k.mid
    if big:
        top = k.hall(30, 11, 5, CREAM, RED_ROOF, 4)
        top = k.hall(top, 7, 4, CREAM, RED_ROOF, 4)
        top = k.hall(top, 4, 3, CREAM, RED_ROOF, 3)
        k.banner(m, 1, top, True)
        k.wall(3, 42, 13, BRICK)
        for x in (2, 38):
            k.tower(x, 8, 18, BRICK, None)
            flame(k, x + 4, k.foot - 19)
        k.gate(8, 9, BRICK[0])
    else:
        top = k.hall(20, 7, 5, CREAM, RED_ROOF, 4)
        k.banner(m, 3, top)
        k.wall(3, 26, 9, BRICK)
        for x in (2, 25):
            k.tower(x, 5, 12, BRICK, None, window=False)
            flame(k, x + 2, k.foot - 13)
        k.gate(6, 6, BRICK[0])
    return k


def yurt(k: Castle, mid: int, low: int, half: int, gold: bool = False) -> None:
    dark, base, light = FELT
    wall = max(3, half // 2)
    k.c.rect(mid - half, low - wall + 1, half * 2 + 1, wall, base)
    k.c.hline(mid - half, mid + half, low - wall + 1, P["gold"] if gold else hex_color("b8462e"))
    k.c.vline(mid + half, low - wall + 2, low, dark)
    rise = half * 2 // 3 + 1
    for row in range(rise):
        reach = round((half + 1) * (1 - (row / rise) ** 1.7))
        y = low - wall - row
        k.c.hline(mid - reach, mid + reach, y, base)
        k.c.hline(mid + reach // 2, mid + reach, y, dark)
        k.c.px(mid - reach // 2, y, light)
    k.c.hline(mid - 1, mid + 1, low - wall - rise, P["gold"] if gold else TIMBER[0])
    k.c.rect(mid - 1, low - wall + 2, 3, wall - 1, hex_color("8a3324"))


def palisade(k: Castle, x: int, w: int, h: int, look: tuple = TIMBER) -> None:
    dark, base, light = look
    for xx in range(x, x + w):
        step = (xx - x) % 3
        top = k.foot - h + (0 if step == 1 else 1)
        k.c.vline(xx, top, k.foot, (light, base, dark)[step])
    k.c.hline(x, x + w - 1, k.foot - h // 2, dark)


def bac_mac(big: bool) -> Castle:
    """The steppe: a stockade around round felt tents; the capital a great golden tent on stone."""
    k = blank(big)
    m = k.mid
    if big:
        yurt(k, 9, 30, 6)
        yurt(k, 38, 30, 6)
        k.wall(9, 30, 9, GRANITE, 34, False)
        yurt(k, m, 26, 12, True)
        k.banner(m, 1, 10, True)
        palisade(k, 2, 44, 10)
        for x in (2, 41):
            k.tower(x, 5, 15, TIMBER, None)
        k.gate(8, 9, TIMBER[0])
    else:
        yurt(k, 7, 21, 4)
        yurt(k, 24, 21, 4)
        yurt(k, m, 21, 7)
        k.banner(m, 2, 12)
        palisade(k, 2, 28, 8)
        k.gate(6, 6, TIMBER[0])
    return k


def water(k: Castle, y: int) -> None:
    deep, light = hex_color("3f7fa8"), hex_color("9fd0e0")
    for row in range(k.c.height - y):
        inset = max(0, 2 - row) if row < 2 else (1 if row > 3 else 0)
        k.c.hline(1 + inset, k.c.width - 2 - inset, y + row, deep)
        for x in range(3 + row * 3 % 7, k.c.width - 5, 8):
            k.c.hline(x, x + 2, y + row, light if row % 2 else hex_color("5c9cc0"))


def thuong_lan(big: bool) -> Castle:
    """On the water: halls on stilts, tall archers' towers, a bridge to the gate."""
    k = blank(big)
    m = k.mid
    shore = k.foot - (6 if big else 4)
    water(k, shore)
    k.foot = shore + 2
    if big:
        top = k.hall(31, 10, 5, CREAM, SEA_ROOF, 4)
        top = k.hall(top, 6, 4, CREAM, SEA_ROOF, 4)
        k.banner(m, 2, top, True)
        towers, spread, h = (4, 38), 6, 27
        k.wall(8, 32, 8, GRANITE, shore, False)
    else:
        top = k.hall(19, 6, 5, CREAM, SEA_ROOF, 4)
        k.banner(m, 2, top)
        towers, spread, h = (3, 24), 5, 18
        k.wall(6, 20, 5, GRANITE, shore, False)
    for x in towers:
        low = k.foot - h + 7
        for leg in (x, x + spread - 1):  # stilts
            k.c.vline(leg, low, k.foot, TIMBER[0])
            k.c.vline(leg + (1 if leg == x else -1), low, k.foot, TIMBER[1])
        for y in range(low + 3, k.foot - 1, 5):
            k.c.hline(x, x + spread - 1, y, TIMBER[0])
        k.tower(x - 1, spread + 2, 6, CREAM, SEA_ROOF, low)
    gate = 3 if big else 2
    k.c.rect(m - gate, shore - gate * 2, gate * 2 + 1, gate * 2 + 1, P["door"])
    for y in range(shore + 1, k.c.height - 1):  # the bridge
        k.c.hline(m - gate - 1, m + gate + 1, y, TIMBER[2] if y % 2 else TIMBER[1])
        k.c.px(m - gate - 1, y, TIMBER[0])
        k.c.px(m + gate + 1, y, TIMBER[0])
    return k


def rammed(k: Castle, x: int, w: int, h: int, slope: int) -> None:
    """An earth wall leaning in, in layers."""
    dark, base, light = EARTH
    for row in range(h):
        inset = slope * row // h
        y = k.foot - row
        k.c.hline(x + inset, x + w - 1 - inset, y, dark if row % 3 == 0 else base)
        k.c.px(x + inset, y, light)
        k.c.px(x + w - 1 - inset, y, dark)
    k.c.hline(x + slope, x + w - 1 - slope, k.foot - h + 1, light)


def cannon(k: Castle, x: int, y: int, right: bool) -> None:
    side = 1 if right else -1
    k.c.rect(x - 1, y - 1, 3, 2, hex_color("4a4e5c"))
    for i in range(1, 5):
        k.c.px(x + side * i, y - 1 - i // 3, hex_color("4a4e5c"))
        k.c.px(x + side * i, y - 2 - i // 3, hex_color("7d8496"))


def hoang_tho(big: bool) -> Castle:
    """Yellow earth: slanted walls, square forts with cannon on them."""
    k = blank(big)
    m = k.mid
    if big:
        top = k.hall(25, 9, 5, EARTH, GOLD_ROOF, 4)
        top = k.hall(top, 5, 4, EARTH, GOLD_ROOF, 3)
        k.banner(m, 2, top, True)
        rammed(k, 7, 34, 18, 5)
        rammed(k, 2, 13, 16, 3)
        rammed(k, 33, 13, 16, 3)
        cannon(k, 8, k.foot - 17, False)
        cannon(k, 39, k.foot - 17, True)
        k.gate(8, 9, EARTH[0])
    else:
        top = k.hall(18, 5, 4, EARTH, GOLD_ROOF, 3)
        k.banner(m, 4, top)
        rammed(k, 5, 22, 12, 4)
        rammed(k, 2, 9, 10, 2)
        rammed(k, 21, 9, 10, 2)
        cannon(k, 6, k.foot - 11, False)
        cannon(k, 25, k.foot - 11, True)
        k.gate(6, 6, EARTH[0])
    return k


def cliff(k: Castle, x: int, w: int, h: int, look: tuple, seed: int, peak: float = 0.5) -> None:
    """A rock the castle stands on or leans against."""
    rng = random.Random(seed)
    dark, base, light = look
    for xx in range(x, x + w):
        at = (xx - x) / max(1, w - 1)
        near = 1.0 - abs(at - peak) / max(peak, 1.0 - peak)
        top = k.foot - round(h * min(1.0, near * 1.9)) + rng.randint(0, 1)
        for y in range(top, k.foot + 1):
            fold = (xx * 2 + y) % 9
            k.c.px(xx, y, light if y < top + 1 or (fold == 0 and at < peak) else dark if fold in (4, 5) and at > 0.35 or y == k.foot else base)


def tu_van(big: bool) -> Castle:
    """A pagoda of the warrior monks on its mountain, stairs up to the gate."""
    k = blank(big)
    m = k.mid
    rock = tones("5c5a70", "7f7d92", "aaa8ba")
    if big:
        cliff(k, 1, 46, 17, rock, 3)
        low, storeys = 32, ((9, 5), (7, 4), (5, 4), (3, 3))
        for x in (8, 39):
            k.tower(x - 2, 5, 6, CREAM, PLUM_ROOF, k.foot - 10, False)
    else:
        cliff(k, 1, 30, 11, rock, 5)
        low, storeys = 23, ((6, 4), (4, 3), (2, 3))
    top = low
    for i, (half, h) in enumerate(storeys):
        top = k.hall(top, half, h, CREAM, PLUM_ROOF, 3 if big else 2, i == 0)
    k.c.vline(m, top - 1, top, P["gold"])
    if big:
        k.banner(m + 13, 16, low + 1, True)
    else:
        k.banner(m + 8, 9, low + 1)
    for y in range(low + 1, k.foot + 1):  # the stairs
        reach = 1 + (y - low) // (4 if big else 3)
        k.c.hline(m - reach, m + reach, y, CREAM[0] if y % 2 else CREAM[1])
    return k


def thanh_khau(big: bool) -> Castle:
    """Mossy stone against a cliff, green roofs, round shields on the wall."""
    k = blank(big)
    m = k.mid
    rock = tones("4f5f4a", "71836a", "98a98c")
    if big:
        cliff(k, 1, 30, 36, rock, 8, 0.35)
        cliff(k, 22, 25, 26, rock, 2, 0.6)
        top = k.hall(30, 9, 5, CREAM, JADE_ROOF, 4)
        top = k.hall(top, 6, 4, CREAM, JADE_ROOF, 4)
        k.banner(m, 3, top, True)
        k.wall(2, 44, 11, MOSS_WALL)
        k.tower(2, 7, 16, MOSS_WALL, JADE_ROOF)
        k.tower(39, 7, 16, MOSS_WALL, JADE_ROOF)
        k.gate(8, 9, MOSS_WALL[0])
        shields = (13, 35)
        y = k.foot - 5
    else:
        cliff(k, 1, 20, 24, rock, 8, 0.4)
        cliff(k, 14, 17, 16, rock, 2, 0.6)
        top = k.hall(20, 6, 4, CREAM, JADE_ROOF, 4)
        k.banner(m, 4, top)
        k.wall(2, 28, 9, MOSS_WALL)
        k.gate(6, 6, MOSS_WALL[0])
        shields = (7, 25)
        y = k.foot - 4
    for x in shields:
        k.c.ellipse(x + 0.5, y + 0.5, 2.6, 2.6, JADE_ROOF[0])
        k.c.ellipse(x + 0.5, y + 0.5, 1.6, 1.6, JADE_ROOF[2])
        k.c.px(x, y, P["gold"])
    rng = random.Random(4)
    for _ in range(26 if big else 14):  # moss hanging from the battlements
        x = rng.randint(3, k.c.width - 4)
        if k.c.get(x, k.foot - (10 if big else 8)) in MOSS_WALL:
            k.c.vline(x, k.foot - (10 if big else 8), k.foot - rng.randint(6, 8), P["leaf"])
    return k


def hac_phong(big: bool) -> Castle:
    """Black stone, needle roofs, sharpened stakes turned to the enemy."""
    k = blank(big)
    m = k.mid

    def spire(x: int, w: int, h: int, rise: int) -> None:
        k.tower(x, w, h, BASALT, None, k.foot)
        top = k.foot - h
        for row in range(rise):
            reach = (w / 2 + 1) * (1 - row / rise)
            k.c.hline(round(x + w / 2 - reach), round(x + w / 2 + reach) - 1, top - row, CROW_ROOF[0] if row == 0 else CROW_ROOF[1])
            k.c.px(round(x + w / 2 - reach), top - row, CROW_ROOF[2])
        k.c.rect(x + w // 2 - 1, top + 3, 2, 2, hex_color("f0b040"))  # a lit window

    if big:
        spire(18, 11, 26, 10)
        k.banner(m, 1, 9, True)
        k.wall(5, 38, 12, BASALT)
        spire(5, 7, 19, 9)
        spire(36, 7, 19, 9)
        k.gate(8, 9, BASALT[2])
        stakes, reach = (3, 6, 10, 14, 32, 36, 40, 44), 6
    else:
        spire(12, 8, 17, 7)
        k.banner(m, 1, 7)
        k.wall(4, 24, 9, BASALT)
        spire(3, 5, 12, 5)
        spire(24, 5, 12, 5)
        k.gate(6, 6, BASALT[2])
        stakes, reach = (2, 5, 8, 22, 25, 28), 4
    for x in stakes:
        lean = -1 if x < m else 1
        for i in range(reach):
            k.c.px(x + lean * (i // 2), k.foot - i, TIMBER[2] if i > reach - 3 else TIMBER[1])
    return k


def bach_ngoc(big: bool) -> Castle:
    """White walls, jade-blue roofs trimmed with gold."""
    k = blank(big)
    m = k.mid
    if big:
        top = k.hall(30, 12, 5, MARBLE, TEAL_ROOF, 4)
        top = k.hall(top, 8, 4, MARBLE, TEAL_ROOF, 4)
        top = k.hall(top, 4, 3, MARBLE, TEAL_ROOF, 3)
        k.banner(m, 1, top, True)
        k.wall(3, 42, 11, MARBLE, bricks=False)
        for x in (2, 39):
            k.tower(x, 7, 17, MARBLE, TEAL_ROOF)
        k.gate(8, 9, P["gold_dark"])
    else:
        top = k.hall(20, 7, 5, MARBLE, TEAL_ROOF, 4)
        k.banner(m, 3, top)
        k.wall(3, 26, 9, MARBLE, bricks=False)
        for x in (2, 25):
            k.tower(x, 5, 12, MARBLE, TEAL_ROOF, window=False)
        k.gate(6, 6, P["gold_dark"])
    for y in range(k.c.height):  # gold ridges
        for x in range(k.c.width):
            if k.c.get(x, y) == TEAL_ROOF[2]:
                k.c.px(x, y, P["gold"])
    return k


NATIONS = (xich_viem, bac_mac, thuong_lan, hoang_tho, tu_van, thanh_khau, hac_phong, bach_ngoc)


def draw_nations() -> None:
    for style in NATIONS:
        style(False).save(f"{style.__name__}_town")
        style(True).save(f"{style.__name__}_capital")


# --- The main castle, by level and season ---------------------------------------------------------
W, H = 240, 58
GROUND = 40  # where the land starts
SEASONS = ("spring", "summer", "autumn", "winter")
SKIES = {"spring": ("8cbcf0", "fde6ea"), "summer": ("4fa6e6", "d8f2f4"), "autumn": ("e89a62", "fdeec0"), "winter": ("93a8c8", "eef2f6")}
RIDGES = {"spring": ("a9a6cf", "c6c0dc"), "summer": ("7fb0c4", "a4ccd2"), "autumn": ("c58a6c", "dcab84"), "winter": ("a9b6cc", "f4f7fb")}
HILLS = {"spring": ("7fb573", "a0cc88"), "summer": ("5f9f5c", "82bb6e"), "autumn": ("c08a4a", "d8a85e"), "winter": ("c3cedd", "f4f7fb")}
LANDS = {"spring": ("8dbb62", "78a651", "aad27c"), "summer": ("7db254", "689c44", "9acb6a"), "autumn": ("c2a45a", "a98a45", "dcc078"),
         "winter": ("e4eaf1", "cbd5e2", "ffffff")}
LEAVES = {"spring": ("f0708f", "ff9fb8", "ffd6e0"), "summer": ("2f7d3e", "53a454", "d8402e"), "autumn": ("b8561e", "e08a2c", "f6c04a")}
SNOW = hex_color("f6f9fd")
CASTLE_ROOF = (P["roof_dark"], P["roof"], P["roof_light"])
CASTLE_STONE = (P["stone_dark"], P["stone"], P["stone_light"])
CASTLE_WALL = (P["wall_shade"], P["wall"], P["white"])
# Per level: wall width and height, storeys (half width, height), tower height, houses on each side.
LEVELS = (
    {"wall": 62, "tall": 7, "storeys": ((13, 7),), "tower": 0, "homes": 1},
    {"wall": 72, "tall": 10, "storeys": ((15, 8),), "tower": 13, "homes": 2},
    {"wall": 82, "tall": 11, "storeys": ((16, 7), (11, 5)), "tower": 15, "homes": 3},
    {"wall": 92, "tall": 12, "storeys": ((17, 7), (12, 6)), "tower": 18, "homes": 4},
    {"wall": 100, "tall": 12, "storeys": ((18, 7), (13, 5), (8, 4)), "tower": 20, "homes": 5},
    {"wall": 108, "tall": 12, "storeys": ((21, 7), (15, 5), (9, 4)), "tower": 21, "homes": 6},
)


def snowed(art):
    """`art` (RGBA image) with snow lying on its roofs: the first pixels under the outline from above."""
    roofs = {P[name] for name in ("roof", "roof_light", "roof_dark", "thatch", "thatch_dark", "red", "red_dark", "red_light", "gold")}
    out = art.copy()
    for x in range(art.width):
        fresh = True  # nothing above this pixel yet
        for y in range(art.height):
            color = art.getpixel((x, y))
            if color[3] == 0:
                fresh = True
            elif fresh and color in roofs:
                out.putpixel((x, y), SNOW)
                fresh = False
            elif color not in (INK, P["outline"]):
                fresh = False
    return out


def castle_front(level: int, season: str):
    """The castle seen from the road, its foot on the last row but one."""
    look = LEVELS[level - 1]
    k = Castle(130, 56)
    m, left = k.mid, k.mid - look["wall"] // 2
    top = k.foot - look["tall"] + 1
    for i, (half, h) in enumerate(look["storeys"]):
        top = k.hall(top, half, h, CASTLE_WALL, CASTLE_ROOF, 4 if i == 0 else 3)
    if level >= 2:
        k.c.vline(m, top - 7, top, P["wood_dark"])
        k.c.rect(m + 1, top - 7, 8, 4, P["red"])
        k.c.hline(m + 1, m + 8, top - 4, P["red_dark"])
        k.c.px(m + 8, top - 6, (0, 0, 0, 0))
    k.wall(left, look["wall"], look["tall"], CASTLE_STONE)
    if look["tower"]:
        for x in (left - 3, left + look["wall"] - 7):
            k.tower(x, 10, look["tower"], CASTLE_STONE, CASTLE_ROOF if level >= 4 else None)
        if level >= 5:
            for x in (left + 18, left + look["wall"] - 19):  # long banners hung on the wall
                k.c.rect(x - 2, k.foot - 11, 5, 8, P["red"])
                k.c.rect(x - 1, k.foot - 9, 3, 3, P["gold"])
                k.c.hline(x - 2, x + 2, k.foot - 11, P["red_dark"])
    if level >= 3:  # a roofed gatehouse
        k.c.rect(m - 9, k.foot - look["tall"] - 3, 19, 5, CASTLE_WALL[1])
        for x in range(m - 6, m + 7, 4):
            k.c.px(x, k.foot - look["tall"] - 1, P["door"])
        k.roof(m, k.foot - look["tall"] - 4, 12, 3, CASTLE_ROOF)
    k.gate(10 if level >= 3 else 8, min(9, look["tall"] - 1), CASTLE_STONE[0])
    if level == 6:
        for y in range(k.c.height):
            for x in range(k.c.width):
                if k.c.get(x, y) == P["roof_light"]:
                    k.c.px(x, y, P["gold"])
    k.c.outline(INK)
    art = k.c.image
    return snowed(art) if season == "winter" else art


def tree(c: Canvas, x: int, foot: int, season: str, size: int, seed: int) -> None:
    rng = random.Random(seed)
    if season == "winter":
        art = image("battle", "pine")
        # A pine with snow on every tier.
        art = art.crop(art.getbbox())
        for px in range(art.width):
            covered = 0
            for py in range(art.height):
                if art.getpixel((px, py))[3] == 0:
                    covered = 0
                else:
                    covered += 1
                    if covered in (2, 3) or (covered % 8 == 0 and px % 3):
                        art.putpixel((px, py), SNOW)
        put(c, art, x, foot)
        return
    dark, base, light = (hex_color(color) for color in LEAVES[season])
    c.rect(x - 1, foot - size, 3, size + 1, P["wood_dark"])
    c.vline(x - 1, foot - size, foot, P["trunk"])
    r = size * 0.72
    crown = Canvas(c.width, c.height)
    for dx, dy, share in ((-0.6, 0.15, 0.7), (0.6, 0.1, 0.72), (0, -0.35, 0.85)):
        crown.ellipse(x + 0.5 + dx * r, foot - size - r * 0.35 + dy * r, r * share, r * share * 0.8, base)
    for y in range(c.height):
        for xx in range(max(0, x - size * 2), min(c.width, x + size * 2)):
            if crown.get(xx, y)[3]:
                roll = rng.random()
                deep = (y - (foot - size - r)) / (r * 1.8)
                crown.px(xx, y, light if roll > 0.72 + deep * 0.15 else dark if roll < 0.1 + deep * 0.3 else base)
    crown.outline(mix(dark, INK, 0.55))
    c.paste(crown, 0, 0)


def home(name: str, season: str):
    art = image("buildings", name)
    art = art.crop((0, 0, art.width, art.getbbox()[3]))
    return snowed(art) if season == "winter" else art


def town_house(season: str, seed: int):
    """A two-storey house of the town, a shop or a home below."""
    rng = random.Random(seed)
    roof = (CASTLE_ROOF, (hex_color("6e3f2a"), hex_color("9a5b3a"), hex_color("bd7c52")), (hex_color("4a4f58"), hex_color("6c737e"), hex_color("949ca8")))[seed % 3]
    k = Castle(26, 30)
    m = k.mid
    half = rng.choice((7, 8))
    top = k.hall(k.foot, half, 7, CASTLE_WALL, roof, 3, True)
    top = k.hall(top, half - 2, 5, CASTLE_WALL, roof, 4)
    if seed % 2:  # an awning over the shop
        for x in range(m - half, m + half + 1):
            k.c.px(x, k.foot - 5, hex_color("e8664c") if x // 2 % 2 else hex_color("f6ecd2"))
    for x in (m - half - 1, m + half + 1):
        k.c.rect(x, k.foot - 5, 1, 2, hex_color("f0a030"))
    k.c.outline(INK)
    art = k.c.image.crop(k.c.image.getbbox())
    if season != "winter":
        return art
    for x in range(art.width):  # snow on its roofs, whatever their color
        for y in range(1, art.height):
            if art.getpixel((x, y)) in roof and art.getpixel((x, y - 1)) in (INK, (0, 0, 0, 0)):
                art.putpixel((x, y), SNOW)
                break
    return art


def castle_scene(level: int, season: str) -> Canvas:
    c = Canvas(W, H)
    sky(c, *SKIES[season], GROUND)
    if season == "winter":
        pass
    else:
        c.ellipse(206, 11, 6, 6, hex_color("fff6d0"))
    for x, y in ((30, 15), (92, 9), (176, 17)):
        put(c, image("battle", "cloud"), x, y)
    ridge(c, 5, GROUND, 24, *RIDGES[season], 27)
    ridge(c, 12, GROUND + 1, 11, *HILLS[season], 19)
    ground(c, level, GROUND, *LANDS[season])
    rng = random.Random(40 + level)
    look = LEVELS[level - 1]
    middle = W // 2
    edge = look["wall"] // 2 + 6
    # Woods where the town has not reached yet, houses from the castle outward.
    reach = edge + look["homes"] * 12
    for side in (-1, 1):
        for i, at in enumerate(range(reach + 8, middle + 6, 17)):
            tree(c, middle + side * (at + rng.randint(-2, 2)), GROUND + 3 + i % 2 * 3, season, 10 + (at + level) % 3, at * side)
        if level >= 4:  # streets behind the small houses
            for i in range(look["homes"]):
                put(c, town_house(season, level + i * 5 + (side > 0)), middle + side * (edge + 5 + i * 17), GROUND + 3)
        for i in range(look["homes"]):
            if level < 4 or i % 2:
                put(c, home("house", season), middle + side * (edge + 9 + i * 13), GROUND + 5 + i % 2 * 4)
    castle_picture = castle_front(level, season)
    for y in (GROUND + 7, GROUND + 8):
        shadow(c, middle, y, look["wall"] // 2 + 3 - (y - GROUND - 7) * 3)
    put(c, castle_picture, middle, GROUND + 8)
    # The road to the gate.
    road, worn = (hex_color("cdb98c"), hex_color("b59c6c")) if season != "winter" else (hex_color("cfc6b8"), hex_color("b9afa2"))
    for y in range(GROUND + 7, H):
        half = 5 + (y - GROUND - 7) * 3 // 4
        c.hline(middle - half, middle + half, y, road)
        c.px(middle - half, y, worn)
        c.px(middle + half, y, worn)
        c.px(middle + rng.randint(-half + 1, half - 1), y, worn)
    # Flowers of the season by the road, then the people.
    if season in ("spring", "autumn"):
        petal = "ffb3c6" if season == "spring" else "ffd23a"
        for _ in range(46):
            x, y = rng.randrange(W), rng.randrange(GROUND + 9, H - 1)
            if abs(x - middle) > 14:
                c.px(x, y, hex_color(petal))
                if season == "autumn":
                    c.px(x + 1, y, hex_color("e8a020"))
    people = [(-34, 0), (30, 1), (-58, 1), (62, 0), (-88, 0), (90, 1), (-46, 1), (46, 0)][:level + 2]
    for i, (dx, frame) in enumerate(people):
        stand(c, walker("villager_a" if i % 2 else "villager_b", frame), middle + dx, H - 3 - i % 2, i % 3 == 0, 3)
    if level >= 3:  # guards at the gate
        for dx in (-12, 12):
            stand(c, man("spearman" if level < 5 else "royal_pikeguard", (200, 65, 46)), middle + dx, GROUND + 13, dx > 0, 4)
    if season == "winter":
        for _ in range(60):
            c.px(rng.randrange(W), rng.randrange(H - 4), SNOW)
    return c


def draw_all() -> None:
    draw_nations()
    for level in range(1, len(LEVELS) + 1):
        for season in SEASONS:
            castle_scene(level, season).save(f"castles/level_{level}_{season}.png")


if __name__ == "__main__":
    draw_all()
