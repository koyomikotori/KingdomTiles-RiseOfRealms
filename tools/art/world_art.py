"""World map art (GDD §13, M12c): an old map on paper. Parchment, mountains, trees, a small fort
per clan (its roof trim and banner in a "_team" layer tinted with the clan's color) and pixel
icons for war, alliance and non-aggression pact. Called by generate.py.
"""

import random

from pixel import P, Canvas, RoomyCanvas, hex_color

INK = hex_color("4a3220")
INK_LIGHT = hex_color("7a5a3a")
GRAY_BASE, GRAY_SHADE = hex_color("e0e0e0"), hex_color("909090")


def parchment() -> Canvas:
    """Tileable 64×64 paper with fibers and faint stains."""
    rng = random.Random(9)
    c = Canvas(64, 64, hex_color("e8d6a8"))
    for _ in range(260):
        c.px(rng.randrange(64), rng.randrange(64), rng.choice([hex_color("e1cd9b"), hex_color("efdfb6"),
                                                               hex_color("dcc592")]))
    for _ in range(3):
        cx, cy = rng.randrange(64), rng.randrange(64)
        for _ in range(40):
            c.px((cx + rng.randint(-5, 5)) % 64, (cy + rng.randint(-4, 4)) % 64, hex_color("d8c08a"))
    return c


# Bare rock from the lit side to the deep folds, and the snow on the tops (M30f).
ROCK = [hex_color("c3bda4"), hex_color("a5a392"), hex_color("85877d"), hex_color("666b68")]
SNOW_LIT, SNOW_SHADE = hex_color("f6f0e0"), hex_color("cfd2cc")


