"""General skill-tree icons (M20e, GDD §46.2): one 24×24 badge per weapon skill
(assets/icons/skill_<id>.png), passive (passive_<id>.png) and tree node (tree_<id>.png, the roots
tree_might / tree_command too), saved ×2. The badge color tells the group (skills red, passives
blue, tree green, ultimates gold, the two stat roots brown); the sign
in the middle is drawn with a few strokes.

Advisors (M20f, GDD §46.4) use the same badges: apassive_<id>.png and atree_<id>.png (their three
stat roots atree_admin / atree_diplomacy / atree_strategy, nodes and ultimates).

Run alone with `python tools/art/skill_art.py`; generate.py calls draw_all() too."""

from pixel import P, UI_SCALE, Canvas, hex_color

S = 24
INK = hex_color("3a2414")
STEEL, STEEL_DARK = hex_color("d8dde4"), hex_color("8a929c")
WOOD = P["wood"]
GOLD, GOLD_DARK, GOLD_LIGHT = P["gold"], P["gold_dark"], P["gold_light"]
RED, RED_DARK = P["red"], P["red_dark"]
GREEN, GREEN_DARK = P["leaf"], P["leaf_dark"]
WHITE = hex_color("f6efd9")
BADGES = {
    "skill": (hex_color("b8402e"), hex_color("7a2318"), hex_color("e07a5a")),
    "passive": (hex_color("3e6fb0"), hex_color("27497a"), hex_color("7ea6dc")),
    "tree": (hex_color("4f8a3a"), hex_color("2f5a22"), hex_color("8cc070")),
    "ultimate": (hex_color("c9921e"), hex_color("8a5c10"), hex_color("f2cf6a")),
    "root": (hex_color("7a4a2a"), hex_color("4a2a16"), hex_color("b07a4e")),
}


def line(c: Canvas, x0: int, y0: int, x1: int, y1: int, color) -> None:
    dx, dy = abs(x1 - x0), -abs(y1 - y0)
    sx, sy = (1 if x0 < x1 else -1), (1 if y0 < y1 else -1)
    err = dx + dy
    while True:
        c.px(x0, y0, color)
        if x0 == x1 and y0 == y1:
            return
        e2 = 2 * err
        if e2 >= dy:
            err += dy
            x0 += sx
        if e2 <= dx:
            err += dx
            y0 += sy


def badge(group: str) -> Canvas:
    """A rounded square in the group's colors with a light rim at the top left."""
    c = Canvas(S, S)
    face, dark, light = BADGES[group]
    c.rect(2, 1, 20, 22, dark)
    c.rect(1, 2, 22, 20, dark)
    c.rect(3, 2, 18, 19, face)
    c.rect(2, 3, 20, 17, face)
    c.hline(3, 20, 2, light)
    c.vline(2, 3, 19, light)
    return c


# --- Shared signs ------------------------------------------------------------------------------

def sword(c, x0=6, y0=18, x1=17, y1=5):
    line(c, x0, y0, x1, y1, STEEL)
    line(c, x0 + 1, y0, x1, y1 + 1, STEEL_DARK)
    line(c, x0 - 1, y0 - 3, x0 + 3, y0 + 1, GOLD)
    c.px(x0 - 1, y0 + 1, WOOD)
    c.px(x0 - 2, y0 + 2, WOOD)


def shield(c, cx=12, top=6):
    for y in range(top, top + 12):
        half = 5 if y < top + 7 else 5 - (y - top - 6)
        c.hline(cx - half, cx + half, y, STEEL if y > top else STEEL_DARK)
    c.vline(cx, top + 1, top + 10, RED)
    c.hline(cx - 3, cx + 3, top + 4, RED)


def horse(c, x=6, y=6):
    color, dark = P["horse"], P["horse_dark"]
    c.rect(x + 3, y + 4, 5, 9, color)
    c.rect(x + 5, y + 1, 6, 4, color)
    c.rect(x + 9, y + 3, 3, 3, color)
    c.px(x + 11, y + 5, dark)
    c.vline(x + 3, y + 2, y + 10, P["mane"])
    c.vline(x + 4, y + 1, y + 6, P["mane"])
    c.px(x + 7, y + 2, INK)
    c.px(x + 6, y, color)


