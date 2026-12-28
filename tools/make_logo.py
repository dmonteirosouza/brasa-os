#!/usr/bin/env python3
"""Brasa OS boot artwork for the AD5X's 800×480 framebuffer."""
import argparse
from functools import lru_cache
import json
import os
from pathlib import Path

from PIL import Image, ImageColor, ImageDraw, ImageFont

W, H = 800, 480
SS = 4
BRASA = Path(__file__).resolve().parents[1] / "ui/brasa"
FONTS = os.environ.get("AD5X_NOTO_FONTS") or next(
    (directory for directory in ("/usr/share/fonts/noto", "/usr/share/fonts/truetype/noto")
     if Path(directory, "NotoSans-Regular.ttf").is_file()),
    "/usr/share/fonts/noto",
)
THEME = json.loads((BRASA / "brasa.json").read_text(encoding="utf-8"))["dark"]
GROUND = ImageColor.getrgb(THEME["screen_bg"])
TEXT = ImageColor.getrgb(THEME["text"])
TAGLINE = ImageColor.getrgb(THEME["text_muted"])
MARK = ImageColor.getrgb(THEME["secondary"])
WARNING = ImageColor.getrgb(THEME["warning"])
SUCCESS = ImageColor.getrgb(THEME["success"])
DANGER = ImageColor.getrgb("#f08a96")
TRACK = ImageColor.getrgb(THEME["elevated_bg"])


def font(name, size):
    path = Path(FONTS, f"NotoSans-{name}.ttf")
    if name in ("Black", "SemiBold") and not path.is_file():
        path = Path(FONTS, "NotoSans-Bold.ttf")
    return ImageFont.truetype(str(path), size)


@lru_cache
def flame_image(height):
    with Image.open(BRASA / "helix-plugin/brasa/icons/flame.png") as source:
        image = source.convert("RGBA")
    image = image.crop(image.getbbox())
    return image.resize((round(image.width * height / image.height), height), Image.Resampling.LANCZOS)


def draw_flame(canvas, center, height):
    flame = flame_image(round(height * SS))
    x, y = center
    left = round(x * SS - flame.width / 2)
    top = round(y * SS - flame.height / 2)
    canvas.paste(flame, (left, top), flame.getchannel("A"))


def rgb565_view(img):
    """What a 16 bpp panel shows: ad5x-fb-show keeps the top 5/6/5 bits."""
    r, g, b = img.split()
    return Image.merge("RGB", (r.point(lambda v: (v & 0xf8) | (v >> 5)),
                               g.point(lambda v: (v & 0xfc) | (v >> 6)),
                               b.point(lambda v: (v & 0xf8) | (v >> 5))))


def render(recovery, wordmark_path=None):
    canvas = Image.new("RGB", (W * SS, H * SS), GROUND)
    draw = ImageDraw.Draw(canvas)
    center = W / 2
    # Match the panel's flame tile. A flat ground survives RGB565 quantization.
    tile = (center - 56, 123, center + 56, 235)
    draw.rounded_rectangle(tuple(round(value * SS) for value in tile),
                           radius=24 * SS, fill=THEME["card_bg"],
                           outline=THEME["border"], width=2 * SS)
    draw_flame(canvas, (center, 179), 66)
    title_font = (ImageFont.truetype(wordmark_path, 64 * SS) if wordmark_path
                  else font("Bold", 64 * SS))
    draw.text((W * SS / 2, 306 * SS), "Brasa OS", font=title_font, fill=TEXT, anchor="ms")
    label = "Recuperação / Recovery" if recovery else "Adventurer 5X"
    draw.text((W * SS / 2, 347 * SS), label, font=font("SemiBold", 21 * SS),
              fill=WARNING if recovery else TAGLINE, anchor="ms")
    return canvas.resize((W, H), Image.Resampling.LANCZOS)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("-o", "--output", default="logo.jpg")
    parser.add_argument("--recovery", action="store_true", help="recovery boot screen")
    parser.add_argument("--rgb565", metavar="PNG", help="write a preview of the 16 bpp panel")
    parser.add_argument("--wordmark-font", metavar="TTF", help="override the Noto Sans Bold font")
    args = parser.parse_args()
    artwork = render(args.recovery, args.wordmark_font)
    # Baseline, full-resolution colour for stock's JPEG display fallback.
    artwork.save(args.output, "JPEG", quality=90, optimize=True, progressive=False, subsampling=0)
    print("wrote", args.output)
    if args.rgb565:
        with Image.open(args.output) as jpeg:
            rgb565_view(jpeg.convert("RGB")).save(args.rgb565)
        print("wrote", args.rgb565)


def raw_frames(jpeg):
    """make_logo.py --raw JPEG: JPEG as the framebuffer's first frame, for
    S02ad5x-logo (busybox only, no Python that early): decoded and packed by
    ad5x-fb-show's own code, gzipped next to it as NAME-16.raw.gz (RGB565
    little-endian, stride 1600, the 7.3 kernel) and NAME-32.raw.gz
    (XRGB8888 as BGRX bytes, stride 3200, 6.6). tools/test_fb_show.sh
    fails when they no longer match the JPEG."""
    import sys
    import gzip
    import importlib.machinery
    import importlib.util
    sys.dont_write_bytecode = True    # no __pycache__ next to ad5x-fb-show
    path = os.path.join(os.path.dirname(os.path.abspath(__file__)), os.pardir,
                        "buildroot/package/ad5x-system/bin/ad5x-fb-show")
    loader = importlib.machinery.SourceFileLoader("ad5x_fb_show", path)
    fb_show = importlib.util.module_from_spec(importlib.util.spec_from_loader(loader.name, loader))
    loader.exec_module(fb_show)
    im = Image.open(jpeg).convert("RGB")
    if im.size != (W, H):
        im = im.resize((W, H))
    for bpp in (16, 32):
        out = "%s-%d.raw.gz" % (os.path.splitext(jpeg)[0], bpp)
        # mtime 0, no name: the same JPEG gives the same file
        with open(out, "wb") as f:
            f.write(gzip.compress(fb_show.frame(im, bpp, W * bpp // 8), 9, mtime=0))
        print("wrote", out)


if __name__ == "__main__":
    import sys
    if len(sys.argv) == 3 and sys.argv[1] == "--raw":
        raw_frames(sys.argv[2])
    else:
        main()
