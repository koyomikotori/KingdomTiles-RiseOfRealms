"""M23c finds on the kingdom map (GDD §49c): the exclamation mark, the treasure chest and the
dungeon's mouth. Run from the project folder:  python tools/art/find_art.py  (only writes these files)."""

from pixel import P, Canvas, hex_color

DARK = hex_color("1a1118")
GLOW = hex_color("e85a2a")


def event_mark() -> Canvas:
    c = Canvas(7, 14)
    c.rect(2, 1, 3, 7, P["gold"])
    c.vline(2, 1, 7, P["gold_light"])
    c.vline(4, 1, 7, P["gold_dark"])
    c.rect(2, 10, 3, 3, P["gold"])
    c.vline(2, 10, 12, P["gold_light"])
    c.vline(4, 10, 12, P["gold_dark"])
    c.outline()
    return c


def chest() -> Canvas:
    c = Canvas(15, 12)
    c.rect(1, 2, 13, 4, P["wood_light"])
    c.hline(2, 12, 1, P["wood_light"])
    c.hline(1, 13, 5, P["wood_dark"])
    c.rect(1, 6, 13, 5, P["wood"])
    c.hline(1, 13, 10, P["wood_dark"])
    for x in (3, 11):
        c.vline(x, 1, 10, P["gold"])
    c.rect(6, 4, 3, 4, P["gold"])
    c.px(7, 6, P["outline"])
    c.px(6, 4, P["gold_light"])
    c.outline()
    return c


def dungeon() -> Canvas:
    """A cave mouth in a stone mound, a torch on each side."""
    c = Canvas(18, 16)
    c.ellipse(9, 9, 7.8, 8, P["rock"])
    c.rect(1, 9, 16, 6, P["rock"])
    for x, y in ((4, 4), (11, 3), (2, 8), (14, 8)):
        c.hline(x, x + 1, y, P["rock_light"])
        c.px(x + 1, y + 1, P["rock_dark"])
    c.ellipse(9, 10, 4, 5, DARK)
    c.rect(5, 10, 8, 5, DARK)
    c.hline(6, 11, 14, P["rock_dark"])
    c.px(7, 9, GLOW)
    c.px(10, 9, GLOW)
    for x in (3, 14):
        c.vline(x, 12, 14, P["wood_dark"])
        c.px(x, 11, P["gold"])
        c.px(x, 10, GLOW)
    c.outline()
    return c


if __name__ == "__main__":
    event_mark().save("map/find_event.png")
    chest().save("map/find_treasure.png")
    dungeon().save("map/find_dungeon.png")
