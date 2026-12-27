#!/usr/bin/env python3
"""Makes the Denchu icon theme: the installed Papirus icons, with every colour replaced by the nearest of fourteen inks.

usage: recolour.py OUTPUT_FOLDER
"""
import configparser
import multiprocessing
import os
import re
import sys
from functools import cache
from pathlib import Path

INSTALLED = Path("/usr/share/icons")
SOURCE = "Papirus-Dark"
NAME = "Denchu"

# Everything else (toolbar symbols, status icons) already follows the colour scheme, and is linked to instead.
RECOLOURED = ("apps", "places", "mimetypes", "devices", "categories")

INKS = [
    "#17131c", "#3a2b3f", "#5b5560", "#8b8f8c", "#c3c8c2", "#eef1ec",  # black to white
    "#8d1f31", "#c4616b", "#1d4a45", "#5f8f86", "#e4b400", "#b98a3a", "#2c3c5c", "#6f83a0",
]
FOLDER_COLOURS = {"#5294e2": "#d0d5ce", "#4877b1": "#5b5560", "#1d344f": "#8d1f31"}
DOLPHIN_COLOURS = {"#127bdc": "#d0d5ce", "#1f6394": "#8d1f31"}   # like the folders in it, with a dark red back

HEX_COLOUR = re.compile(r"#([0-9a-fA-F]{6}|[0-9a-fA-F]{3})\b")

INDEX_HEADER = """[Icon Theme]
Name={name}
Comment=Recoloured Papirus icons
Inherits=Papirus-Dark,breeze-dark,hicolor
Example=folder
FollowsColorScheme=true
Directories={folders}

"""


# ---------------------------------------------------------------- colours


@cache
def to_lab(colour):
    """CIELAB: numbers that are as far apart as the colours look. (lightness, green-red, blue-yellow)"""

    def linear(channel):
        return ((channel + 0.055) / 1.055) ** 2.4 if channel > 0.04045 else channel / 12.92

    def curve(t):
        return t ** (1 / 3) if t > 0.008856 else 7.787 * t + 16 / 116

    red, green, blue = (linear(int(colour[i : i + 2], 16) / 255) for i in (1, 3, 5))
    x = (0.4124 * red + 0.3576 * green + 0.1805 * blue) / 0.95047
    y = 0.2126 * red + 0.7152 * green + 0.0722 * blue
    z = (0.0193 * red + 0.1192 * green + 0.9505 * blue) / 1.08883
    return 116 * curve(y) - 16, 500 * (curve(x) - curve(y)), 200 * (curve(y) - curve(z))


@cache
def nearest_ink(colour):
    lightness, a, b = to_lab(colour)

    def difference(ink):
        ink_lightness, ink_a, ink_b = to_lab(ink)
        return 1.25 * (lightness - ink_lightness) ** 2 + 0.55 * ((a - ink_a) ** 2 + (b - ink_b) ** 2)

    return min(INKS, key=difference)


def recolour(job):
    source, target, own_colours = job
    try:
        svg = source.read_text(encoding="utf8")
    except (OSError, UnicodeDecodeError):
        return  # a handful of Papirus icons are broken; the desktop then uses the original

    def replacement(match):
        digits = match[1].lower()
        if len(digits) == 3:
            digits = "".join(digit * 2 for digit in digits)
        colour = "#" + digits
        return own_colours.get(colour) or nearest_ink(colour)

    target.write_text(HEX_COLOUR.sub(replacement, svg), encoding="utf8")


# ---------------------------------------------------------------- the theme


def replace_link(link, points_to):
    if link.is_symlink():
        link.unlink()
    link.symlink_to(points_to)


def is_wanted(folder, size_folder, context, size):
    """Icons above 64 pixels are only bigger drawings of the same, and two sizes that nothing asks for are left out."""
    if not (INSTALLED / SOURCE / folder).is_dir() or size > 64:
        return False
    return size_folder != "42x42" and (size_folder, context) != ("18x18", "apps")


def main():
    theme = Path(sys.argv[1]) / NAME
    source_index = configparser.RawConfigParser(strict=False)
    source_index.optionxform = str  # keep upper case
    source_index.read(INSTALLED / SOURCE / "index.theme")

    jobs = []
    folders = []
    sections = []
    for folder in source_index["Icon Theme"]["Directories"].split(","):  # like 48x48/apps
        size_folder, context = folder.split("/", 1)
        section = dict(source_index[folder])
        if not is_wanted(folder, size_folder, context, int(section.get("Size", "16"))):
            continue

        target = theme / folder
        target.parent.mkdir(parents=True, exist_ok=True)
        if context in RECOLOURED:
            target.mkdir(exist_ok=True)
            for icon in (INSTALLED / SOURCE / folder).iterdir():
                if icon.is_symlink():
                    replace_link(target / icon.name, os.readlink(icon))
                elif icon.suffix == ".svg":
                    own_colours = FOLDER_COLOURS if context == "places" else {}
                    if icon.name == "org.kde.dolphin.svg":
                        own_colours = DOLPHIN_COLOURS
                    jobs.append((icon, target / icon.name, own_colours))
            if size_folder == "64x64":  # the biggest there is, so use it for everything bigger as well
                section.update(Type="Scalable", MinSize="56", MaxSize="512")
        else:
            up = "../" * (folder.count("/") + 1)
            replace_link(target, f"{up}{SOURCE}/{folder}")

        folders.append(folder)
        sections.append(f"[{folder}]\n" + "".join(f"{key}={value}\n" for key, value in section.items()))

    index = INDEX_HEADER.format(name=NAME, folders=",".join(folders)) + "\n".join(sections)
    (theme / "index.theme").write_text(index)

    with multiprocessing.get_context("fork").Pool() as pool:
        pool.map(recolour, jobs, chunksize=400)


main()
