#!/usr/bin/env python3
"""Builds the Union style, which draws every button, field and list in Qt apps.

It is the installed Breeze style with some of its variables changed and denchu.css added at the end, so it keeps working
when Plasma updates Breeze.        usage: build.py OUTPUT_FOLDER
"""
import re
import shutil
import sys
from pathlib import Path

BREEZE = Path("/usr/share/union/styles/breeze/contents")
HERE = Path(__file__).resolve().parent

VARIABLE = re.compile(r"(--[\w-]+):\s*([^;]+);")


def main():
    output = Path(sys.argv[1])
    contents = output / "contents"
    shutil.rmtree(contents, ignore_errors=True)
    shutil.copytree(BREEZE / "images", contents / "images")
    (contents / "css").mkdir(parents=True)
    shutil.copy(HERE / "metadata.json", output)
    shutil.copy(HERE / "denchu.css", contents / "css")

    changed = dict(VARIABLE.findall((HERE / "variables.css").read_text()))
    for source in (BREEZE / "css").glob("*.css"):
        css = VARIABLE.sub(lambda match: override(match, changed), source.read_text())
        if source.name == "variables.css":
            css = define_ours_first(css, changed)
        if source.name == "style.css":
            css += '\n@import "denchu.css";\n'
        (contents / "css" / source.name).write_text(css)


def override(match, changed):
    name = match[1]
    return f"{name}: {changed[name]};" if name in changed else match[0]


def define_ours_first(css, changed):
    """Union reads variables from top to bottom, so the ones Breeze does not know must exist before they are used."""
    text_color = re.search(r"\n *--window-text-color:[^;]+;", css)[0]
    css = css.replace(text_color, "", 1)
    added = "".join(f"    {name}: {changed[name]};\n" for name in ("--edge", "--hair", "--hard", "--blood"))
    return css.replace(":root {", ":root {" + text_color + "\n" + added, 1)


if __name__ == "__main__":
    main()
