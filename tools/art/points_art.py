"""The land-points icon (M29b): a small L of land tiles with the star on one of them.
Run from tools/art: python points_art.py"""
from pathlib import Path

from PIL import Image

ASSETS = Path(__file__).resolve().parents[2] / "assets"
INK = (58, 40, 26, 255)


def draw_all() -> None:
    icon = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    for (x, y), name in {(1, 1): "farmland", (1, 12): "forest", (12, 12): "hill"}.items():
        icon.paste(INK, (x, y, x + 11, y + 11))
        tile = Image.open(ASSETS / "tiles" / f"{name}.png").convert("RGBA")
        icon.paste(tile.crop((4, 4, 13, 13)), (x + 1, y + 1))
    star = Image.open(ASSETS / "tiles" / "key.png").convert("RGBA")
    star = star.crop(star.getbbox())
    icon.alpha_composite(star, (min(23 - star.width, 13), 1))
    icon.save(ASSETS / "icons" / "land_points.png")


if __name__ == "__main__":
    draw_all()
