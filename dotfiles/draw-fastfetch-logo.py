#!/usr/bin/env python3
"""Draws the fastfetch logo: a crow on a wire in front of a red moon, in coloured half blocks.

usage: draw-fastfetch-logo.py > home/.config/fastfetch/logo.txt

Needs rsvg-convert and Pillow. Every character is two pixels, one above the other.
"""
import io
import subprocess

from PIL import Image

COLUMNS, ROWS = 36, 17

DRAWING = """
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 36 34">
  <circle cx="19" cy="15.500" r="14.500" fill="#8d1f31"/>
  <path d="M6 9 A14.500 14.500 0 0 1 33 12 A17 17 0 0 0 6 9 Z" fill="#cc5a68"/>
  <path d="M7 10.500 L11 8.600 Q12.500 6 15.500 6.500 Q18 7 18.800 9.600 Q24 13 26.500 19 L32 29.500 L29.500 30.500
           L24.500 25 Q19 26.500 15 22.500 Q11.500 18.500 12.300 12.500 L11.500 11.300 Z" fill="#17131c"/>
  <path d="M18 14 Q23 17 25 23" stroke="#5b5560" stroke-width="1" fill="none"/>
  <path d="M18.500 24 V28.500 M21.500 25 V29" stroke="#17131c" stroke-width="1.200"/>
  <rect x="14" y="8" width="1" height="1" fill="#e4b400"/>
  <path d="M0 26.500 Q18 31 36 27" stroke="#8f8ca3" stroke-width="1.300" fill="none"/>
</svg>
"""


def color_code(layer, pixel):
    return f"\033[{layer};2;{pixel[0]};{pixel[1]};{pixel[2]}m"


def character(upper, lower):
    """The two pixels as one character. Transparent ones show the terminal."""
    foreground, background = 38, 48
    if upper[3] > 127 and lower[3] > 127:
        return color_code(foreground, upper) + color_code(background, lower) + "▀\033[0m"
    if upper[3] > 127:
        return color_code(foreground, upper) + "▀\033[0m"
    if lower[3] > 127:
        return color_code(foreground, lower) + "▄\033[0m"
    return " "


def main():
    command = ["rsvg-convert", "--width", str(COLUMNS * 8)]
    png = subprocess.run(command, input=DRAWING.encode(), capture_output=True, check=True).stdout
    picture = Image.open(io.BytesIO(png)).convert("RGBA").resize((COLUMNS, ROWS * 2), Image.BOX)
    for y in range(0, ROWS * 2, 2):
        print("".join(character(picture.getpixel((x, y)), picture.getpixel((x, y + 1))) for x in range(COLUMNS)))
    return picture


if __name__ == "__main__":
    main()
