#!/usr/bin/env python3
"""Draws BrexUI/Media/Icon.tga: a gold "B" on a dark crimson field, in the style of Blizzard's ability icons."""
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

SIZE = 512
OUT_SIZE = 64
FONT = "/usr/share/fonts/google-noto/NotoSerif-Bold.ttf"
OUT = Path(__file__).resolve().parent.parent / "BrexUI" / "Media" / "Icon.tga"


def radial(size, inner, outer):
    mask = Image.radial_gradient("L").resize((size, size))
    return Image.composite(Image.new("RGB", (size, size), outer), Image.new("RGB", (size, size), inner), mask)


def vertical(size, stops):
    img = Image.new("RGB", (1, size))
    for y in range(size):
        t = y / (size - 1) * (len(stops) - 1)
        i = min(int(t), len(stops) - 2)
        f = t - i
        a, b = stops[i], stops[i + 1]
        img.putpixel((0, y), tuple(round(a[c] + (b[c] - a[c]) * f) for c in range(3)))
    return img.resize((size, size))


def glyph_mask(text, font):
    mask = Image.new("L", (SIZE, SIZE), 0)
    draw = ImageDraw.Draw(mask)
    left, top, right, bottom = draw.textbbox((0, 0), text, font=font)
    draw.text(((SIZE - (right - left)) / 2 - left, (SIZE - (bottom - top)) / 2 - top), text, font=font, fill=255)
    return mask


def main():
    icon = radial(SIZE, (150, 24, 30), (22, 4, 10)).convert("RGBA")

    font = ImageFont.truetype(FONT, 440)
    letter = glyph_mask("B", font)

    shadow = letter.filter(ImageFilter.GaussianBlur(18))
    icon.paste((0, 0, 0, 255), (10, 14), shadow)

    outline = letter.filter(ImageFilter.MaxFilter(17))
    icon.paste((48, 22, 6, 255), (0, 0), outline)

    gold = vertical(SIZE, [(255, 240, 170), (235, 180, 60), (150, 90, 20), (225, 170, 70)])
    icon.paste(gold, (0, 0), letter)

    shine = ImageChops.subtract(letter, letter.transform(letter.size, Image.AFFINE, (1, 0, -4, 0, 1, -6)))
    icon.paste((255, 250, 220, 255), (0, 0), shine.filter(ImageFilter.GaussianBlur(1)))

    edge = Image.new("L", (SIZE, SIZE), 0)
    ImageDraw.Draw(edge).rectangle((0, 0, SIZE - 1, SIZE - 1), outline=255, width=10)
    icon.paste((10, 4, 4, 255), (0, 0), edge.filter(ImageFilter.GaussianBlur(4)))

    small = icon.resize((OUT_SIZE, OUT_SIZE), Image.LANCZOS)
    OUT.parent.mkdir(exist_ok=True)
    small.save(OUT)
    if len(sys.argv) > 1:
        icon.resize((256, 256), Image.LANCZOS).save(sys.argv[1])


if __name__ == "__main__":
    main()