def arrow(c, x0, y0, x1, y1, head=WHITE):
    line(c, x0, y0, x1, y1, WOOD)
    c.px(x1, y1, head)
    c.px(x1 - 1, y1, head)
    c.px(x1, y1 + 1, head)
    c.px(x0, y0, RED)
    c.px(x0 + 1, y0, RED)


def flag(c, x=8, color=RED):
    c.vline(x, 4, 19, WOOD)
    c.rect(x + 1, 5, 8, 6, color)
    c.hline(x + 1, x + 8, 11, RED_DARK if color == RED else color)
    c.px(x + 5, 8, GOLD_LIGHT)


def drum(c):
    c.ellipse(11.5, 8.5, 6.5, 2.5, WHITE)
    c.rect(5, 9, 14, 7, RED)
    c.ellipse(11.5, 15.5, 6.5, 2.5, RED_DARK)
    for x in (7, 11, 15):
        c.vline(x, 10, 16, GOLD)
    line(c, 15, 3, 19, 7, WOOD)


def heart(c, cx=12, cy=10, color=RED):
    c.ellipse(cx - 2.5, cy, 3, 3, color)
    c.ellipse(cx + 2.5, cy, 3, 3, color)
    for y in range(cy + 1, cy + 8):
        c.hline(cx - (6 - (y - cy)), cx + (6 - (y - cy)) - 1, y, color)
    c.px(cx - 3, cy - 1, WHITE)


def mountain(c):
    for y in range(6, 19):
        half = (y - 6) * 7 // 12
        c.hline(12 - half, 12 + half, y, P["rock"])
    for y in range(6, 10):
        half = (y - 6) * 7 // 12
        c.hline(12 - half, 12 + half, y, WHITE)
    for y in range(11, 19):
        half = (y - 11) * 5 // 8
        c.hline(6 - half, 6 + half, y, P["rock_dark"])


def tree(c):
    c.ellipse(11.5, 9, 6, 5, GREEN)
    c.ellipse(11.5, 7, 4, 3, P["leaf_light"])
    c.rect(11, 13, 2, 6, P["trunk"])
    arrow(c, 3, 19, 19, 3)


def rice(c):
    c.vline(11, 6, 19, GREEN_DARK)
    for i, y in enumerate(range(5, 14, 2)):
        c.px(10 - (i % 2), y, P["rice"])
        c.px(12 + (i % 2), y + 1, P["rice"])
    c.rect(8, 17, 8, 3, P["bowl"])


def star(c, cx=12, cy=11, color=GOLD_LIGHT):
    c.vline(cx, cy - 6, cy + 6, color)
    c.hline(cx - 6, cx + 6, cy, color)
    for d in range(1, 4):
        for sx, sy in ((1, 1), (1, -1), (-1, 1), (-1, -1)):
            c.px(cx + sx * d, cy + sy * d, color)
    c.rect(cx - 1, cy - 1, 3, 3, WHITE)


def clover(c):
    for ox, oy in ((0, -3), (0, 3), (-3, 0), (3, 0)):
        c.ellipse(11.5 + ox, 11.5 + oy, 2.6, 2.6, GREEN)
    c.rect(11, 11, 2, 2, P["leaf_light"])
    line(c, 13, 14, 16, 19, GREEN_DARK)


def scroll(c):
    c.rect(6, 6, 12, 12, WHITE)
    c.rect(5, 5, 14, 2, P["paper_shade"])
    c.rect(5, 17, 14, 2, P["paper_shade"])
    for y in (9, 11, 13, 15):
        c.hline(8, 15, y, INK)
    c.px(17, 12, RED)


def boot(c):
    c.rect(9, 5, 5, 10, WOOD)
    c.rect(9, 14, 9, 4, WOOD)
    c.hline(9, 18, 18, INK)
    for y in (8, 11):
        line(c, 3, y + 2, 7, y, WHITE)


def wind(c):
    for y, x0, x1 in ((7, 4, 15), (11, 6, 19), (15, 4, 13)):
        c.hline(x0, x1, y, WHITE)
        c.px(x1 + 1, y - 1, WHITE)
    line(c, 15, 18, 19, 14, WHITE)


def crown(c):
    c.rect(5, 11, 14, 6, GOLD)
    for x in (5, 11, 17):
        c.vline(x, 6, 11, GOLD)
        c.vline(x + 1, 7, 11, GOLD)
        c.px(x, 5, GOLD_LIGHT)
    c.hline(5, 18, 16, GOLD_DARK)
    c.px(9, 13, RED)
    c.px(14, 13, RED)


