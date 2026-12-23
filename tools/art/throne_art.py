"""The ruler on the throne, seen from the front (GDD §54e): one chibi per Ruler.PRESETS, for
the throne hall cutscenes. Each is a strip of 2 frames (eyes open, eyes closed) with a
"_team" strip holding the robe in grays, tinted with the player's color. Called by generate.py;
also runs by itself.
"""

from pixel import CLEAR, P, Canvas, hex_color

W, H = 56, 62
SKIN, SKIN_DARK = hex_color("ffe0c4"), hex_color("f0b898")
BLUSH, LIP = hex_color("ffab9e"), hex_color("d9605a")
CUSHION, CUSHION_DARK = hex_color("a63a34"), hex_color("842a2a")
FLOWER, FLOWER_DARK = hex_color("ff9fb8"), hex_color("e56a8c")
BLACK_HAIR = (hex_color("3f3450"), hex_color("2c243b"), hex_color("6c5f8c"))
BLOND_HAIR = (hex_color("f0b93e"), hex_color("c98528"), hex_color("ffe391"))
SILVER_HAIR = (hex_color("c9cede"), hex_color("989fb8"), hex_color("f1f4fb"))
# One look for each of Ruler.PRESETS, in that order, after the portraits: hair colors (base, shade,
# shine) and its outline, eyes (lash, iris, light), the fringe (FRINGES), how low the locks beside
# the cheeks and the hair behind the back fall (0 = none), what is on the head.
LOOKS = (
    {"woman": False, "hair": BLACK_HAIR, "edge": "1c1628", "eye": ("2a1f33", "3f7a6c", "93d3b8"),
     "fringe": "back", "locks": 0, "long": 0, "top": "crown"},
    {"woman": True, "hair": BLACK_HAIR, "edge": "1c1628", "eye": ("2a1f33", "b5742c", "f7c877"),
     "fringe": "part", "locks": 27, "long": 0, "top": "phoenix"},
    {"woman": False, "hair": BLOND_HAIR, "edge": "7a4a1c", "eye": ("3a2018", "8a5230", "dca06a"),
     "fringe": "curtain", "locks": 31, "long": 0, "top": "", "armor": True},
    {"woman": True, "hair": BLOND_HAIR, "edge": "7a4a1c", "eye": ("3a2018", "2f5fc8", "8fc6f5"),
     "fringe": "curtain", "locks": 38, "long": 0, "top": "ponytail", "armor": True},
    {"woman": False, "hair": SILVER_HAIR, "edge": "4b5068", "eye": ("33364a", "6d7690", "bcc6dc"),
     "fringe": "sweep", "locks": 32, "long": 43, "top": "black_cap"},
    {"woman": True, "hair": SILVER_HAIR, "edge": "4b5068", "eye": ("33364a", "5b86bd", "b5dcf7"),
     "fringe": "side", "locks": 40, "long": 46, "top": "blue_cap"},
    {"woman": False, "hair": BLACK_HAIR, "edge": "1c1628", "eye": ("2a1f33", "5f6b2e", "b5c46a"),
     "fringe": "back", "locks": 0, "long": 0, "top": "beads", "beard": True},
)
# The robe, light to dark; these exact colors go to the team strip.
ROBE_LIGHT, ROBE, ROBE_SHADE, ROBE_EDGE = (hex_color("f6f6f6"), hex_color("d8d8d8"), hex_color("aeaeae"),
                                          hex_color("626262"))
TEAM = (ROBE_LIGHT, ROBE, ROBE_SHADE, ROBE_EDGE)
EDGE = hex_color("6b3a2c")
EDGE_GOLD = hex_color("7a4a1c")


class Half:
    """Draws on the left half and mirrors to the right."""

    def __init__(self, canvas: Canvas):
        self.c = canvas

    def row(self, x0: int, x1: int, y: int, color) -> None:
        self.c.hline(x0, x1, y, color)
        self.c.hline(W - 1 - x1, W - 1 - x0, y, color)

    def box(self, x0: int, y0: int, x1: int, y1: int, color) -> None:
        for y in range(y0, y1 + 1):
            self.row(x0, x1, y, color)

    def dot(self, x: int, y: int, color) -> None:
        self.row(x, x, y, color)


