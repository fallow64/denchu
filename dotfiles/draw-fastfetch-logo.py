#!/usr/bin/env python3
"""Draws the fastfetch logo: the girl from the wallpaper, in a hole full of dark red noise.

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

COLUMNS, ROWS = 27, 17
DOTS = (COLUMNS * 2, ROWS * 3)
CELL_ASPECT = 2.5  # how much taller than wide a character is in Alacritty
OVERSAMPLING = 8  # everything is drawn this many times larger, then shrunk to dots

# The part of her.svg that is shown: its left edge, top edge and height
LEFT, TOP, HEIGHT = 74, 26, 182

TERMINAL = (0x15, 0x14, 0x1C)
ENAMEL = (0xEE, 0xF1, 0xEC)
NIGHT = (0x0B, 0x0A, 0x10)
REDS = ((0.44, (0x32, 0x12, 0x1B)), (0.51, (0x5A, 0x18, 0x26)), (0.58, (0x8D, 0x1F, 0x31)))  # from which noise level

HAIR_CLIP_POSITION = (27, 31)
HAIR_CLIP = (
    "##   ##",
    " ## ## ",
    "  ###  ",
    " ## ## ",
    "##   ##",
)

# ---------------------------------------------------------------- the picture


def draw_noise(size):
    """Soft random blotches: three layers of noise, from coarse to fine."""
    random = np.random.default_rng(7)  # always the same noise, so always the same logo
    level = np.zeros((size[1], size[0]))
    for columns, strength in ((5, 0.5), (10, 0.3), (22, 0.2)):
        rows = int(columns * ROWS * CELL_ASPECT / COLUMNS) + 1
        grid = (random.random((rows, columns)) * 255).astype("uint8")
        level += strength * np.asarray(Image.fromarray(grid).resize(size, Image.BICUBIC), float) / 255

    colors = np.full((size[1], size[0], 3), NIGHT, "uint8")
    for threshold, color in REDS:
        colors[level > threshold] = color
    return Image.fromarray(colors).convert("RGBA")


def draw_girl(size):
    svg = GIRL.read_text()
    svg = re.sub(r'<g stroke="#eef1ec" stroke-width="4.600".*?</g>', "", svg)  # the hair clip, which is stamped on later
    width = HEIGHT * COLUMNS / (ROWS * CELL_ASPECT)
    view = f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{LEFT} {TOP} {width} {HEIGHT}" preserveAspectRatio="none" '
    svg = re.sub(r"<svg [^>]*?(?=stroke-linejoin)", view, svg)
    command = ["rsvg-convert", "--width", str(size[0]), "--height", str(size[1])]
    png = subprocess.run(command, input=svg.encode(), capture_output=True, check=True).stdout
    return Image.open(io.BytesIO(png)).convert("RGBA")


def draw_picture():
    size = (DOTS[0] * OVERSAMPLING, DOTS[1] * OVERSAMPLING)
    picture = draw_noise(size)
    picture.alpha_composite(draw_girl(size))
    picture = picture.convert("RGB").resize(DOTS, Image.BOX)

    left, top = HAIR_CLIP_POSITION
    for y, line in enumerate(HAIR_CLIP):
        for x, mark in enumerate(line):
            if mark == "#":
                picture.putpixel((left + x, top + y), ENAMEL)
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
