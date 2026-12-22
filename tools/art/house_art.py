"""Nhà dân (GDD §47g, M21g): one house (16×16), the joined block (32×32 on 2×2 cells) and quarter
(48×48 on 3×3 cells), and the people icon. Run alone, or called by generate.py."""

from pixel import Canvas, P

ROOFS = (("roof_dark", "roof", "roof_light"), ("red_dark", "red", "red_light"),
         ("thatch_dark", "thatch", "gold_light"))


def cottage(c: Canvas, x: int, y: int, w: int, roof: int, lit: bool = False) -> None:
    """A walled house w wide with a tiled gable roof; (x, y) is its top-left, 11 high."""
    dark, mid, light = (P[name] for name in ROOFS[roof])
    c.rect(x + 1, y + 6, w - 2, 5, P["wall"])
    c.hline(x + 1, x + w - 2, y + 6, P["wall_shade"])
    c.vline(x + 1, y + 6, y + 10, P["wood_dark"])
    c.vline(x + w - 2, y + 6, y + 10, P["wood_dark"])
    door = x + w // 2 - 1
    c.rect(door, y + 7, 2, 4, P["door"])
    for window in range(x + 3, x + w - 3, 5):
        if abs(window - door) > 1:
            c.rect(window, y + 7, 2, 2, P["gold_light"] if lit else P["wood_light"])
    for row in range(5):
        inset = 4 - row
        c.hline(x + inset, x + w - 1 - inset, y + row + 1, mid)
        for tile in range(x + inset + row % 2, x + w - inset, 3):
            c.px(tile, y + row + 1, dark)
    c.hline(x + 4, x + w - 5, y + 1, light)
    c.hline(x, x + w - 1, y + 5, dark)


def bush(c: Canvas, x: int, y: int) -> None:
    c.ellipse(x + 2, y + 1.5, 2.1, 1.7, P["leaf"])
    c.px(x + 1, y + 1, P["leaf_light"])
    c.px(x + 2, y + 2, P["leaf_dark"])


def smoke(c: Canvas, x: int, y: int, frame: int) -> None:
    for i in range(2):
        yy = y - ((frame + i * 2) % 4)
        if yy >= 0:
            c.px(x + (frame + i) % 2, yy, P["white"])


def house(frame: int = 0) -> Canvas:
    c = Canvas(16, 16)
    cottage(c, 1, 3, 12, 0)
    bush(c, 11, 11)
    c.outline()
    smoke(c, 10, 3, frame)
    return c


def yard(c: Canvas, size: int) -> None:
    c.rect(1, 3, size - 2, size - 4, P["courtyard"])
    for x in range(3, size - 3, 4):
        c.px(x, (x * 7) % (size - 10) + 6, P["courtyard_dark"])
    middle = size // 2
    for x0, x1 in ((1, middle - 4), (middle + 3, size - 2)):  # the fence in front, open at the gate
        c.hline(x0, x1, size - 3, P["wood_dark"])
        for x in range(x0, x1 + 1, 2):
            c.vline(x, size - 4, size - 2, P["wood"])


def well(c: Canvas, x: int, y: int) -> None:
    c.hline(x, x + 4, y, P["thatch"])
    c.vline(x, y + 1, y + 2, P["wood_dark"])
    c.vline(x + 4, y + 1, y + 2, P["wood_dark"])
    c.rect(x, y + 3, 5, 2, P["stone"])
    c.hline(x + 1, x + 3, y + 3, P["door"])


def person(c: Canvas, x: int, y: int, shirt: str) -> None:
    c.px(x, y, P["door"])
    c.px(x, y + 1, P["wall"])
    c.vline(x, y + 2, y + 3, P[shirt])


def house_block(frame: int = 0) -> Canvas:
    """Three houses around a yard with a well."""
    c = Canvas(32, 32)
    yard(c, 32)
    cottage(c, 1, 1, 14, 0)
    cottage(c, 17, 1, 13, 1)
    cottage(c, 2, 16, 13, 2)
    well(c, 18, 14)
    bush(c, 25, 14)
    bush(c, 25, 22)
    person(c, 17 + (0, 1, 2, 1)[frame], 22, "red")
    c.outline()
    smoke(c, 11, 3, frame)
    smoke(c, 12, 17, frame + 2)
    return c


def house_quarter(frame: int = 0) -> Canvas:
    """A whole ward: a two-storey hall behind, houses on every side and lanterns along the street."""
    c = Canvas(48, 48)
    yard(c, 48)
    cottage(c, 1, 2, 13, 0)
    cottage(c, 34, 2, 13, 0)
    cottage(c, 15, 1, 18, 1, True)
    c.hline(14, 33, 12, P["red"])
    c.hline(13, 34, 13, P["red_dark"])
    c.rect(15, 14, 18, 5, P["wall"])
    for x in (15, 20, 27, 32):
        c.vline(x, 14, 18, P["red"])
    c.rect(22, 15, 4, 4, P["door"])
    cottage(c, 1, 17, 12, 2)
    cottage(c, 35, 17, 12, 1)
    cottage(c, 1, 32, 14, 1)
    cottage(c, 33, 32, 14, 2)
    well(c, 22, 24)
    bush(c, 17, 35)
    bush(c, 28, 35)
    for i, x in enumerate((16, 31)):
        c.vline(x, 22, 27, P["wood_dark"])
        c.rect(x, 21, 2, 2, P["gold_light"] if (frame + i) % 2 else P["red_light"])
    person(c, 19 + (0, 1, 2, 1)[frame], 30, "red")
    person(c, 28 - (0, 1, 2, 1)[frame], 30, "roof")
    c.outline()
    smoke(c, 11, 4, frame)
    smoke(c, 44, 4, frame + 1)
    smoke(c, 12, 33, frame + 2)
    return c


def icon_people() -> Canvas:
    """Two people side by side: the kingdom's population."""
    c = Canvas(12, 12)
    for x, shirt, shade in ((6, "red", "red_dark"), (1, "roof", "roof_dark")):
        c.rect(x + 1, 2, 3, 3, P["wall"])
        c.hline(x + 1, x + 3, 1, P["door"])
        c.rect(x, 6, 5, 4, P[shirt])
        c.hline(x, x + 4, 9, P[shade])
        c.px(x + 2, 5, P["wall_shade"])
    c.outline()
    return c


def icon_reserve() -> Canvas:
    """Two helmeted soldiers with spears: the reserve (GDD §50b)."""
    c = Canvas(12, 12)
    for x, shirt, shade in ((6, "red", "red_dark"), (1, "roof", "roof_dark")):
        c.rect(x + 1, 3, 3, 2, P["wall"])
        c.hline(x, x + 4, 2, P["iron"] if "iron" in P else P["wall_shade"])
        c.px(x + 2, 1, P["iron"] if "iron" in P else P["wall_shade"])
        c.rect(x, 6, 4, 4, P[shirt])
        c.hline(x, x + 3, 9, P[shade])
        c.vline(x + 4, 1, 10, P["wood"])
        c.px(x + 4, 0, P["wall"])
    c.outline()
    return c


HOUSES = (("house", house), ("house_block", house_block), ("house_quarter", house_quarter))


def draw_all(anim_strip) -> None:
    for name, draw in HOUSES:
        draw().save(f"buildings/{name}.png")
        anim_strip(draw).save(f"buildings/{name}_anim.png")


if __name__ == "__main__":
    import generate
    draw_all(generate.anim_strip)
    icon_people().save("icons/people.png", generate.UI_SCALE)
    icon_reserve().save("icons/reserve.png", generate.UI_SCALE)
