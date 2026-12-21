"""M20b terrain and buildings (GDD §45b): lake and mountain tiles, the fishing dock and the
farm grown into a ranch (M23a). Run from the project folder:  python tools/art/land_art.py  (only writes these files)."""

import math
import random

from pixel import CLEAR, P, UI_SCALE, Canvas, hex_color, speckle
from generate import TILE, anim_strip, rock

W = {"water": hex_color("4f8fc0"), "water_dark": hex_color("3a6f9e"), "water_light": hex_color("8cc4e6"),
     "shore": hex_color("c9b27a"), "snow": hex_color("f4f6f8"), "snow_shade": hex_color("cfd6de"),
     "cliff": hex_color("8a8178"), "cliff_dark": hex_color("5f5750"), "cliff_light": hex_color("b3aa9c"),
     }


def tile_lake() -> Canvas:
    """Open water, seamless so a lake of many cells reads as one."""
    rng = random.Random(11)
    c = Canvas(TILE, TILE, W["water"])
    speckle(c, rng, [W["water_dark"]], 30)
    for x, y in ((3, 4), (13, 7), (6, 14), (16, 18), (19, 3)):  # little wave crests
        c.hline(x, x + 2, y, W["water_light"])
        c.px(x + 1, y - 1, W["water_light"])
    return c


