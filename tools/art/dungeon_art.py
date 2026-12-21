"""M23c the inside of a dungeon (GDD §49c): stone wall, floor, hanging rocks, pillar and torch for
the battles there. Run from the project folder:  python tools/art/dungeon_art.py  (only writes these files)."""

import random

from pixel import Canvas, hex_color

C = {"mortar": hex_color("1d1a26"), "brick": hex_color("3f3b4e"), "brick_light": hex_color("524d63"),
     "brick_dark": hex_color("302c3d"), "moss": hex_color("3f5a45"), "floor": hex_color("4a4452"),
     "floor_dark": hex_color("393441"), "floor_light": hex_color("5d5666"), "bone": hex_color("b9b19c"),
     "rock": hex_color("25212e"), "rock_light": hex_color("393445"), "wood": hex_color("6b4423"),
     "iron": hex_color("7c7a86"), "flame": hex_color("f28a2e"), "flame_light": hex_color("ffd968"),
     "flame_dark": hex_color("c8412e")}


def wall() -> Canvas:
    """Rough stone blocks, repeating sideways (96×96)."""
    rng = random.Random(5)
    c = Canvas(96, 96, C["mortar"])
    for row in range(12):
        shift = 8 if row % 2 else 0
        for column in range(6):
            x0 = column * 16 + shift
            shade = rng.choice(["brick", "brick", "brick_dark", "brick_light"])
            for y in range(row * 8, row * 8 + 7):
                for x in range(x0, x0 + 15):
                    c.px(x % 96, y, C[shade])
            for x in range(x0, x0 + 14):
                c.px(x % 96, row * 8, C["brick_light"])
            if rng.random() < 0.35:
                for _ in range(5):
                    c.px((x0 + rng.randint(1, 13)) % 96, row * 8 + rng.randint(1, 5), C["mortar"])
            if rng.random() < 0.2:
                for x in range(x0 + 2, x0 + 2 + rng.randint(4, 9)):
                    c.px(x % 96, row * 8, C["moss"])
                    if rng.random() < 0.5:
                        c.px(x % 96, row * 8 + 1, C["moss"])
    return c


def ground() -> Canvas:
    """Worn flagstones with cracks, pebbles and a few bones (96×48)."""
    rng = random.Random(9)
    c = Canvas(96, 48, C["floor"])
    for row, y in enumerate((0, 6, 14, 24, 36)):
        c.hline(0, 95, y, C["floor_dark"])
        c.hline(0, 95, y + 1, C["floor_light"])
        height = (6, 8, 10, 12, 12)[row]
        for x in range(row * 7 % 24, 96, 24):
            c.vline(x, y, y + height - 1, C["floor_dark"])
    for _ in range(26):
        x, y = rng.randint(0, 93), rng.randint(2, 45)
        c.hline(x, x + 1, y, C[rng.choice(["floor_dark", "floor_light"])])
    for x, y in ((62, 41),):
        c.hline(x, x + 4, y, C["bone"])
        for dx in (0, 4):
            c.px(x + dx, y - 1, C["bone"])
            c.px(x + dx, y + 1, C["bone"])
    return c


def ceiling() -> Canvas:
    """Rocks hanging from the roof, repeating sideways (96×26)."""
    c = Canvas(96, 26)
    c.rect(0, 0, 96, 5, C["rock"])
    for x, length, half in ((6, 14, 4), (20, 8, 4), (34, 21, 5), (50, 11, 5), (63, 6, 4), (76, 18, 5), (89, 9, 4)):
        for y in range(length):
            w = round(half * (1 - y / length))
            c.hline(x - w, x + w, 4 + y, C["rock"])
            c.px(x - w, 4 + y, C["rock_light"])
    return c


def pillar() -> Canvas:
    """A stone pillar holding the roof up (22×96)."""
    c = Canvas(22, 96)
    c.rect(4, 0, 14, 96, C["brick"])
    c.vline(4, 0, 95, C["brick_light"])
    c.vline(5, 0, 95, C["brick_light"])
    for x in (15, 16, 17):
        c.vline(x, 0, 95, C["brick_dark"])
    for y in range(11, 96, 12):
        c.hline(4, 17, y, C["mortar"])
    for y in (0, 88):
        c.rect(1, y, 20, 8, C["brick_light"])
        c.hline(1, 20, y + 7, C["brick_dark"])
        c.vline(20, y, y + 7, C["brick_dark"])
    c.outline(C["mortar"])
    return c


def torch() -> Canvas:
    """A wall torch, 4 frames of flame (4 × 12×24)."""
    c = Canvas(48, 24)
    for frame in range(4):
        x = frame * 12
        c.rect(x + 5, 13, 2, 9, C["wood"])
        c.hline(x + 3, x + 8, 13, C["iron"])
        c.hline(x + 4, x + 7, 14, C["iron"])
        lean = (0, 1, 0, -1)[frame]
        tall = (9, 8, 10, 8)[frame]
        for i in range(tall):
            half = max(0, round(2.6 * (1 - i / tall)))
            sway = lean if i > tall // 2 else 0
            c.hline(x + 6 - half - (half > 0) + sway, x + 5 + half + sway, 12 - i, C["flame_dark" if i > tall - 3 else "flame"])
            if 0 < i < tall // 2:
                c.hline(x + 5, x + 6, 12 - i, C["flame_light"])
    return c


if __name__ == "__main__":
    wall().save("battle/dungeon_wall.png")
    ground().save("battle/dungeon_ground.png")
    ceiling().save("battle/dungeon_ceiling.png")
    pillar().save("battle/dungeon_pillar.png")
    torch().save("battle/dungeon_torch.png")
