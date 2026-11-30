"""Generates the Mental Reset launcher icon (lotus on a night-blue gradient) for Android and web."""
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

APP = Path(__file__).resolve().parent.parent / "mental_reset"
S = 1024  # рисуем крупно, потом уменьшаем — так края гладкие

NAVY = (14, 20, 36)
TOP = (40, 58, 120)
PERIWINKLE = (142, 168, 255)
LAVENDER = (183, 156, 255)


def vertical_gradient(size, top, bottom):
    img = Image.new("RGB", (size, size))
    px = img.load()
    for y in range(size):
        t = y / (size - 1)
        c = tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(3))
        for x in range(size):
            px[x, y] = c
    return img


def petal(angle, length, width, color):
    """Заострённый лепесток — пересечение двух кругов (линза), основание внизу."""
    cx, base = S // 2, int(S * 0.70)
    a, b = width / 2, length / 2
    r = (a * a + b * b) / (2 * a)
    cy = base - b
    # центры кругов: cx - (r - a) и cx + (r - a); их пересечение — линза шириной width
    c1, c2 = cx - (r - a), cx + (r - a)
    m1 = Image.new("L", (S, S), 0)
    m2 = Image.new("L", (S, S), 0)
    ImageDraw.Draw(m1).ellipse([c1 - r, cy - r, c1 + r, cy + r], fill=color[3])
    ImageDraw.Draw(m2).ellipse([c2 - r, cy - r, c2 + r, cy + r], fill=color[3])
    layer = Image.new("RGBA", (S, S), color)
    layer.putalpha(ImageChops.darker(m1, m2))
    return layer.rotate(angle, center=(cx, base), resample=Image.BICUBIC)


def icon(full_bleed=True):
    bg = vertical_gradient(S, TOP, NAVY).convert("RGBA")
    # мягкое свечение за лотосом
    glow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse([S * 0.18, S * 0.16, S * 0.82, S * 0.80], fill=PERIWINKLE + (90,))
    bg = Image.alpha_composite(bg, glow.filter(ImageFilter.GaussianBlur(S * 0.08)))

    lotus = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    for ang, color in [(-62, LAVENDER), (62, LAVENDER), (-31, PERIWINKLE), (31, PERIWINKLE)]:
        lotus = Image.alpha_composite(lotus, petal(ang, int(S * 0.38), int(S * 0.16), color + (235,)))
    lotus = Image.alpha_composite(lotus, petal(0, int(S * 0.46), int(S * 0.18), (235, 240, 255, 255)))
    # линия «воды» под цветком
    ImageDraw.Draw(lotus).rounded_rectangle(
        [S * 0.30, S * 0.745, S * 0.70, S * 0.775], radius=S * 0.02, fill=PERIWINKLE + (200,))
    img = Image.alpha_composite(bg, lotus)

    if not full_bleed:  # круглая маска для favicon / web
        mask = Image.new("L", (S, S), 0)
        ImageDraw.Draw(mask).ellipse([0, 0, S - 1, S - 1], fill=255)
        img.putalpha(mask)
    return img


def main():
    square = icon(True)
    round_ = icon(False)
    for folder, px in {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}.items():
        out = APP / "android" / "app" / "src" / "main" / "res" / f"mipmap-{folder}" / "ic_launcher.png"
        square.resize((px, px), Image.LANCZOS).save(out)
    # splash: крупный круглый логотип без фона
    splash = APP / "android" / "app" / "src" / "main" / "res" / "drawable" / "splash_logo.png"
    round_.resize((288, 288), Image.LANCZOS).save(splash)

    web = APP / "web"
    round_.resize((32, 32), Image.LANCZOS).save(web / "favicon.png")
    for name, px in {"Icon-192.png": 192, "Icon-512.png": 512,
                     "Icon-maskable-192.png": 192, "Icon-maskable-512.png": 512}.items():
        (square if "maskable" in name else round_).resize((px, px), Image.LANCZOS).save(web / "icons" / name)
    square.resize((512, 512), Image.LANCZOS).save(Path(__file__).parent / "l6_shots" / "00_app_icon.png")
    print("ok")


if __name__ == "__main__":
    main()