def soft_outline(c: Canvas, edges: dict, other) -> None:
    """A 1px outline in a dark shade of what it goes around, instead of one hard black line."""
    solid = c.image.copy()
    for y in range(H):
        for x in range(W):
            if solid.getpixel((x, y))[3]:
                continue
            for dx, dy in ((0, 1), (0, -1), (1, 0), (-1, 0)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < W and 0 <= ny < H and solid.getpixel((nx, ny))[3]:
                    c.px(x, y, edges.get(solid.getpixel((nx, ny)), other))
                    break


def throne(pearl: bool) -> Canvas:
    c = Canvas(W, H)
    h = Half(c)
    gold, light, dark = P["gold"], P["gold_light"], P["gold_dark"]
    # A round back like a big cushion in a gold frame.
    c.ellipse(28, 21, 20, 17, gold)
    c.rect(8, 21, 40, 30, gold)
    c.ellipse(28, 22, 17, 15, CUSHION)
    c.rect(11, 22, 34, 28, CUSHION)
    h.box(11, 23, 12, 49, CUSHION_DARK)
    h.box(8, 22, 8, 50, dark)
    for x, y in ((13, 9), (14, 8), (15, 7), (16, 7), (17, 6), (18, 6), (9, 15), (10, 13), (11, 11)):
        h.dot(x, y, light)
    # Little clouds on its shoulders and a pearl on top.
    c.ellipse(10, 11, 3, 3, gold)
    c.ellipse(46, 11, 3, 3, gold)
    h.box(9, 10, 10, 11, dark)
    h.dot(8, 9, light)
    if pearl:
        c.ellipse(28, 4, 3, 3, gold)
        c.rect(27, 2, 2, 2, light)
    # Round arms.
    c.ellipse(8, 42, 4.5, 4, gold)
    c.ellipse(48, 42, 4.5, 4, gold)
    h.row(6, 9, 39, light)
    h.box(7, 42, 8, 43, dark)
    h.box(6, 46, 10, 52, gold)
    h.box(10, 46, 10, 52, dark)
    # The seat with a soft red cushion, on short feet.
    h.box(10, 48, 27, 51, CUSHION)
    h.row(12, 27, 48, hex_color("c9544a"))
    h.box(6, 52, 27, 56, gold)
    h.row(6, 27, 52, light)
    h.row(6, 27, 56, dark)
    h.box(7, 57, 11, 59, dark)
    soft_outline(c, {}, EDGE_GOLD)
    return c


def body(c: Canvas, woman: bool) -> None:
    h = Half(c)
    gold, dark = P["gold"], P["gold_dark"]
    # Two small shoes that do not reach the floor.
    h.box(22, 55, 25, 57, FLOWER_DARK if woman else hex_color("5b4668"))
    h.row(22, 25, 57, P["wall"])
    # The robe: narrow shoulders, a round lap.
    for y, x in enumerate((23, 21, 20, 20, 19, 19, 19, 18, 18, 18, 17, 17, 16, 16, 16, 16, 16, 16, 16, 17, 18), 34):
        h.row(x, 27, y, ROBE)
    h.box(18, 46, 22, 47, ROBE_LIGHT)
    h.row(18, 27, 54, gold)
    h.row(17, 27, 53, ROBE_SHADE)
    h.box(21, 49, 21, 52, ROBE_SHADE)
    # The front panel.
    h.box(26, 44, 27, 54, P["rice"] if woman else gold)
    for y in range(46, 54, 3):
        h.dot(27, y, FLOWER_DARK if woman else dark)
    # Wide soft sleeves meeting on the lap for her, resting on the arms for him.
    if woman:
        for y, (x0, x1) in enumerate(((18, 21), (17, 22), (16, 23), (15, 24), (15, 25), (15, 25), (15, 25), (16, 24),
                                      (17, 22)), 37):
            h.row(x0, x1, y, ROBE)
            h.dot(x0, y, ROBE_LIGHT)
        h.row(16, 25, 44, ROBE_SHADE)
        h.row(17, 23, 45, P["rice"])
        h.box(25, 40, 27, 43, SKIN)
        h.row(25, 27, 43, SKIN_DARK)
        h.box(24, 40, 24, 44, P["rice"])
    else:
        for y, (x0, x1) in enumerate(((18, 21), (16, 21), (14, 21), (12, 20), (11, 19), (11, 18), (11, 17), (12, 16)), 36):
            h.row(x0, x1, y, ROBE)
            h.dot(x0, y, ROBE_LIGHT)
        h.box(20, 38, 20, 42, ROBE_SHADE)
        h.row(11, 16, 43, gold)
        h.row(11, 15, 44, ROBE_SHADE)
        h.box(8, 38, 11, 41, SKIN)
        h.row(8, 11, 41, SKIN_DARK)
    # Collar and sash.
    h.box(26, 33, 27, 34, SKIN_DARK)
    for i in range(5):
        h.row(23 + i, min(27, 24 + i), 34 + i, P["rice"] if woman else gold)
    if not woman:
        h.box(20, 42, 27, 43, P["red_light"])
        h.box(26, 42, 27, 44, P["leaf_light"])


def fringe_low(kind: str, x: int) -> int:
    """How far down the hair over the forehead reaches in column `x` (18 to 37)."""
    near = min(x, W - 1 - x) - 18
    if kind == "back":  # combed back, a high round forehead
        return (22, 21, 19, 18, 17, 16, 16, 15, 15, 15)[near]
    if kind == "part":  # drawn tightly to both sides
        return (24, 22, 21, 20, 19, 18, 17, 16, 15, 14)[near]
    if kind == "curtain":  # loose tufts parted in the middle
        return (24, 22, 20, 21, 20, 18, 19, 17, 15, 13)[near]
    if kind == "sweep":  # swept over from the right in long tufts
        return (23, 21, 20, 21, 20, 19, 20, 20, 19, 18, 19, 18, 17, 15, 14, 16, 18, 19, 21, 23)[x - 18]
    # "side": parted above the left eye, smooth down the other way
    return (23, 21, 19, 17, 15, 14, 15, 16, 16, 17, 17, 18, 18, 19, 19, 20, 20, 21, 22, 24)[x - 18]


def eyes(c: Canvas, look: dict, closed: bool) -> None:
    lash, iris, light = (hex_color(color) for color in look["eye"])
    h = Half(c)
    if closed:
        h.row(21, 24, 27, lash)
        h.dot(20, 26, lash)
        h.dot(25, 26, lash)
        return
    h.box(21, 23, 24, 28, iris)
    h.row(21, 24, 23, lash)
    h.row(20, 24, 22, lash)
    h.box(22, 24, 23, 25, lash)
    h.row(21, 24, 27, light)
    h.row(22, 23, 28, light)
    h.dot(21, 28, SKIN)
    h.dot(24, 28, SKIN)
    if look["woman"]:
        h.dot(19, 23, lash)
        h.dot(20, 23, lash)
    # The shine sits on the same side of both eyes.
    for x in (21, 31):
        c.rect(x, 24, 2, 2, P["white"])
        c.px(x + 3, 27, P["white"])


def head(c: Canvas, look: dict, closed: bool) -> None:
    h = Half(c)
    base, shade, shine = look["hair"]
    # A round face, wider at the cheeks.
    c.ellipse(28, 24, 10.5, 9.5, SKIN)
    h.row(23, 27, 33, SKIN)
    h.row(25, 27, 33, SKIN_DARK)
    h.box(19, 29, 21, 30, BLUSH)
    h.dot(20, 31, SKIN)
    if look["locks"] == 0:
        # Hair combed back shows the ears.
        h.box(16, 23, 17, 27, SKIN)
        h.dot(17, 25, SKIN_DARK)
    # Brows where no hair covers them.
    if look["fringe"] in ("back", "part"):
        h.row(21, 24, 20, shade)
    eyes(c, look, closed)
    if look["woman"]:
        h.dot(27, 31, LIP)
    else:
        c.hline(26, 29, 31, LIP)
        c.px(25, 30, LIP)
    if look.get("beard"):
        c.hline(24, 31, 29, base)
        h.dot(23, 30, base)
        h.box(19, 28, 19, 30, base)
        h.box(20, 30, 20, 31, base)
        h.box(21, 32, 22, 32, base)
        h.box(22, 33, 27, 34, base)
        h.box(24, 35, 27, 35, base)
        h.box(26, 36, 27, 37, base)
        h.row(26, 27, 33, shade)
    # The cap of hair, the fringe and the locks beside the cheeks.
    for y, x in enumerate((24, 21, 19, 18, 17, 17, 16, 16), 11):
        for column in range(x, W - x):
            if not 18 <= column <= 37 or y <= fringe_low(look["fringe"], column):
                c.px(column, y, base)
    for x in range(18, 38):
        low = fringe_low(look["fringe"], x)
        for y in range(18, low + 1):
            c.px(x, y, base)
        c.px(x, low, shade)
    for x, y in ((19, 15), (20, 14), (21, 14), (22, 14), (23, 13), (24, 13), (25, 12)):
        h.dot(x, y, shine)
    if look["locks"] == 0:
        h.box(16, 19, 17, 22, base)
    else:
        h.box(16, 19, 17, look["locks"], base)
        h.box(17, 24, 17, look["locks"], shade)
        h.dot(17, look["locks"] + 1, base)
        if look["locks"] > 34:
            h.box(18, 32, 18, look["locks"] - 2, base)
    if look["fringe"] == "curtain":
        for y in range(11, 15):
            h.dot(27, y, shade)
    HATS[look["top"]](c, h, look)


def no_hat(_c: Canvas, h: Half, look: dict) -> None:
    # Tousled tufts on the crown.
    base, _shade, shine = look["hair"]
    h.row(23, 27, 10, base)
    h.dot(22, 9, base)
    h.dot(26, 9, base)
    h.row(23, 25, 11, shine)


def crown(c: Canvas, h: Half, look: dict) -> None:
    """A topknot held by a small gold crown with a jade pin."""
    base, _shade, shine = look["hair"]
    c.ellipse(28, 6, 4, 4.5, base)
    h.dot(26, 3, shine)
    h.dot(25, 4, shine)
    h.box(24, 8, 27, 10, P["gold"])
    h.row(24, 27, 8, P["gold_light"])
    h.row(24, 27, 11, P["gold_dark"])
    h.dot(24, 7, P["gold"])
    h.box(27, 6, 27, 7, P["gold"])
    h.box(27, 8, 27, 9, P["leaf_light"])
    c.hline(20, 23, 9, P["gold"])
    c.hline(32, 35, 9, P["gold"])
    c.rect(18, 8, 2, 3, hex_color("9fd8c4"))


def phoenix(c: Canvas, h: Half, look: dict) -> None:
    """A high bun behind a phoenix with open wings; pearl tassels at the temples."""
    base, shade, shine = look["hair"]
    gold, light = P["gold"], P["gold_light"]
    c.ellipse(28, 6, 7, 5, base)
    c.ellipse(28, 11, 9, 3, base)
    for x, y in ((22, 4), (23, 3), (24, 2)):
        c.px(x, y, shine)
    h.row(20, 27, 12, gold)
    for x in range(20, 28, 2):
        h.dot(x, 13, P["rice"])
    # Wings, tail and head.
    for i in range(5):
        h.box(21 + i, 6 + i, 21 + i, 8 + i, gold)
        h.dot(21 + i, 6 + i, light)
    h.box(26, 5, 27, 11, gold)
    h.box(27, 2, 27, 4, light)
    h.dot(26, 3, gold)
    h.box(27, 8, 27, 9, P["red_light"])
    # The bun rolls at the cheeks and the tassels.
    h.box(15, 21, 16, 26, base)
    h.dot(15, 22, shade)
    h.box(14, 13, 16, 14, gold)
    for y in range(15, 26):
        h.dot(14, y, P["rice"] if y % 2 else gold)
    h.dot(14, 26, P["red_light"])


def ponytail(c: Canvas, h: Half, look: dict) -> None:
    """The knot of a high ponytail (its tail is behind, back_hair) in a gold band."""
    base, _shade, shine = look["hair"]
    c.ellipse(24, 8, 5, 4, base)
    c.hline(21, 24, 6, shine)
    c.rect(20, 10, 8, 2, P["gold"])
    c.hline(20, 27, 10, P["gold_light"])
    c.rect(23, 10, 2, 2, P["red_light"])


def scholar_cap(c: Canvas, h: Half, cloth, cloth_dark, cloth_light, pin) -> None:
    """A tall folded cap over the topknot with a pin through it."""
    h.box(24, 3, 27, 10, cloth)
    h.box(23, 2, 27, 4, cloth)
    h.row(23, 27, 2, cloth_light)
    h.box(25, 5, 25, 10, cloth_dark)
    h.row(23, 27, 10, cloth_dark)
    c.hline(19, 23, 8, pin)
    c.hline(32, 36, 8, pin)
    c.rect(18, 7, 2, 3, pin)


def black_cap(c: Canvas, h: Half, _look: dict) -> None:
    scholar_cap(c, h, hex_color("3b3848"), hex_color("26232f"), hex_color("6a6680"), hex_color("8d8799"))


def blue_cap(c: Canvas, h: Half, look: dict) -> None:
    scholar_cap(c, h, hex_color("3c5590"), hex_color("283b68"), hex_color("6d8ac8"), hex_color("b98858"))
    # A thin braid beside one cheek, tied in blue.
    base, shade, shine = look["hair"]
    for y in range(24, 40):
        c.px(38, y, shine if y % 3 else shade)
        c.px(39, y, base if y % 3 else shade)
    c.rect(38, 40, 2, 2, hex_color("3c5590"))


def beads(c: Canvas, h: Half, look: dict) -> None:
    """The emperor's flat crown with its strings of jade beads."""
    c.ellipse(28, 9, 5, 3, look["hair"][0])
    h.box(23, 7, 27, 10, P["gold"])
    h.row(23, 27, 7, P["gold_light"])
    h.row(23, 27, 11, P["gold_dark"])
    h.box(27, 8, 27, 9, P["leaf_light"])
    h.box(13, 3, 27, 5, hex_color("332a3c"))
    h.row(13, 27, 3, P["gold"])
    h.row(13, 27, 6, P["gold_dark"])
    for i, x in enumerate((13, 15, 17)):
        for y in range(7, 16 + i):
            h.dot(x, y, hex_color("7fd1a8") if y % 2 else P["gold_light"])


HATS = {"": no_hat, "crown": crown, "phoenix": phoenix, "ponytail": ponytail, "black_cap": black_cap,
        "blue_cap": blue_cap, "beads": beads}


def back_hair(look: dict) -> Canvas:
    c = Canvas(W, H)
    base, shade, shine = look["hair"]
    h = Half(c)
    if look["locks"]:
        c.ellipse(28, 21, 12.5, 11.5, shade)
    if look["long"]:
        h.box(15, 22, 19, look["long"], base)
        h.box(18, 30, 19, look["long"] - 1, shade)
        h.row(15, 17, look["long"] + 1, base)
        h.dot(16, look["long"] + 2, base)
    elif look["locks"] > 28:
        h.box(16, 24, 21, 34, shade)
    if look["top"] == "ponytail":
        # Up from the knot, over and down along the left side.
        for y, (x0, x1) in enumerate(((17, 22), (14, 22), (12, 21), (11, 20), (10, 18), (9, 17), (8, 16), (8, 15), (7, 15),
                                      (7, 14), (7, 14), (7, 14), (7, 14), (7, 14), (7, 14), (7, 14), (8, 14), (8, 14),
                                      (8, 15), (8, 15), (8, 15), (9, 15), (9, 15), (9, 15), (10, 15), (10, 15), (10, 14),
                                      (11, 14), (11, 13), (12, 13)), 5):
            c.hline(x0, x1, y, base)
            c.px(x1, y, shade)
            c.px(x0 + 2, y, shine if 8 < y < 22 else base)
    return c


def armor(c: Canvas) -> None:
    """Gold shoulder guards and a breastplate over the robe."""
    h = Half(c)
    h.box(16, 35, 20, 37, P["gold"])
    h.row(17, 20, 34, P["gold_light"])
    h.row(15, 20, 38, P["gold_dark"])
    h.box(22, 38, 27, 41, hex_color("8d93a8"))
    h.row(22, 27, 38, hex_color("c3c9d8"))
    h.box(26, 39, 27, 40, P["gold"])


def ruler(look: dict, closed: bool) -> Canvas:
    edges = {color: ROBE_EDGE for color in TEAM}
    for color in look["hair"]:
        edges[color] = hex_color(look["edge"])
    c = throne(look["top"] in ("", "ponytail"))
    for part in ("back", "body", "head"):
        layer = back_hair(look) if part == "back" else Canvas(W, H)
        if part == "body":
            body(layer, look["woman"])
            if look.get("armor"):
                armor(layer)
        elif part == "head":
            head(layer, look, closed)
        soft_outline(layer, edges, EDGE)
        c.paste(layer, 0, 0)
    return c


def draw_all() -> None:
    for index, look in enumerate(LOOKS):
        name = f"ruler_throne_{index}"
        strip = Canvas(W * 2, H)
        for frame in range(2):
            strip.paste(ruler(look, frame == 1), W * frame, 0)
        team = Canvas(W * 2, H)
        for y in range(H):
            for x in range(W * 2):
                color = strip.get(x, y)
                team.px(x, y, color if color in TEAM else CLEAR)
        strip.save(f"units/{name}.png")
        team.save(f"units/{name}_team.png")


if __name__ == "__main__":
    draw_all()