def rocky(width: int, height: int, peaks: list, seed: int, snow: float = 0.0, mist: bool = True) -> Canvas:
    """A rocky ridge in ink on an old map: `peaks` are (x, top y, half width at the foot) from the
    back to the front. Uneven slopes, folds running down from each top (lit on their left), snow on
    tops higher than `snow` of the picture, and a foot that fades into mist instead of a flat edge."""
    rng = random.Random(seed)
    c = Canvas(width, height)
    for cx, top, spread in peaks:
        tall = height - top
        left, right, spine = [], [], []
        l = r = m = 0.0
        for d in range(tall):
            # Steep near the top, wider toward the foot, with ledges.
            grow = spread / tall * (0.55 + 0.9 * d / tall)
            l += grow * rng.choice([0.0, 0.6, 1.2, 2.2])
            r += grow * rng.choice([0.0, 0.7, 1.2, 2.1])
            m += rng.choice([-0.8, 0.0, 0.4, 0.9])
            left.append(round(cx - l))
            right.append(round(cx + r))
            spine.append(round(cx + max(-l * 0.4, min(r * 0.5, m))))
        # Side folds: they leave the spine and run down to one side.
        folds = [(rng.randint(2, max(3, tall // 2)), side * rng.uniform(0.5, 0.9)) for side in (-1, 1) * (2 + round(spread) // 7)]
        for d in range(tall):
            y = top + d
            for x in range(left[d], right[d] + 1):
                shade = 1 if x < spine[d] else 2
                for start, lean in folds:
                    if d <= start:
                        continue
                    fold = spine[start] + lean * (d - start)
                    if 0 <= x - fold < 2.2:
                        shade += 1
                    elif -2.2 < x - fold < 0:
                        shade -= 1
                color = ROCK[max(0, min(3, shade))]
                if snow and d < tall * snow + ((x * 7) % 5) - 2:
                    color = SNOW_LIT if x <= spine[d] else SNOW_SHADE
                c.px(x, y, color)
            c.px(left[d], y, INK)
            c.px(right[d], y, INK)
            if d < tall * 0.6 and d % 5 != 4:
                c.px(spine[d], y, INK_LIGHT)
            # The outline has no gaps where a ledge juts out.
            if d:
                c.hline(left[d], max(left[d], left[d - 1] - 1), y, INK)
                c.hline(min(right[d], right[d - 1] + 1), right[d], y, INK)
        c.px(cx, top, INK)
    if mist:
        _mist(c)
    return c


def _mist(c: Canvas) -> None:
    """The lowest rows thin out into mist."""
    for row in range(4):
        y = c.height - 1 - row
        for x in range(c.width):
            red, green, blue, alpha = c.get(x, y)
            if alpha:
                part = (0.25, 0.5, 0.72, 0.88)[row]
                mist = hex_color("efe4c4")
                c.image.putpixel((x, y), tuple(round(v * part + w * (1 - part)) for v, w in zip((red, green, blue), mist))
                                 + (round(255 * (0.55, 0.8, 1.0, 1.0)[row]),))


def mountain() -> Canvas:
    """A crag with a lower shoulder (30×22)."""
    return rocky(30, 22, [(20, 8, 9), (12, 1, 11)], 5)


def mountain_2() -> Canvas:
    """A broad mountain, its top to the right (32×20)."""
    return rocky(32, 20, [(9, 8, 8), (19, 2, 12)], 12)


def trees() -> Canvas:
    """A small cluster of ink-drawn trees (18×14)."""
    c = RoomyCanvas(18, 14, 1, 1)
    for x0, y0 in ((1, 3), (7, 0), (11, 4)):
        for y in range(7):
            half = y * 0.6
            c.hline(round(x0 + 3 - half), round(x0 + 3 + half), y0 + y, hex_color("8a9a5a"))
        c.vline(x0 + 3, y0 + 7, y0 + 9, INK)
    c.framed()
    c.outline(INK)
    return c


def mountain_range() -> Canvas:
    """A chain of five tops, the tallest under snow (56×30)."""
    return rocky(56, 30, [(17, 7, 13), (40, 6, 13), (28, 0, 15), (9, 15, 8), (47, 14, 8)], 21, 0.3)


def hills() -> Canvas:
    """Low rolling hills (26×10): two humps with grass ticks."""
    c = Canvas(26, 10)
    for cx, r in ((8, 7), (18, 6)):
        for x in range(cx - r, cx + r + 1):
            h = round((1 - ((x - cx) / r) ** 2) ** 0.5 * (r * 0.9))
            for y in range(9 - h, 10):
                c.px(x, y, hex_color("b5b36e"))
            c.px(x, 9 - h, INK)
    for x in range(3, 24, 4):
        c.px(x, 7, hex_color("7d8a45"))
    return c


def pines() -> Canvas:
    """A dark pine forest (26×18): five narrow pines."""
    c = RoomyCanvas(26, 18, 1, 1)
    for x0, y0 in ((1, 4), (6, 0), (11, 3), (16, 1), (20, 5)):
        for y in range(10):
            half = y * 0.35 + (0.6 if y % 3 == 2 else 0)
            c.hline(round(x0 + 2 - half), round(x0 + 2 + half), y0 + y, hex_color("5f7a4a"))
        c.vline(x0 + 2, y0 + 10, min(17, y0 + 12), INK)
    c.framed()
    c.outline(INK)
    return c


def village() -> Canvas:
    """A hamlet of three thatched huts (22×14)."""
    c = Canvas(22, 14)
    for x0, y0 in ((1, 5), (8, 2), (14, 6)):
        for y in range(4):
            c.hline(x0 + 3 - y, x0 + 3 + y, y0 + y, hex_color("c99a50"))
        c.rect(x0 + 1, y0 + 4, 5, 4, hex_color("e8d8b0"))
        c.px(x0 + 3, y0 + 6, INK)
        c.px(x0 + 3, y0 + 7, INK)
    c.outline(INK)
    return c


def reeds() -> Canvas:
    """Marsh reeds (14×10) for lake shores."""
    c = Canvas(14, 10)
    for x in (1, 4, 6, 9, 12):
        c.vline(x, 2 + x % 3, 9, hex_color("7d8a45"))
        c.px(x, 1 + x % 3, INK)
    return c


def fort() -> tuple:
    """A clan's walled fort (24×26): stone walls and gate, a roofed keep, a banner on a pole with
    room above it for its outline (M18g: the banner used to touch the top edge and looked cut).
    The banner and the roof trim are in the team layer."""
    top = 4  # rows of headroom for the pole and banner
    h = 22 + top
    c = Canvas(24, h)
    team = Canvas(24, h)
    c.rect(2, 12 + top, 20, 9, P["stone"])
    for x in range(2, 22, 3):
        c.rect(x, 10 + top, 2, 2, P["stone"])
    c.hline(2, 21, 20 + top, P["stone_dark"])
    c.rect(10, 15 + top, 4, 6, P["door"])
    c.rect(6, 6 + top, 12, 6, P["wall"])
    for row in range(3):
        c.hline(5 - row + 2, 18 + row - 2, 3 + row + top, P["roof"] if row < 2 else P["roof_dark"])
    team.hline(4, 19, 6 + top, GRAY_BASE)  # roof trim
    c.vline(12, 1, 3 + top, P["wood_dark"])  # pole
    team.rect(13, 2, 6, 4, GRAY_BASE)  # banner
    team.hline(13, 18, 5, GRAY_SHADE)
    team.px(18, 2, (0, 0, 0, 0))  # a swallowtail notch
    team.px(18, 4, (0, 0, 0, 0))
    for x, y in ((9, 8 + top), (14, 8 + top)):
        c.px(x, y, P["door"])
    full = Canvas(24, h)
    full.paste(c, 0, 0)
    full.paste(team, 0, 0)
    full.outline(INK)
    for y in range(h):  # keep the outline in the base layer only
        for x in range(24):
            if full.get(x, y) == INK and not team.get(x, y)[3]:
                c.px(x, y, INK)
    return c, team


def icon_war() -> Canvas:
    """Crossed swords (12×12)."""
    c = Canvas(12, 12)
    for i in range(9):
        c.px(1 + i, 1 + i, P["rock_light"])
        c.px(10 - i, 1 + i, P["rock_light"])
    for x, y in ((2, 8), (3, 9), (9, 8), (8, 9)):
        c.px(x, y, P["gold"])
    c.outline(INK)
    return c


def icon_alliance() -> Canvas:
    """Two joined rings (12×12)."""
    c = Canvas(12, 12)
    for cx in (4, 8):
        for y in range(12):
            for x in range(12):
                d = ((x + 0.5 - cx) ** 2 + (y + 0.5 - 6) ** 2) ** 0.5
                if 2.2 <= d <= 3.4:
                    c.px(x, y, hex_color("5ac8e6"))
    c.outline(INK)
    return c


def icon_pact() -> Canvas:
    """A sealed scroll (12×12)."""
    c = Canvas(12, 12)
    c.rect(2, 3, 8, 6, hex_color("f4ecd8"))
    c.vline(1, 2, 9, P["wood"])
    c.vline(10, 2, 9, P["wood"])
    c.hline(3, 8, 5, INK_LIGHT)
    c.hline(3, 7, 7, INK_LIGHT)
    c.rect(7, 7, 2, 2, P["red"])
    c.outline(INK)
    return c


def draw_all() -> None:
    parchment().save("world/parchment.png")
    mountain().save("world/mountain.png")
    mountain_2().save("world/mountain_2.png")
    trees().save("world/trees.png")
    mountain_range().save("world/mountain_range.png")
    hills().save("world/hills.png")
    pines().save("world/pines.png")
    village().save("world/village.png")
    reeds().save("world/reeds.png")
    base, team = fort()
    base.save("world/fort.png")
    team.save("world/fort_team.png")
    icon_war().save("world/icon_war.png")
    icon_alliance().save("world/icon_alliance.png")
    icon_pact().save("world/icon_pact.png")