def tile_mountain() -> Canvas:
    """A grey peak with a snow cap on rocky ground."""
    rng = random.Random(13)
    c = Canvas(TILE, TILE, W["cliff_dark"])
    speckle(c, rng, [W["cliff"], P["rock_dark"]], 40)
    for row in range(19):  # the peak, lit from the left
        half = row * 11 // 18
        y = 3 + row
        for x in range(12 - half, 12 + half + 1):
            c.px(x, y, W["cliff_light"] if x < 12 - half // 3 else W["cliff"])
        c.px(12 + half, y, W["cliff_dark"])
    for row in range(6):  # snow cap
        half = row * 11 // 18 + (1 if row > 2 else 0)
        y = 3 + row
        for x in range(12 - half, 12 + half + 1):
            c.px(x, y, W["snow"] if x <= 12 else W["snow_shade"])
    c.px(9, 9, W["snow"])
    c.px(14, 9, W["snow_shade"])
    c.px(12, 2, P["outline"])
    return c


def fishing_dock(frame: int = 0) -> Canvas:
    """A plank pier with a small hut and a boat bobbing beside it."""
    c = Canvas(16, 16)
    c.rect(1, 9, 9, 3, P["wood"])  # pier
    c.hline(1, 9, 11, P["wood_dark"])
    for x in (2, 5, 8):
        c.vline(x, 12, 14, P["wood_dark"])
    c.rect(2, 5, 5, 4, P["wall"])  # hut
    for row in range(3):
        c.hline(1 + row, 7 - row, 4 - row, P["thatch"] if row % 2 == 0 else P["thatch_dark"])
    c.px(4, 7, P["door"])
    c.px(4, 8, P["door"])
    bob = 1 if frame in (1, 2) else 0
    c.hline(10, 15, 12 + bob, P["wood_dark"])  # boat
    c.hline(11, 14, 13 + bob, P["wood"])
    c.vline(12, 8 + bob, 11 + bob, P["wood_light"])  # mast
    c.px(13, 9 + bob, P["white"])
    c.outline()
    return c


def farm_ranch(frame: int = 0) -> Canvas:
    """The farm from level 3 on: its thatched house at the back, a horse grazing in front of it."""
    c = Canvas(16, 16)
    c.rect(1, 4, 7, 4, P["wall"])
    c.rect(2, 5, 2, 3, P["door"])
    for row in range(3):
        c.hline(2 - row, 6 + row, 1 + row, P["thatch"] if row % 2 == 0 else P["thatch_dark"])
    c.rect(1, 12, 2, 2, P["thatch"])  # hay to eat
    c.outline()
    horse = Canvas(16, 16)
    hx = 6 + frame % 2  # it shifts as it grazes
    horse.rect(hx, 8, 6, 3, P["horse"])
    for x in (hx, hx + 5):
        horse.vline(x, 11, 13, P["horse_dark"])
    if frame in (1, 2):  # head down
        horse.rect(hx + 6, 9, 1, 3, P["horse"])
        horse.px(hx + 7, 11, P["horse"])
        horse.px(hx + 5, 7, P["mane"])
    else:
        horse.rect(hx + 5, 5, 2, 3, P["horse"])
        horse.px(hx + 7, 6, P["horse"])
        horse.vline(hx + 4, 5, 7, P["mane"])
    horse.vline(hx - 1, 8, 10, P["mane"])  # tail
    horse.outline()
    for y in range(16):
        for x in range(16):
            if horse.get(x, y)[3]:
                c.px(x, y, horse.get(x, y))
    c.hline(0, 15, 15, P["wood"])  # the rail in front
    for x in (0, 5, 10, 15):
        c.px(x, 14, P["wood"])
    return c


# --- Season icons (12×12, shown ×2 like the resource icons) ---------------------------------------

S = {"sakura": hex_color("f6b6cc"), "sakura_dark": hex_color("d97a9c"), "sakura_light": hex_color("fde3ec"),
     "sun": hex_color("ffd23f"), "sun_dark": hex_color("f08a24"), "sun_light": hex_color("fff3a8"),
     "quy": hex_color("ffc21a"), "quy_dark": hex_color("e0791a"), "quy_core": hex_color("8a4a1c"),
     "ice": hex_color("e8f6ff"), "ice_dark": hex_color("7fb6e0")}


def _petals(c: Canvas, count: int, length: float, width: float, color, tip=None, turn: float = -math.pi / 2) -> None:
    """`count` oval petals round the middle of a 12×12 canvas, each `length` long."""
    for i in range(count):
        angle = turn + i * 2 * math.pi / count
        dx, dy = math.cos(angle), math.sin(angle)
        for step in range(int(length * 4)):
            t = step / 4
            r = width * math.sin(math.pi * min(t / length, 1.0)) + 0.35
            cx, cy = 5.5 + dx * t, 5.5 + dy * t
            for yy in range(12):
                for xx in range(12):
                    ox, oy = xx - cx, yy - cy
                    if ox * ox + oy * oy <= r * r:
                        c.px(xx, yy, tip if tip and t > length * 0.8 else color)


def icon_spring() -> Canvas:
    """A cherry blossom: five pink petals with notched tips round a dark pink heart."""
    c = Canvas(12, 12)
    _petals(c, 5, 5.6, 1.35, S["sakura"], S["sakura_light"])
    for i in range(5):  # the notch at each petal tip
        angle = -math.pi / 2 + i * 2 * math.pi / 5
        c.px(round(5.5 + math.cos(angle) * 5.4), round(5.5 + math.sin(angle) * 5.4), CLEAR)
    c.ellipse(6, 6, 1.4, 1.4, S["sakura_dark"])
    c.px(4, 3, S["sakura_light"])
    c.px(3, 5, S["sakura_light"])
    c.outline()
    return c


def icon_summer() -> Canvas:
    """The sun with eight rays."""
    c = Canvas(12, 12)
    for x, y in ((5, 0), (6, 0), (5, 11), (6, 11), (0, 5), (0, 6), (11, 5), (11, 6), (1, 1), (10, 1), (1, 10), (10, 10)):
        c.px(x, y, S["sun_dark"])
    c.ellipse(6, 6, 3.6, 3.6, S["sun"])
    c.px(4, 4, S["sun_light"])
    c.px(5, 4, S["sun_light"])
    c.px(4, 5, S["sun_light"])
    c.outline()
    return c


def icon_autumn() -> Canvas:
    """A dã quỳ (wild sunflower): ten long yellow petals round a brown heart."""
    c = Canvas(12, 12)
    _petals(c, 10, 5.6, 0.9, S["quy"], S["quy_dark"], -math.pi / 2 + 0.3)
    c.ellipse(6, 6, 2.2, 2.2, S["quy_core"])
    c.px(5, 5, S["quy_dark"])
    c.outline()
    return c


def icon_winter() -> Canvas:
    """A six-armed snowflake."""
    c = Canvas(12, 12)
    c.vline(6, 0, 11, S["ice"])
    for i in range(1, 6):
        for x, y in ((6 - i, 6 - i // 2 - (1 if i % 2 else 0)), (6 + i, 6 - i // 2 - (1 if i % 2 else 0)),
                     (6 - i, 6 + i // 2), (6 + i, 6 + i // 2)):
            if 0 <= x < 12 and 0 <= y < 12:
                c.px(x, y, S["ice"])
    for x, y in ((5, 1), (7, 1), (5, 10), (7, 10), (1, 2), (10, 2), (1, 9), (10, 9)):
        c.px(x, y, S["ice"])
    c.px(6, 6, S["ice_dark"])
    c.outline(S["ice_dark"])
    return c


def main() -> None:
    for name, draw in (("spring", icon_spring), ("summer", icon_summer), ("autumn", icon_autumn), ("winter", icon_winter)):
        draw().save(f"icons/season_{name}.png", UI_SCALE)
    tile_lake().save("tiles/lake.png")
    tile_mountain().save("tiles/mountain.png")
    for name, draw in (("fishing_dock", fishing_dock), ("farm_ranch", farm_ranch)):
        draw().save(f"buildings/{name}.png")
        anim_strip(draw).save(f"buildings/{name}_anim.png")


if __name__ == "__main__":
    main()
