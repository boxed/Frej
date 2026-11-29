"""Generate the Google Play listing graphics.

Writes:
- appstore/google-play/icon-512.png: the Play listing icon, the iOS icon scaled down (Play rounds the corners itself)
- appstore/google-play/feature-graphic.png: the 1024x500 banner at the top of the listing, with the dial from the first
  phone screenshot next to the app's name

Uses the Helvetica Neue that comes with macOS.

    python3 -m venv tmp/icon/venv && tmp/icon/venv/bin/pip install pillow
    tmp/icon/venv/bin/python Android/make_store_graphics.py
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).parent.parent
PLAY = ROOT / "appstore/google-play"
IOS_ICON = ROOT / "Frej/Assets.xcassets/AppIcon.appiconset/1024.png"
SCREENSHOT = PLAY / "phone/1-today.png"
FONT = "/System/Library/Fonts/HelveticaNeue.ttc"
BOLD, REGULAR = 1, 0  # indexes into FONT

# The top dial in the 1080x2160 screenshot, with the temperatures around it
DIAL_BOX = (20, 230, 1060, 1150)
# Parts of the screenshot inside DIAL_BOX that aren't the dial: the "Today" label and the edge of the moon
NOT_DIAL = [(0, 200, 160, 252), (870, 1070, 1080, 1260)]


def font(size, index):
    return ImageFont.truetype(FONT, size, index=index)


def icon():
    Image.open(IOS_ICON).convert("RGB").resize((512, 512), Image.LANCZOS).save(PLAY / "icon-512.png")


def feature_graphic():
    width, height = 1024, 500
    image = Image.new("RGB", (width, height), "black")

    screenshot = Image.open(SCREENSHOT).convert("RGB")
    for box in NOT_DIAL:
        ImageDraw.Draw(screenshot).rectangle(box, fill="black")
    dial = screenshot.crop(DIAL_BOX)
    dial_height = height - 40
    dial = dial.resize((round(dial.width * dial_height / dial.height), dial_height), Image.LANCZOS)
    image.paste(dial, (30, 20))

    draw = ImageDraw.Draw(image)
    left = 30 + dial.width + 40
    draw.text((left, 150), "Frej", font=font(130, BOLD), fill="white")
    tagline = font(34, REGULAR)
    for i, line in enumerate(["The whole day's weather", "at a glance"]):
        draw.text((left, 315 + i * 46), line, font=tagline, fill=(170, 170, 170))
    image.save(PLAY / "feature-graphic.png")


icon()
feature_graphic()
