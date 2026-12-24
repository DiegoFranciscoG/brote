"""Pasa los dibujos de Blender a los tamaños que usa la página.

    python art/exportar.py carpeta-llanta/ carpeta-patio/

El piso de Blender deja una sombra levísima hasta el borde de la imagen, que en la página se ve como un
recuadro. Aquí se quita, y cada objeto se recorta a lo que ocupa.
"""

import os
import sys

import numpy as np
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
IMAGES = os.path.join(ROOT, "web", "src", "img")
PUBLIC = os.path.join(ROOT, "web", "public")
ORANGE = (255, 86, 28, 255)
HAZE = 0.17


def resized(picture, size):
    return picture.resize((size, size), Image.LANCZOS)


def tire(folder):
    rubber = Image.open(os.path.join(folder, "caucho.png")).convert("RGBA")
    water = Image.open(os.path.join(folder, "agua.png")).convert("RGBA")
    for size in (1600, 900):
        resized(rubber, size).save(os.path.join(IMAGES, f"llanta-{size}.webp"), quality=80, method=6, alpha_quality=90)
    for size in (1000, 560):
        resized(water, size).save(os.path.join(IMAGES, f"agua-{size}.webp"), quality=78, method=6, alpha_quality=90)
    side = rubber.width
    inner = int(side * 1.14 / 2)
    edge = (side - inner) // 2
    mask = Image.new("L", (side, side), 0)
    ImageDraw.Draw(mask).ellipse([edge + 8, edge + 8, side - edge - 8, side - edge - 8], fill=255)
    below = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    below.paste(resized(water, inner), (edge, edge))
    whole = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    whole.paste(below, (0, 0), mask)
    whole.alpha_composite(rubber)
    resized(whole, 64).save(os.path.join(PUBLIC, "llanta-64.png"), optimize=True)
    for size in (180, 512):
        icon = Image.new("RGBA", (size, size), ORANGE)
        part = int(size * 0.84)
        icon.alpha_composite(resized(whole, part), ((size - part) // 2,) * 2)
        icon.convert("RGB").quantize(200).save(os.path.join(PUBLIC, f"llanta-{size}.png"), optimize=True)


def cleaned(path):
    pixels = np.asarray(Image.open(path).convert("RGBA")).astype(float) / 255
    alpha = np.clip((pixels[..., 3] - HAZE) / (1 - HAZE), 0, 1)
    pixels[..., 3] = alpha
    rows, columns = np.where(alpha > 0.06)
    top, bottom, left, right = rows.min(), rows.max(), columns.min(), columns.max()
    side = int(max(bottom - top, right - left) * 1.06)
    middle_x, middle_y = (left + right) // 2, (top + bottom) // 2
    picture = Image.fromarray((pixels * 255).round().astype("uint8"), "RGBA")
    return picture.crop((middle_x - side // 2, middle_y - side // 2, middle_x + side // 2, middle_y + side // 2))


def yard(folder):
    for name in sorted(os.listdir(folder)):
        if name.endswith(".png"):
            picture = resized(cleaned(os.path.join(folder, name)), 640)
            picture.save(os.path.join(IMAGES, name.replace(".png", ".webp")), quality=82, method=6, alpha_quality=88)


if __name__ == "__main__":
    tire(sys.argv[1])
    yard(sys.argv[2])