def eye(c):
    c.ellipse(11.5, 11.5, 7, 4, WHITE)
    c.ellipse(11.5, 11.5, 2.5, 2.5, RED_DARK)
    c.px(12, 11, INK)
    for x in (5, 9, 14, 18):
        line(c, x, 5, x + (1 if x > 11 else -1), 7, WHITE)


def helmet(c, plume=RED):
    c.ellipse(11.5, 12, 6, 6, STEEL)
    c.rect(5, 12, 14, 6, STEEL)
    c.rect(8, 13, 8, 2, INK)
    c.vline(11, 4, 7, plume)
    c.vline(12, 3, 7, plume)
    c.hline(5, 18, 18, STEEL_DARK)


def people(c, count=3):
    for i in range(count):
        x = 5 + i * 5
        c.ellipse(x + 1.5, 8, 2, 2, P["horse"])
        c.rect(x, 11, 4, 7, STEEL if i % 2 else RED)


# --- Icons -------------------------------------------------------------------------------------

def _blood(c):  # Huyết chiến: a broad blade dripping
    sword(c)
    for x, y in ((14, 10), (13, 12), (16, 9)):
        c.px(x, y, RED)
    c.px(13, 13, RED_DARK)


def _charge(c):  # Đột kích: a lance
    line(c, 4, 19, 19, 4, WOOD)
    for i in range(3):
        c.px(17 + i, 4 - i + 2, STEEL)
    c.rect(17, 3, 3, 3, STEEL)
    c.rect(7, 13, 4, 3, RED)


def _hold(c):  # Kiên thủ: a shield
    shield(c)


