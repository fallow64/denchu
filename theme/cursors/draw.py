#!/usr/bin/env python3
"""Draws the mouse pointers and writes them as Xcursor files.

usage: draw.py OUTPUT_FOLDER     (the ones in use are in theme/cursors/denchu)

Needs ImageMagick. Everything is drawn on a 32 x 32 grid.
"""
import os
import struct
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

INK = "#17131c"
ENAMEL = "#eef1ec"
BLOOD = "#8d1f31"
CAUTION = "#e4b400"

GRID = 32
SIZES = (24, 32, 48, 64)
FRAME_MILLISECONDS = 70

# ---------------------------------------------------------------- shapes, as pieces of SVG

ARROW_PATH = "M4 3 L4 24.500 L9.600 19.300 L13.400 27.500 L17.200 25.700 L13.500 17.800 L21 17.300 Z"
DOUBLE_ARROW_PATH = (
    "M16 3 L21.500 9.500 L17.500 9.500 L17.500 22.500 L21.500 22.500 "
    "L16 29 L10.500 22.500 L14.500 22.500 L14.500 9.500 L10.500 9.500 Z"
)


def solid(path, outline=1.7, shadow=1.9):
    """A black shape with a white outline and a hard red shadow."""
    look = f'stroke-width="{outline}" stroke-linejoin="miter"'
    return (
        f'<g transform="translate({shadow},{shadow})"><path d="{path}" fill="{BLOOD}" stroke="{BLOOD}" {look}/></g>'
        f'<path d="{path}" fill="{INK}" stroke="{ENAMEL}" {look}/>'
    )


def lines(path, width=2.2):
    """The same for lines."""
    return (
        f'<g fill="none">'
        f'<path d="{path}" transform="translate(1.5,1.5)" stroke="{BLOOD}" stroke-width="{width + 1.8}"/>'
        f'<path d="{path}" stroke="{ENAMEL}" stroke-width="{width + 2}" stroke-linecap="square"/>'
        f'<path d="{path}" stroke="{INK}" stroke-width="{width}"/>'
        f"</g>"
    )


def hair_clip(x, y, reach, angle=0, width=3.2):
    """Two crossed strips of yellow plastic."""
    r = reach
    cross = f"M{-r} {-r}L{r} {r}M{r} {-r}L{-r} {r}"
    return (
        f'<g transform="translate({x},{y}) rotate({angle})" stroke-linecap="square">'
        f'<path d="{cross}" stroke="{INK}" stroke-width="{width + 2.6}"/>'
        f'<path d="{cross}" stroke="{CAUTION}" stroke-width="{width}"/>'
        f"</g>"
    )


def double_arrow(angle):
    return f'<g transform="rotate({angle} 16 16)">{solid(DOUBLE_ARROW_PATH, 1.5, shadow=0)}</g>'


ARROW = solid(ARROW_PATH)
QUESTION_MARK = (
    '<text x="19" y="15" font-family="BIZ UDPGothic" font-weight="bold" font-size="16" '
    f'fill="{CAUTION}" stroke="{INK}" stroke-width="3" paint-order="stroke">?</text>'
)
TURNING = range(0, 90, 9)  # a cross looks the same again after 90 degrees

# ---------------------------------------------------------------- the pointers

TIP = (4, 3)
MIDDLE = (16, 16)

