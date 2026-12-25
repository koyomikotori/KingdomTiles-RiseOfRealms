"""Helpers for the small painted scenes (policy_art, tech_art; M30a): dithered skies, ridges, and the
game's own finished sprites tinted and set on the ground."""

import math
import random

from PIL import Image

from pixel import ASSETS, Canvas, P, hex_color

RED, BLUE, GREEN, PLUM, GOLD = (205, 74, 52), (70, 116, 190), (92, 150, 84), (142, 84, 150), (236, 184, 62)
STATES = ("stand", "walk", "attack", "fall", "cheer", "charge")
INK = P["outline"]


def mix(a, b, t: float) -> tuple:
    return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(3)) + (255,)


def sky(c: Canvas, top: str, low: str, horizon: int, bands: int = 6) -> None:
    """A banded sky, the bands' edges dithered."""
    a, b = hex_color(top), hex_color(low)
    c.rect(0, 0, c.width, c.height, b)
    for y in range(horizon):
        at = y / max(1, horizon - 1) * (bands - 1)
        for x in range(c.width):
            step = int(at) + (1 if at % 1.0 > (0.35 if (x + y) % 2 else 0.8) else 0)
            c.px(x, y, mix(a, b, min(1.0, step / (bands - 1))))


def ridge(c: Canvas, seed: int, base: int, height: int, color: str, light: str = "", step: int = 17) -> None:
    """A line of mountains filled down to `base`, a lit left side on each."""
    rng = random.Random(seed)
    peaks = [(x + rng.randint(-4, 4), base - rng.randint(height // 2, height)) for x in range(-step, c.width + step * 2, step)]
    for x in range(c.width):
        y = min(base - 2, *(py + abs(x - px) * (0.55 if x < px else 0.7) for px, py in peaks))
        near = min(peaks, key=lambda p: p[1] + abs(x - p[0]) * (0.55 if x < p[0] else 0.7))
        for yy in range(int(y), base):
            lit = light and x < near[0] and yy < y + 7 - (x + yy) % 2
            c.px(x, yy, hex_color(light if lit else color))


def ground(c: Canvas, seed: int, top: int, color: str, dark: str, light: str) -> None:
    rng = random.Random(seed)
    c.rect(0, top, c.width, c.height - top, hex_color(color))
    for _ in range(70):
        x, y = rng.randrange(c.width), rng.randrange(top + 1, c.height)
        c.hline(x, x + rng.randint(0, 2), y, hex_color(rng.choice((dark, dark, light))))


def image(folder: str, name: str) -> Image.Image:
    return Image.open(ASSETS / folder / f"{name}.png").convert("RGBA")


def put(c: Canvas, art: Image.Image, x: int, foot: int, flip: bool = False, dim: float = 0.0, tint=(20, 16, 40)) -> None:
    """`art` with its bottom middle at (x, foot)."""
    if flip:
        art = art.transpose(Image.FLIP_LEFT_RIGHT)
    if dim > 0.0:
        art = shade(art, dim, tint)
    at = (x - art.width // 2, foot - art.height)
    left, top = max(0, -at[0]), max(0, -at[1])
    if left < art.width and top < art.height:
        c.image.alpha_composite(art, (max(0, at[0]), max(0, at[1])), (left, top))


def shade(art: Image.Image, amount: float, tint) -> Image.Image:
    flat = Image.new("RGBA", art.size, tuple(tint) + (255,))
    out = Image.blend(art, flat, amount)
    out.putalpha(art.getchannel("A"))
    return out


def man(name: str, team=RED, state: str = "stand", frame: int = 0) -> Image.Image:
    """One frame of a unit or officer sheet, tinted like GameArt.draw_unit."""
    base = image("units", name)
    rows = 7 if name.startswith("general") else 5 if name.startswith("advisor") else 6
    size = (base.width // 4, base.height // rows)
    box = (frame * size[0], STATES.index(state) * size[1])
    region = box + (box[0] + size[0], box[1] + size[1])
    out = base.crop(region)
    for layer, color in {"_team": team, "_hair": (58, 46, 66), "_accent": GOLD}.items():
        path = ASSETS / "units" / f"{name}{layer}.png"
        if path.exists():
            grey = Image.open(path).convert("RGBA").crop(region)
            tinted = Image.new("RGBA", grey.size)
            tinted.putdata([(r * color[0] // 255, g * color[1] // 255, b * color[2] // 255, a) for r, g, b, a in
                            (grey.getpixel((x, y)) for y in range(grey.height) for x in range(grey.width))])
            out.alpha_composite(tinted)
    return out


def house(name: str, frames: int = 1) -> Image.Image:
    art = image("buildings", name)
    # Down to its foot: the picture keeps empty room under it (BuildingCanvas).
    return art.crop((0, 0, art.width // frames, art.getbbox()[3]))


def walker(name: str, frame: int = 0) -> Image.Image:
    art = image("map", name)
    return art.crop((frame * art.width // 2, 0, (frame + 1) * art.width // 2, art.height))


def shadow(c: Canvas, x: int, y: int, half: int) -> None:
    for xx in range(x - half, x + half + 1):
        if 0 <= xx < c.width and 0 <= y < c.height:
            c.px(xx, y, mix(c.get(xx, y), (20, 14, 20), 0.35))


def stand(c: Canvas, art: Image.Image, x: int, foot: int, flip: bool = False, half: int = 5) -> None:
    shadow(c, x, foot, half)
    put(c, art, x, foot, flip)


def sprite(c: Canvas, rows: list, colors: dict, x: int, y: int) -> None:
    """A small drawing typed as rows of letters."""
    art = Canvas(max(len(r) for r in rows) + 2, len(rows) + 2)
    for yy, row in enumerate(rows):
        for xx, letter in enumerate(row):
            if letter in colors:
                art.px(xx + 1, yy + 1, hex_color(colors[letter]))
    art.outline()
    c.paste(art, x, y)


def glow(c: Canvas, cx: int, cy: int, radius: float, color, strength: float) -> None:
    for y in range(c.height):
        for x in range(c.width):
            near = 1.0 - math.hypot(x - cx, (y - cy) * 1.2) / radius
            if near > 0.0:
                step = round(near * 5 + (0.25 if (x + y) % 2 else -0.25)) / 5
                c.px(x, y, mix(c.get(x, y), color, max(0.0, min(1.0, step)) * strength))


def banner(c: Canvas, x: int, top: int, foot: int, color, flip: bool = False) -> None:
    dark = mix(color, (30, 10, 20), 0.35)
    c.rect(x, top, 2, foot - top, P["wood_dark"])
    c.px(x, top - 1, P["gold"])
    side = -1 if flip else 1
    for y in range(11):
        for i in range(8 - (1 if y % 4 == 3 else 0)):
            xx = x + (2 + i if side > 0 else -1 - i)
            c.px(xx, top + 1 + y, INK if y in (0, 10) else dark if i > 5 else tuple(color) + (255,))
    for y in range(4, 8):
        c.hline(x + (4 if side > 0 else -5), x + (6 if side > 0 else -3), top + y, P["gold_light"])


def lantern(c: Canvas, x: int, y: int) -> None:
    glow(c, x + 2, y + 3, 9, (255, 190, 90), 0.45)
    c.rect(x + 1, y, 3, 1, P["gold_dark"])
    c.rect(x, y + 1, 5, 4, P["red_light"])
    c.rect(x + 1, y + 1, 2, 4, hex_color("ffd98a"))
    c.rect(x + 1, y + 5, 3, 1, P["gold_dark"])


def tent(c: Canvas, x: int, foot: int, half: int) -> None:
    for y in range(half + 3):
        w = round(half * y / (half + 2))
        c.hline(x - w - 1, x + w + 1, foot - half - 3 + y, INK)
        c.hline(x - w, x + w, foot - half - 3 + y, hex_color("e9dcb8"))
        c.hline(x, x + w, foot - half - 3 + y, hex_color("cdb98e"))
        if y > 6:
            c.hline(x - (y - 6) // 3, x + (y - 6) // 3, foot - half - 3 + y, P["door"])
    c.hline(x - half - 1, x + half + 1, foot, INK)