def _sweep(c):  # Hoành tảo: a crescent halberd swinging
    line(c, 5, 19, 17, 7, WOOD)
    c.ellipse(17.5, 6.5, 3.5, 3.5, STEEL)
    c.ellipse(19.5, 5.5, 2.5, 2.5, BADGES["skill"][0])
    for x in range(4, 10):
        c.px(x, 6 + (x - 4) // 2, WHITE)


def _terror(c):  # Chấn nhiếp: a mace with shock lines
    line(c, 6, 19, 13, 10, WOOD)
    c.ellipse(15, 8, 4, 4, STEEL_DARK)
    c.ellipse(15, 8, 3, 3, STEEL)
    for x, y in ((15, 2), (21, 8), (19, 3), (9, 4)):
        c.px(x, y, WHITE)


def _rally(c):  # Cổ vũ: a war drum
    drum(c)


def _duelist(c):  # Chiến thần tay đôi: crossed swords
    sword(c, 5, 18, 17, 6)
    sword(c, 18, 18, 6, 6)


def _unstoppable(c):  # Không thể cản phá: a horse head charging with speed lines
    horse(c, 7, 6)
    for y in (9, 13, 17):
        c.hline(2, 5, y, WHITE)


def _iron_cavalry(c):  # Thiết kỵ: an armored horse
    horse(c, 5, 6)
    c.rect(8, 12, 6, 4, STEEL)
    c.hline(8, 13, 16, STEEL_DARK)


def _vanguard(c):  # Tiên phong: a forward flag
    flag(c, 7)
    line(c, 4, 20, 19, 20, WHITE)


def _castle_keeper(c):  # Giữ thành: a wall with battlements
    c.rect(4, 10, 16, 9, P["stone"])
    for x in (4, 9, 14, 18):
        c.rect(x, 7, 2, 3, P["stone"])
    c.rect(10, 13, 4, 6, INK)
    c.hline(4, 19, 18, P["stone_dark"])


def _mountain_born(c):
    mountain(c)


def _forest_hunter(c):
    tree(c)


def _farmer_general(c):
    rice(c)


def _piercer(c):  # Bách bộ xuyên dương: an arrow through a target
    c.ellipse(13, 11.5, 6, 6, WHITE)
    c.ellipse(13, 11.5, 4, 4, RED)
    c.ellipse(13, 11.5, 2, 2, WHITE)
    arrow(c, 2, 20, 15, 10)


def _unyielding(c):  # Bất khuất: a cracked but standing shield
    shield(c)
    line(c, 9, 7, 13, 12, INK)
    line(c, 13, 12, 11, 16, INK)


def _awe(c):  # Uy chấn: a fierce eye
    eye(c)


def _breaker(c):  # Phá trận: an arrow round a line
    for x in (6, 10, 14):
        c.rect(x, 12, 2, 6, STEEL_DARK)
    line(c, 4, 9, 11, 4, WHITE)
    line(c, 11, 4, 19, 10, WHITE)
    line(c, 19, 10, 18, 15, WHITE)
    c.px(17, 14, WHITE)
    c.px(19, 14, WHITE)


def _second_wind(c):
    wind(c)


def _swift_feet(c):
    boot(c)


def _lucky(c):
    clover(c)


def _renowned(c):
    star(c)


def _protector(c):  # Hộ chủ: a helmet behind a shield
    helmet(c)
    shield(c, 15, 10)


def _inspiring(c):  # Khích tướng: a raised fist with shout lines
    c.rect(9, 8, 6, 6, P["horse"])
    c.rect(10, 14, 4, 6, RED)
    for x in (9, 11, 13):
        c.px(x, 8, P["horse_dark"])
    for x, y in ((5, 5), (6, 9), (18, 5), (17, 9), (11, 3), (12, 3)):
        c.px(x, y, WHITE)


def _guard_elite(c):
    people(c)


def _discipline(c):  # Kỷ luật: ranks of spears
    for x in (6, 11, 16):
        c.vline(x, 4, 19, WOOD)
        c.rect(x - 1, 3, 3, 2, STEEL)
    c.hline(4, 19, 14, RED)


def _maneuver(c):  # Điều binh: two arrows swapping
    line(c, 4, 8, 18, 8, WHITE)
    c.px(17, 7, WHITE)
    c.px(17, 9, WHITE)
    line(c, 5, 15, 19, 15, WHITE)
    c.px(6, 14, WHITE)
    c.px(6, 16, WHITE)


def _valor(c):
    helmet(c, GOLD)


def _steady(c):  # Trấn quân: a planted banner
    flag(c, 8, BADGES["passive"][0])
    c.rect(5, 18, 9, 2, P["stone"])


def _swift(c):  # Thần tốc: a horse with wind
    horse(c, 8, 6)
    for y in (8, 12, 16):
        c.hline(2, 6, y, WHITE)


def _unrivaled(c):  # Vô song: two blades over a star
    star(c, 12, 12, GOLD_LIGHT)
    sword(c, 5, 18, 17, 6)


def _veteran(c):  # Bách chiến: a scarred helmet with laurels
    helmet(c, RED)
    for y in range(8, 18, 2):
        c.px(3, y, GREEN)
        c.px(20, y, GREEN)


def _legion(c):
    crown(c)


def _might(c):  # Võ lực: a broad dao over a flexed arm band
    sword(c, 5, 19, 18, 4)
    sword(c, 6, 19, 19, 4)
    for x, y in ((15, 12), (17, 10), (19, 13)):
        c.px(x, y, GOLD_LIGHT)
    c.rect(4, 4, 4, 2, RED)


def _command(c):  # Thống suất: a commander's banner and baton
    c.vline(7, 3, 20, WOOD)
    c.rect(8, 4, 10, 7, hex_color("3e6fb0"))
    c.hline(8, 17, 11, hex_color("27497a"))
    c.rect(11, 6, 3, 3, GOLD_LIGHT)
    line(c, 11, 20, 19, 13, GOLD)
    c.px(19, 13, RED)


# --- Advisors (M20f) --------------------------------------------------------------------------

WATER, WATER_DARK = hex_color("6fb3e0"), hex_color("3a78a8")
COIN = GOLD_LIGHT


def coin(c, cx, cy):
    c.rect(cx - 2, cy - 1, 5, 3, GOLD)
    c.rect(cx - 1, cy - 2, 3, 5, GOLD)
    c.px(cx, cy, GOLD_DARK)


def mouth(c):  # speech bubble
    c.rect(5, 5, 14, 9, WHITE)
    c.rect(4, 6, 16, 7, WHITE)
    c.px(8, 14, WHITE)
    c.px(7, 15, WHITE)
    for x in (8, 12, 16):
        c.px(x, 9, INK)


def fan(c):  # feather fan
    for i, x in enumerate(range(6, 19, 2)):
        line(c, 12, 18, x, 5 + abs(i - 3), WHITE)
    c.vline(12, 17, 21, WOOD)


def _a_admin(c):  # Nội chính: a stamped seal over a scroll
    scroll(c)
    c.rect(14, 13, 5, 5, RED)
    c.px(16, 15, WHITE)


def _a_diplomacy(c):  # Ngoại giao: two hands meeting
    c.rect(4, 10, 7, 4, P["skin"] if "skin" in P else GOLD_LIGHT)
    c.rect(13, 10, 7, 4, P["skin"] if "skin" in P else GOLD_LIGHT)
    c.rect(10, 9, 4, 6, WHITE)
    c.hline(4, 9, 15, WHITE)
    c.hline(14, 19, 15, WHITE)


def _a_strategy(c):  # Mưu lược: the feather fan
    fan(c)


def _reclaim(c):  # Khai khẩn: rice on tilled rows
    rice(c)
    c.hline(5, 18, 20, WOOD)


def _thrift(c):  # Tiết kiệm: a coin pile
    coin(c, 9, 15)
    coin(c, 15, 15)
    coin(c, 12, 11)
    coin(c, 12, 7)


def _foreman(c):  # Đốc công: a hammer
    c.rect(6, 6, 10, 4, STEEL)
    c.hline(6, 15, 9, STEEL_DARK)
    line(c, 12, 10, 16, 19, WOOD)
    line(c, 13, 10, 17, 19, WOOD)


def _orator(c):
    mouth(c)


def _negotiator(c):  # Thương thuyết: scales
    c.vline(12, 5, 19, WOOD)
    c.hline(6, 18, 7, GOLD)
    c.rect(4, 11, 6, 2, GOLD_LIGHT)
    c.rect(14, 11, 6, 2, GOLD_LIGHT)
    c.vline(7, 8, 10, GOLD)
    c.vline(17, 8, 10, GOLD)
    c.hline(9, 15, 19, WOOD)


def _prestige(c):  # Uy danh: a crown
    crown(c)


def _learn(c):  # Học mưu kế: an open book
    c.rect(4, 7, 8, 11, WHITE)
    c.rect(12, 7, 8, 11, WHITE)
    c.vline(12, 7, 18, INK)
    for y in (10, 13, 16):
        c.hline(6, 10, y, STEEL_DARK)
        c.hline(14, 18, y, STEEL_DARK)


def _mastery(c):  # Tinh thông: a star over the fan
    fan(c)
    star(c, 12, 8)


def _deep(c):  # Thâm mưu: an eye
    eye(c)


def _chancellor(c):  # Tể tướng: an official's winged cap
    c.rect(8, 7, 8, 8, INK)
    c.rect(3, 10, 5, 2, INK)
    c.rect(16, 10, 5, 2, INK)
    c.hline(8, 15, 15, GOLD)
    c.px(12, 10, GOLD_LIGHT)


def _persuader(c):  # Thuyết khách: speech bubble over people
    people(c, 3)
    c.rect(8, 3, 8, 4, WHITE)
    c.px(11, 7, WHITE)


def _linked(c):  # Liên hoàn kế: chain links
    for x in (5, 11):
        c.rect(x, 9, 7, 6, STEEL)
        c.rect(x + 2, 11, 3, 2, BADGES["ultimate"][0])
    c.rect(11, 11, 2, 2, STEEL_DARK)


def _honest(c):  # Liêm chính: a clean white lotus
    for x0, x1 in ((7, 12), (17, 12), (12, 12)):
        line(c, x0, 15, x1, 6, WHITE)
    c.rect(9, 12, 7, 5, WHITE)
    c.hline(6, 18, 18, GREEN)


def _calculator(c):  # Thần toán: an abacus
    c.rect(4, 6, 16, 13, WOOD)
    c.rect(5, 7, 14, 11, hex_color("27497a"))
    c.hline(5, 18, 10, WOOD)
    for x in (7, 10, 13, 16):
        c.px(x, 8, GOLD_LIGHT)
        c.px(x, 12, GOLD_LIGHT)
        c.px(x, 14, GOLD_LIGHT)


def _fire_master(c):  # Hỏa công sư: a flame
    def disc(cx, cy, r, color):
        for y in range(cy - r, cy + r + 1):
            for x in range(cx - r, cx + r + 1):
                if (x - cx) ** 2 + (y - cy) ** 2 <= r * r + 1:
                    c.px(x, y, color)
    disc(12, 14, 6, RED)
    for y in range(4, 10):
        half = (y - 4) // 2 + 1
        c.hline(12 - half, 12 + half - 1, y, RED)
    c.px(7, 8, RED)
    c.px(17, 9, RED)
    disc(12, 15, 3, GOLD)
    c.rect(11, 10, 2, 3, GOLD)
    disc(12, 16, 1, GOLD_LIGHT)


def _eloquent(c):  # Biện tài: speech bubble with a star
    mouth(c)
    c.px(12, 7, GOLD)


def _scholar(c):  # Bác học: scroll and brush
    scroll(c)
    line(c, 15, 4, 19, 14, WOOD)
    c.px(19, 15, INK)


def _benevolent(c):
    heart(c)


def _astronomer(c):  # Thiên văn: a crescent moon and stars
    face = BADGES["passive"][0]
    for y in range(4, 20):
        for x in range(3, 20):
            if (x - 10) ** 2 + (y - 12) ** 2 <= 36:
                c.px(x, y, GOLD_LIGHT)
            if (x - 13) ** 2 + (y - 10) ** 2 <= 25:
                c.px(x, y, face)
    for x, y in ((17, 6), (18, 14), (15, 18)):
        c.px(x, y, WHITE)
        c.px(x - 1, y, WHITE)
        c.px(x, y - 1, WHITE)


def _merchant(c):  # Phú thương: a money pouch
    c.rect(7, 9, 10, 10, WOOD)
    c.rect(9, 6, 6, 3, WOOD)
    c.hline(9, 14, 9, INK)
    coin(c, 12, 14)


def _water_master(c):  # Trị thủy: waves
    for y in (8, 12, 16):
        for x in range(4, 20):
            c.px(x, y + (1 if (x // 2) % 2 else 0), WATER if y != 12 else WATER_DARK)


def _divine_plan(c):  # Thần cơ: a lightning bolt over the fan
    fan(c)
    line(c, 14, 3, 10, 10, GOLD_LIGHT)
    line(c, 10, 10, 15, 10, GOLD_LIGHT)
    line(c, 15, 10, 11, 17, GOLD_LIGHT)


ADVISOR_ICONS = {
    "root": {"admin": _a_admin, "diplomacy": _a_diplomacy, "strategy": _a_strategy},
    "tree": {"reclaim": _reclaim, "thrift": _thrift, "foreman": _foreman, "orator": _orator,
             "negotiator": _negotiator, "prestige": _prestige, "learn": _learn, "mastery": _mastery, "deep": _deep},
    "ultimate": {"chancellor": _chancellor, "persuader": _persuader, "linked": _linked},
    "passive": {"honest": _honest, "calculator": _calculator, "fire_master": _fire_master, "eloquent": _eloquent,
                "scholar": _scholar, "benevolent": _benevolent, "astronomer": _astronomer, "merchant": _merchant,
                "water_master": _water_master, "divine_plan": _divine_plan},
}


ICONS = {
    "root": {"might": _might, "command": _command},
    "skill": {"blood": _blood, "charge": _charge, "hold": _hold, "sweep": _sweep, "terror": _terror, "rally": _rally},
    "passive": {"duelist": _duelist, "unstoppable": _unstoppable, "iron_cavalry": _iron_cavalry, "vanguard": _vanguard,
                "castle_keeper": _castle_keeper, "mountain_born": _mountain_born, "forest_hunter": _forest_hunter,
                "farmer_general": _farmer_general, "piercer": _piercer, "unyielding": _unyielding, "awe": _awe,
                "breaker": _breaker, "second_wind": _second_wind, "swift_feet": _swift_feet, "lucky": _lucky,
                "renowned": _renowned, "protector": _protector, "inspiring": _inspiring},
    "tree": {"guard_elite": _guard_elite, "discipline": _discipline, "maneuver": _maneuver, "valor": _valor,
             "steady": _steady, "swift": _swift},
    "ultimate": {"unrivaled": _unrivaled, "veteran": _veteran, "legion": _legion},
}


def draw_all() -> None:
    for group, icons in ICONS.items():
        prefix = "tree" if group in ("ultimate", "root") else group
        for name, draw in icons.items():
            c = badge(group)
            draw(c)
            c.save(f"icons/{prefix}_{name}.png", UI_SCALE)
    for group, icons in ADVISOR_ICONS.items():
        prefix = "apassive" if group == "passive" else "atree"
        for name, draw in icons.items():
            c = badge(group)
            draw(c)
            c.save(f"icons/{prefix}_{name}.png", UI_SCALE)


if __name__ == "__main__":
    draw_all()
