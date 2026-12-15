"""M20b terrain and buildings (GDD §45b): lake, mountain and steppe tiles, the fishing dock and the
horse ranch. Run from the project folder:  python tools/art/land_art.py  (only writes these files)."""

import random

from pixel import P, Canvas, hex_color, speckle
from generate import TILE, anim_strip, rock

W = {"water": hex_color("4f8fc0"), "water_dark": hex_color("3a6f9e"), "water_light": hex_color("8cc4e6"),
     "shore": hex_color("c9b27a"), "snow": hex_color("f4f6f8"), "snow_shade": hex_color("cfd6de"),
     "cliff": hex_color("8a8178"), "cliff_dark": hex_color("5f5750"), "cliff_light": hex_color("b3aa9c"),
     "steppe": hex_color("c6c06a"), "steppe_dark": hex_color("a39d4e"), "steppe_light": hex_color("e0d98c")}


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


def tile_steppe() -> Canvas:
    """Dry yellow grassland with tall tufts."""
    rng = random.Random(17)
    c = Canvas(TILE, TILE, W["steppe"])
    speckle(c, rng, [W["steppe_dark"], W["steppe_light"]], 46)
    for _ in range(9):
        x, y = rng.randrange(1, TILE - 2), rng.randrange(3, TILE)
        c.vline(x, y - 2, y, W["steppe_dark"])
        c.px(x - 1, y - 1, W["steppe_dark"])
        c.px(x + 1, y - 2, W["steppe_light"])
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


def horse_ranch(frame: int = 0) -> Canvas:
    """A fenced paddock with a horse grazing and a feed trough."""
    c = Canvas(16, 16)
    for y in (7, 13):
        c.hline(1, 14, y, P["wood"])
    for x in (1, 5, 10, 14):
        c.vline(x, 6, 14, P["wood_dark"])
    step = frame % 2  # the horse shifts as it grazes
    hx = 5 + step
    c.rect(hx, 9, 5, 2, P["horse"])  # body
    c.vline(hx, 11, 12, P["horse_dark"])
    c.vline(hx + 4, 11, 12, P["horse_dark"])
    head_y = 10 if frame in (1, 2) else 8  # head down to graze
    c.rect(hx + 5, head_y, 2, 2, P["horse"])
    c.px(hx + 4, 8, P["mane"])
    c.px(hx - 1, 10, P["mane"])  # tail
    c.rect(2, 11, 2, 2, P["thatch"])  # trough of hay
    c.outline()
    return c


def main() -> None:
    tile_lake().save("tiles/lake.png")
    tile_mountain().save("tiles/mountain.png")
    tile_steppe().save("tiles/steppe.png")
    for name, draw in (("fishing_dock", fishing_dock), ("horse_ranch", horse_ranch)):
        draw().save(f"buildings/{name}.png")
        anim_strip(draw).save(f"buildings/{name}_anim.png")


if __name__ == "__main__":
    main()
