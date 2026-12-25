"""The four big brushed characters over the end of a duel (DuelScreen, GDD §57): 戰勝 "chiến thắng" and
敗陣 "bại trận", as Sino-Vietnamese words are written in chữ Nôm. White on nothing, 104×104; the game
tints them. Called by generate.py."""

from PIL import Image, ImageDraw

from pixel import ASSETS

SIZE = 104
# Brush strokes on a 100×100 field: points, then the brush's width at the start and at the end.
GLYPHS = {
    "chien": [
        ([(9, 9), (10, 25)], 5, 4), ([(9, 9), (25, 8), (24, 24)], 4, 5), ([(10, 24), (24, 23)], 4, 4),
        ([(33, 8), (34, 24)], 5, 4), ([(33, 8), (50, 7), (48, 23)], 4, 5), ([(34, 23), (48, 22)], 4, 4),
        ([(12, 33), (13, 61)], 6, 5), ([(12, 33), (47, 31), (46, 60)], 5, 6), ([(14, 46), (45, 45)], 4, 4),
        ([(14, 59), (46, 58)], 5, 5), ([(3, 74), (28, 72), (56, 70)], 5, 8), ([(29, 33), (30, 97)], 6, 2),
        ([(54, 36), (74, 33), (95, 29)], 5, 8), ([(68, 4), (70, 32), (77, 60), (87, 82), (97, 92)], 7, 6),
        ([(97, 92), (97, 74)], 6, 1), ([(90, 46), (80, 66), (64, 82), (47, 94)], 8, 1), ([(80, 7), (90, 17)], 3, 9),
    ],
    "thang": [
        ([(12, 9), (13, 48), (10, 76), (3, 95)], 7, 1), ([(12, 9), (36, 7), (37, 88), (28, 84)], 5, 4),
        ([(14, 30), (35, 29)], 4, 4), ([(14, 50), (35, 49)], 4, 4),
        ([(52, 5), (59, 16)], 3, 8), ([(84, 3), (76, 16)], 8, 2), ([(48, 24), (91, 21)], 5, 7), ([(44, 39), (97, 35)], 5, 8),
        ([(68, 6), (66, 30), (57, 48), (42, 62)], 7, 1), ([(73, 38), (84, 50), (98, 59)], 4, 9),
        ([(50, 66), (86, 63), (84, 82), (79, 95), (69, 89)], 5, 3), ([(68, 52), (66, 72), (58, 86), (43, 98)], 7, 1),
    ],
    "bai": [
        ([(9, 10), (10, 68)], 7, 5), ([(9, 10), (42, 8), (41, 67)], 5, 7), ([(11, 29), (40, 28)], 4, 4),
        ([(11, 47), (40, 46)], 4, 4), ([(10, 66), (41, 65)], 5, 5), ([(19, 71), (14, 83), (3, 95)], 7, 1),
        ([(33, 71), (45, 88)], 3, 9),
        ([(64, 4), (59, 21), (47, 39)], 8, 1), ([(57, 26), (95, 22)], 5, 7),
        ([(84, 25), (77, 52), (64, 76), (45, 95)], 7, 1), ([(58, 40), (69, 62), (82, 80), (98, 92)], 4, 11),
    ],
    "tran": [
        ([(9, 7), (10, 97)], 7, 3), ([(9, 8), (33, 6), (22, 28)], 5, 3), ([(20, 29), (33, 42), (31, 56), (18, 55)], 4, 2),
        ([(43, 15), (94, 12)], 5, 7), ([(48, 28), (50, 65)], 6, 5), ([(48, 28), (89, 26), (87, 63)], 5, 6),
        ([(51, 45), (86, 44)], 4, 4), ([(50, 63), (87, 62)], 5, 5), ([(38, 80), (98, 76)], 5, 9),
        ([(68, 3), (69, 98)], 7, 2),
    ],
}


def _stroke(pen: ImageDraw.ImageDraw, points: list, first: float, last: float) -> None:
    """A brush pulled through the points, its round tip going from one width to the other."""
    lengths = [max(1.0, ((x1 - x0) ** 2 + (y1 - y0) ** 2) ** 0.5) for (x0, y0), (x1, y1) in zip(points, points[1:])]
    done, whole = 0.0, sum(lengths)
    for length, (x0, y0), (x1, y1) in zip(lengths, points, points[1:]):
        for step in range(int(length * 2) + 1):
            share = min(1.0, step / (length * 2))
            along = (done + share * length) / whole
            half = (first + (last - first) * along) * 0.62
            # Drawn a little smaller than the picture, so no stroke runs into its edge.
            x, y = 3 + (x0 + (x1 - x0) * share) * 0.94, 3 + (y0 + (y1 - y0) * share) * 0.94
            pen.ellipse((x - half, y - half * 0.85, x + half, y + half * 0.85), fill=(255, 255, 255, 255))
        done += length


def draw_all() -> None:
    folder = ASSETS / "duel"
    folder.mkdir(parents=True, exist_ok=True)
    for name, strokes in GLYPHS.items():
        image = Image.new("RGBA", (SIZE, SIZE), (255, 255, 255, 0))
        pen = ImageDraw.Draw(image)
        for points, first, last in strokes:
            _stroke(pen, points, first, last)
        image.save(folder / f"nom_{name}.png")