# name: (frames, the point that clicks, other names that programs know it by)
CURSORS = {
    "default": ([ARROW], TIP, "left_ptr arrow top_left_arrow"),
    "pointer": (
        [ARROW + hair_clip(24.5, 8.5, 3.4)], TIP,
        "hand1 hand2 pointing_hand 9d800788f1b08800ae810202380a0822 e29285e634086352946a0e7090d73106",
    ),
    "text": (
        [lines("M11 5 H14.500 L16 6.500 L17.500 5 H21 M16 6.500 V25.500 M11 27 H14.500 L16 25.500 L17.500 27 H21", 1.8)],
        MIDDLE, "xterm ibeam",
    ),
    "wait": ([hair_clip(16, 16, 7, angle, 5) for angle in TURNING], MIDDLE, "watch"),
    "progress": (
        [ARROW + hair_clip(25, 9, 3.2, angle) for angle in TURNING], TIP,
        "left_ptr_watch half-busy 08e8e1c95fe2fc01f976f1e063a24ccd 3ecb610c1bf2410f44200f48c40d3599",
    ),
    "crosshair": ([lines("M16 4 V13 M16 19 V28 M4 16 H13 M19 16 H28", 1.8)], MIDDLE, "cross tcross"),
    "move": ([double_arrow(0) + double_arrow(90)], MIDDLE, "fleur size_all all-scroll"),
    "grab": ([lines("M6 12 V6 H12 M20 6 H26 V12 M26 20 V26 H20 M12 26 H6 V20", 2.4)], MIDDLE, "openhand"),
    "grabbing": (
        [lines("M9 14 V9 H14 M18 9 H23 V14 M23 18 V23 H18 M14 23 H9 V18", 2.8)], MIDDLE, "closedhand dnd-move dnd-none",
    ),
    "not-allowed": (
        [lines("M16 6 A10 10 0 1 0 16.010 6 M9.200 9.200 L22.800 22.800", 2.6)], MIDDLE,
        "crossed_circle forbidden no-drop dnd-no-drop",
    ),
    "help": ([ARROW + QUESTION_MARK], TIP, "question_arrow whats_this left_ptr_help"),
    "copy": ([ARROW + lines("M25 5 V13 M21 9 H29", 1.8)], TIP, "dnd-copy"),
    "alias": ([ARROW + lines("M21 13 L28 6 M23 6 H28 V11", 1.8)], TIP, "dnd-link link"),
    "ns-resize": (
        [double_arrow(0)], MIDDLE,
        "size_ver sb_v_double_arrow n-resize s-resize top_side bottom_side row-resize split_v v_double_arrow",
    ),
    "ew-resize": (
        [double_arrow(90)], MIDDLE,
        "size_hor sb_h_double_arrow e-resize w-resize left_side right_side col-resize split_h h_double_arrow",
    ),
    "nwse-resize": (
        [double_arrow(-45)], MIDDLE,
        "size_fdiag nw-resize se-resize top_left_corner bottom_right_corner fd_double_arrow",
    ),
    "nesw-resize": (
        [double_arrow(45)], MIDDLE,
        "size_bdiag ne-resize sw-resize top_right_corner bottom_left_corner bd_double_arrow",
    ),
}

# ---------------------------------------------------------------- writing the files


def render(shapes, size):
    """The picture as Xcursor wants it: blue, green, red, alpha, with the colours multiplied by alpha."""
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 32 32">{shapes}</svg>'
    density = 72 * size / GRID * 4  # four times too big, then scaled down
    command = ["magick", "-background", "none", "-density", str(density), "svg:-"]
    command += ["-resize", f"{size}x{size}!", "-depth", "8", "rgba:-"]
    rgba = subprocess.run(command, input=svg.encode(), capture_output=True, check=True).stdout
    assert len(rgba) == size * size * 4

    pixels = bytearray()
    for red, green, blue, alpha in struct.iter_unpack("4B", rgba):
        pixels += bytes((blue * alpha // 255, green * alpha // 255, red * alpha // 255, alpha))
    return pixels


def write_cursor(folder, name):
    """The format is described in `man Xcursor`: a header, a table of contents, then the pictures."""
    frames, (click_x, click_y), aliases = CURSORS[name]
    picture_type = 0xFFFD0002
    delay = FRAME_MILLISECONDS if len(frames) > 1 else 0

    contents = b""
    pictures = b""
    start = 16 + 12 * len(SIZES) * len(frames)  # where the first picture begins
    for size in SIZES:
        hot_x, hot_y = round(click_x * size / GRID), round(click_y * size / GRID)
        for shapes in frames:
            contents += struct.pack("<3I", picture_type, size, start + len(pictures))
            pictures += struct.pack("<9I", 36, picture_type, size, 1, size, size, hot_x, hot_y, delay)
            pictures += render(shapes, size)
    header = b"Xcur" + struct.pack("<3I", 16, 0x10000, len(SIZES) * len(frames))
    (folder / name).write_bytes(header + contents + pictures)

    for alias in aliases.split():
        link = folder / alias
        if os.path.lexists(link):
            link.unlink()
        link.symlink_to(name)


def main():
    folder = Path(sys.argv[1])
    folder.mkdir(parents=True, exist_ok=True)
    with ThreadPoolExecutor(10) as pool:
        list(pool.map(lambda name: write_cursor(folder, name), CURSORS))


main()
