"""M21b battlefield ground and weather (GDD §47b): forest trees and floor for forest battles, the
terrain and weather icons. Run from the project folder:  python tools/art/field_art.py  (only writes
these files); generate.py calls draw_all() too."""

import random

from pixel import CLEAR, P, UI_SCALE, Canvas, hex_color

F = {"pine": hex_color("2f6b45"), "pine_dark": hex_color("1f4d33"), "pine_light": hex_color("4f8f5c"),
     "crown": hex_color("4f8a3e"), "crown_dark": hex_color("35652c"), "crown_light": hex_color("78ac58"),
     "floor": hex_color("4e7a3c"), "floor_dark": hex_color("3c6230"), "litter": hex_color("8a6b3a"),
     "cloud": hex_color("eef2f6"), "cloud_dark": hex_color("a9b4c2"), "rain": hex_color("5b9bd5"),
     "fog": hex_color("d9dee4"), "wind": hex_color("cfe3ea"), "wind_dark": hex_color("7fa6b3"),
     "sun": hex_color("ffd34d"), "sun_dark": hex_color("e8a23a"), "ice": hex_color("e8f4ff"),
     "ice_dark": hex_color("7fa3c8"), "hill": hex_color("8fbf5a"), "hill_dark": hex_color("5f8f3a")}


def pine() -> Canvas:
    """A tall pine in three tiers (20×30)."""
    c = Canvas(20, 30)
    c.rect(9, 22, 3, 8, P["trunk"])
    for top, half, height in ((1, 4, 8), (7, 6, 9), (14, 9, 10)):
        for row in range(height):
            w = 1 + round(half * row / (height - 1))
            c.hline(10 - w, 10 + w, top + row, F["pine"])
            c.px(10 - w, top + row, F["pine_light"])
            c.px(10 + w, top + row, F["pine_dark"])
        c.hline(10 - half, 10 + half, top + height - 1, F["pine_dark"])
    c.outline()
    return c


def broadleaf() -> Canvas:
    """A round-crowned tree (20×24)."""
    c = Canvas(20, 24)
    c.rect(9, 15, 3, 9, P["trunk"])
    c.ellipse(10, 9, 8.5, 7.5, F["crown_dark"])
    c.ellipse(9.5, 8, 7.5, 6.5, F["crown"])
    for x, y in ((6, 5), (7, 4), (12, 6), (5, 9), (13, 3)):
        c.px(x, y, F["crown_light"])
    c.outline()
    return c


def forest_ground() -> Canvas:
    """The forest floor, tileable (32×32): darker grass with fallen leaves."""
    rng = random.Random(47)
    c = Canvas(32, 32, F["floor"])
    for _ in range(70):
        c.px(rng.randrange(32), rng.randrange(32), rng.choice([F["floor_dark"], P["grass_dark"]]))
    for _ in range(14):
        x, y = rng.randrange(32), rng.randrange(32)
        c.px(x, y, F["litter"])
        c.px((x + 1) % 32, y, F["litter"])
    return c


def icon_plain() -> Canvas:
    c = Canvas(12, 12)
    c.rect(0, 8, 12, 4, P["grass"])
    c.hline(0, 11, 8, P["grass_light"])
    for x in (2, 6, 9):
        c.vline(x, 5, 8, P["grass_dark"])
        c.px(x - 1, 6, P["grass_dark"])
        c.px(x + 1, 6, P["grass_dark"])
    c.outline()
    return c


def icon_forest() -> Canvas:
    c = Canvas(12, 12)
    for cx, top in ((4, 1), (8, 3)):
        for row in range(7):
            w = row // 2
            c.hline(cx - w, cx + w, top + row, F["pine"])
            c.px(cx + w, top + row, F["pine_dark"])
        c.vline(cx, top + 7, min(11, top + 8), P["trunk"])
    c.outline()
    return c


def icon_hill() -> Canvas:
    c = Canvas(12, 12)
    c.ellipse(4, 10, 4.5, 5, F["hill_dark"])
    c.ellipse(8, 10, 4.5, 6.5, F["hill"])
    c.px(7, 5, P["grass_light"])
    c.px(8, 4, P["grass_light"])
    for x in range(12):
        c.px(x, 11, F["hill_dark"])
    c.outline()
    return c


def _cloud(c: Canvas, y: int) -> None:
    c.ellipse(4, y + 2, 3.2, 2.2, F["cloud"])
    c.ellipse(7.5, y + 1.5, 3.6, 2.8, F["cloud"])
    c.hline(1, 10, y + 4, F["cloud_dark"])


def icon_sunny() -> Canvas:
    c = Canvas(12, 12)
    for x, y in ((5, 0), (6, 0), (5, 11), (6, 11), (0, 5), (0, 6), (11, 5), (11, 6), (1, 1), (10, 1), (1, 10), (10, 10)):
        c.px(x, y, F["sun_dark"])
    c.ellipse(6, 6, 3.6, 3.6, F["sun"])
    c.outline()
    return c


def icon_rain() -> Canvas:
    c = Canvas(12, 12)
    _cloud(c, 0)
    for x, y in ((2, 7), (5, 8), (8, 7), (3, 10), (7, 10), (10, 9)):
        c.px(x, y, F["rain"])
        c.px(x - 1, y + 1, F["rain"])
    c.outline()
    return c


def icon_fog() -> Canvas:
    c = Canvas(12, 12)
    for y, shift in ((2, 0), (5, 2), (8, 1)):
        for x in range(1 + shift, 11 - (2 - shift)):
            c.px(x, y + (1 if (x + shift) % 4 == 0 else 0), F["fog"])
            c.px(x, y + 1 + (1 if (x + shift) % 4 == 0 else 0), F["cloud_dark"])
    c.outline()
    return c


def icon_wind() -> Canvas:
    c = Canvas(12, 12)
    for y, length in ((3, 9), (6, 11), (9, 7)):
        c.hline(0, length - 2, y, F["wind"])
        c.px(length - 1, y - 1, F["wind_dark"])
        c.px(length - 2, y - 2, F["wind_dark"])
    c.outline(F["wind_dark"])
    return c


def icon_snow() -> Canvas:
    c = Canvas(12, 12)
    c.vline(6, 1, 10, F["ice"])
    c.hline(1, 11, 6, F["ice"])
    for i in range(1, 4):
        for x, y in ((6 - i, 6 - i), (6 + i, 6 - i), (6 - i, 6 + i), (6 + i, 6 + i)):
            c.px(x, y, F["ice"])
    c.px(6, 6, F["ice_dark"])
    c.outline(F["ice_dark"])
    return c


def draw_all() -> None:
    pine().save("battle/pine.png")
    broadleaf().save("battle/broadleaf.png")
    forest_ground().save("battle/ground_forest.png")
    for name, draw in (("plain", icon_plain), ("forest", icon_forest), ("hill", icon_hill)):
        draw().save(f"icons/terrain_{name}.png", UI_SCALE)
    for name, draw in (("sunny", icon_sunny), ("rain", icon_rain), ("fog", icon_fog), ("wind", icon_wind),
                       ("snow", icon_snow)):
        draw().save(f"icons/weather_{name}.png", UI_SCALE)


if __name__ == "__main__":
    draw_all()
