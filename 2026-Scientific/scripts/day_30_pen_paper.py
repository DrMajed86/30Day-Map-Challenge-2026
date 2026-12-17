#!/usr/bin/env python3
"""Day 30, Pen & paper: a map drawn by hand by Majed Turkistani.
This script only prepares the photo of the drawing: it crops off the clipboard, converts to sRGB, drops all
photo metadata (including location) and makes the Instagram square. Nothing in the drawing is altered.
The original photo, outputs/Day30.jpeg, is kept out of git because it carries location metadata.
"""
import io
from pathlib import Path
from PIL import Image, ImageCms, ImageDraw, ImageFont, ImageOps

ROOT = Path(__file__).resolve().parent.parent
CROP = (0, 0, 5340, 4330)          # pixels of the 6539 x 4529 photo: paper only, without the clipboard
FONT = "/System/Library/Fonts/Supplemental/Bradley Hand Bold.ttf"

photo = Image.open(ROOT / "outputs/Day30.jpeg")
icc = photo.info.get("icc_profile")
im = ImageOps.exif_transpose(photo).convert("RGB")
if icc:
    im = ImageCms.profileToProfile(im, ImageCms.ImageCmsProfile(io.BytesIO(icc)), ImageCms.createProfile("sRGB"), outputMode="RGB")
im = im.crop(CROP)
im.info = {}                       # nothing from the camera is carried into the saved files

im.resize((3000, round(3000 * im.height / im.width)), Image.LANCZOS).save(ROOT / "outputs/day_30_pen_paper.png", optimize=True)

square = Image.new("RGB", (1080, 1080), "#f4eee0")
ImageDraw.Draw(square).text((36, 36), "Day 30 - Pen & paper", font=ImageFont.truetype(FONT, 52), fill="#26262e")
fit = ImageOps.contain(im, (1008, 1080 - 36 - 120), Image.LANCZOS)
square.paste(fit, ((1080 - fit.width) // 2, 120 + (1080 - 36 - 120 - fit.height) // 2))
square.save(ROOT / "outputs/Insta-Day30-Pen_and_paper.png", optimize=True)
square.resize((480, 480), Image.LANCZOS).save(ROOT / "docs/gallery/day_30.jpg", quality=84, optimize=True)
print("saved the Day 30 map, Instagram square and thumbnail")
