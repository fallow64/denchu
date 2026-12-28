#!/usr/bin/env python3
"""Draws the fastfetch logo: the girl from the wallpaper, on an old monitor.

usage: draw-fastfetch-logo.py > home/.config/fastfetch/logo.txt

Needs rsvg-convert, Pillow and numpy. Every character is 2 x 3 dots (a Unicode "sextant") in two colours.
"""
import io
import re
import subprocess
from pathlib import Path

import numpy as np
from PIL import Image

GIRL = Path(__file__).resolve().parent.parent / "desktop/components/art/her.svg"

COLUMNS, ROWS = 30, 15
DOTS = (COLUMNS * 2, ROWS * 3)
CELL_ASPECT = 2.5  # how much taller than wide a character is in Alacritty
OVERSAMPLING = 8  # the girl is drawn this many times larger, then shrunk to dots

TERMINAL = (0x15, 0x14, 0x1C)
ENAMEL = (0xEE, 0xF1, 0xEC)
INK = (0x17, 0x13, 0x1C)
RED = (0x8D, 0x1F, 0x31)
YELLOW = (0xE4, 0xB4, 0x00)
CASE = (0xC6, 0xCB, 0xC1)
CASE_SHADE = (0x8A, 0x8E, 0x88)
CASE_DARK = (0x4A, 0x48, 0x52)

# The monitor, from back to front: colour, left, top, width and height in dots
MONITOR = (
    (CASE_DARK, 22, 36, 16, 6),  # neck
    (CASE_SHADE, 12, 39, 36, 3),  # foot
    (CASE, 2, 0, 56, 36),
    (CASE_SHADE, 56, 0, 2, 36),  # right side
    (CASE_SHADE, 2, 33, 56, 3),  # underside
    (INK, 6, 3, 48, 25),  # edge of the glass
    (CASE_DARK, 8, 31, 12, 1),  # maker's name
    (YELLOW, 50, 31, 2, 1),  # power light
)
SCREEN = (8, 4, 44, 23)  # left, top, width and height in dots

# The part of her.svg that is on the screen: its middle, top edge and height
MIDDLE, TOP, HEIGHT = 100, 22, 144

# Too small to shrink well, so these are placed by hand: colour, left, top, dots
DETAILS = (
    (INK, 25, 17, ("##", "##", "##")),  # eyes
    (INK, 35, 17, ("##", "##", "##")),
    (CASE_SHADE, 29, 22, ("###",)),  # mouth
    (ENAMEL, 38, 23, ("## ##", " ### ", "## ##")),  # hair clip
)

# ---------------------------------------------------------------- the picture


def draw_girl(size):
    svg = GIRL.read_text()
    svg = re.sub(r'<g stroke="#eef1ec" stroke-width="4.600".*?</g>', "", svg)  # the hair clip
    svg = re.sub(r'<g fill="#17131c">.*?</g>', "", svg)  # the eyes
    svg = re.sub(r'<path d="M97 137.*?/>', "", svg)  # the mouth
    dot_aspect = CELL_ASPECT * 2 / 3
    width = HEIGHT * size[0] / (size[1] * dot_aspect)
    view = f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{MIDDLE - width / 2} {TOP} {width} {HEIGHT}" '
    svg = re.sub(r"<svg [^>]*?(?=stroke-linejoin)", view + 'preserveAspectRatio="none" ', svg)
    command = ["rsvg-convert", "--width", str(size[0] * OVERSAMPLING), "--height", str(size[1] * OVERSAMPLING)]
    png = subprocess.run(command, input=svg.encode(), capture_output=True, check=True).stdout
    return Image.open(io.BytesIO(png)).convert("RGBA")


def draw_picture():
    picture = Image.new("RGB", DOTS, TERMINAL)
    for color, left, top, width, height in MONITOR:
        picture.paste(color, (left, top, left + width, top + height))

    left, top, *size = SCREEN
    girl = draw_girl(size)
    screen = Image.new("RGBA", girl.size, RED)
    screen.alpha_composite(girl)
    picture.paste(screen.convert("RGB").resize(size, Image.BOX), (left, top))

    for color, left, top, lines in DETAILS:
        for y, line in enumerate(lines):
            for x, mark in enumerate(line):
                if mark == "#":
                    picture.putpixel((left + x, top + y), color)
    return np.asarray(picture, float)


# ---------------------------------------------------------------- the picture as text


def sextant(pattern):
    """The character whose dots are the bits of PATTERN: top left, top right, middle left, and so on."""
    ordinary = {0b000000: " ", 0b010101: "▌", 0b101010: "▐", 0b111111: "█"}  # these are not in the sextant block
    if pattern in ordinary:
        return ordinary[pattern]
    skipped = 1 + (pattern > 0b010101) + (pattern > 0b101010)
    return chr(0x1FB00 + pattern - skipped)


def color_code(layer, color):
    red, green, blue = (round(channel) for channel in color)
    return f"\033[{layer};2;{red};{green};{blue}m"


def is_terminal_color(color):
    return np.abs(color - TERMINAL).max() < 5


def character(dots):
    """The pattern and the two colours that come closest to six dots."""
    best_error = np.inf
    for pattern in range(32):  # the other 32 are the same with the colours swapped
        lit = np.array([pattern >> bit & 1 for bit in range(6)], bool)
        back = dots[~lit].mean(axis=0)
        front = dots[lit].mean(axis=0) if lit.any() else back
        error = ((dots[lit] - front) ** 2).sum() + ((dots[~lit] - back) ** 2).sum()
        if error < best_error - 1e-6:
            best_error, best = error, (pattern, front, back)

    pattern, front, back = best
    if np.abs(front - back).max() < 6:
        pattern, back = 0, dots.mean(axis=0)
    if pattern and is_terminal_color(front):
        pattern, front, back = 63 - pattern, back, front

    front_code = color_code(38, front) if pattern else ""
    back_code = "" if is_terminal_color(back) else color_code(48, back)
    reset = "\033[0m" if front_code or back_code else ""
    return front_code + back_code + sextant(pattern) + reset


def main():
    picture = draw_picture()
    for y in range(0, DOTS[1], 3):
        print("".join(character(picture[y : y + 3, x : x + 2].reshape(6, 3)) for x in range(0, DOTS[0], 2)))


if __name__ == "__main__":
    main()
