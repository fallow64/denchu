#!/usr/bin/env python3
"""Uses the VM's screen, mouse and keyboard from a script. The VM must have been started with ./denchu.sh headless.

usage: ctl.py COMMAND [COMMAND ...]

    shot FILE.png                 screenshot
    key KEYS                      press keys together, by QEMU's names: ctrl-alt-t, meta_l-2, ret
    down KEY, up KEY              press or release one key
    type TEXT
    move X Y
    click X Y [left|right|middle]
    drag X Y TO_X TO_Y
    sleep SECONDS

X and Y are for the resolution in RES, which is 1920x1080 unless you set it.
"""
import json
import os
import socket
import struct
import sys
import time
from pathlib import Path

VM_FOLDER = Path(__file__).resolve().parent.parent

# characters whose key has another name in QEMU
KEY_NAMES = {
    " ": "spc", "\n": "ret", "/": "slash", "\\": "backslash", ".": "dot", ",": "comma", "-": "minus", "=": "equal",
    ";": "semicolon", "'": "apostrophe", "`": "grave_accent", "[": "bracket_left", "]": "bracket_right",
}  # fmt: skip

# what Shift makes of the keys of a US keyboard
SHIFTED = dict(zip('!@#$%^&*()_+|:"<>?~{}', "1234567890-=\\;',./`[]"))


class Machine:
    """Talks to QEMU over its control socket (QMP: JSON, one message per line)."""

    def __init__(self):
        connection = socket.socket(socket.AF_UNIX)
        connection.connect(str(VM_FOLDER / "qmp.sock"))
        self.stream = connection.makefile("rw")
        self.stream.readline()  # greeting
        self.execute("qmp_capabilities")
        self.width, self.height = map(int, os.environ.get("RES", "1920x1080").split("x"))

    def execute(self, command, **arguments):
        self.stream.write(json.dumps({"execute": command, "arguments": arguments}) + "\n")
        self.stream.flush()
        while True:  # there can be event messages before the answer
            answer = json.loads(self.stream.readline())
            if "error" in answer:
                raise SystemExit(answer["error"])
            if "return" in answer:
                return answer["return"]

    def send(self, *events):
        self.execute("input-send-event", events=[{"type": kind, "data": data} for kind, data in events])

    # ---- keyboard

    def press(self, keys):
        self.execute("send-key", keys=[{"type": "qcode", "data": key} for key in keys.split("-")])
        time.sleep(0.03)

    def hold(self, key, is_down):
        self.send(("key", {"down": is_down, "key": {"type": "qcode", "data": key}}))
        time.sleep(0.05)

    def type(self, text):
        for character in text:
            needs_shift = character.isupper() or character in SHIFTED
            key = SHIFTED.get(character, character.lower())
            self.press(("shift-" if needs_shift else "") + KEY_NAMES.get(key, key))

    # ---- mouse

    def move(self, x, y):
        self.send(
            ("abs", {"axis": "x", "value": int(x * 32767 / self.width)}),
            ("abs", {"axis": "y", "value": int(y * 32767 / self.height)}),
        )

    def button(self, name, is_down):
        self.send(("btn", {"button": name, "down": is_down}))

    def click(self, x, y, button="left"):
        self.move(x, y)
        time.sleep(0.08)
        self.button(button, True)
        time.sleep(0.05)
        self.button(button, False)

    def drag(self, x, y, to_x, to_y):
        self.move(x, y)
        time.sleep(0.1)
        self.button("left", True)
        steps = 24
        for step in range(1, steps + 1):
            self.move(x + (to_x - x) * step / steps, y + (to_y - y) * step / steps)
            time.sleep(0.02)
        self.button("left", False)


def screenshot(path):
    """A very small VNC client. (QEMU's own screendump does not work with an accelerated screen.)"""
    from PIL import Image

    connection = socket.socket(socket.AF_UNIX)
    connection.connect(str(VM_FOLDER / "vnc.sock"))
    stream = connection.makefile("rb")

    def read(format):
        return struct.unpack(">" + format, stream.read(struct.calcsize(">" + format)))

    stream.read(12)  # version
    connection.sendall(b"RFB 003.008\n")
    stream.read(*read("B"))  # ways to log in
    connection.sendall(b"\x01")  # without a password
    stream.read(4)
    connection.sendall(b"\x01")  # others may stay connected
    width, height = read("HH")
    stream.read(16)  # pixel format
    stream.read(*read("I"))  # name

    raw, new_size = 0, -223
    connection.sendall(struct.pack(">BxxxBBBBHHHBBBxxx", 0, 32, 24, 0, 1, 255, 255, 255, 16, 8, 0))  # BGRX, please
    connection.sendall(struct.pack(">BxHii", 2, 2, raw, new_size))
    connection.settimeout(3)

    picture = Image.new("RGB", (width, height))
    good_pictures = 0
    give_up = time.monotonic() + 6
    while good_pictures < 3 and time.monotonic() < give_up:  # the first one can be out of date
        connection.sendall(struct.pack(">BBHHHH", 3, 0, 0, 0, width, height))
        try:
            while read("B") != (0,):  # skip the bell
                pass
            (rectangles,) = read("xH")
            good_pictures += 1
            for _ in range(rectangles):
                x, y, w, h, encoding = read("HHHHi")
                if encoding == new_size:
                    width, height = w, h
                    picture = Image.new("RGB", (width, height))
                    good_pictures = 0
                else:
                    picture.paste(Image.frombuffer("RGB", (w, h), stream.read(w * h * 4), "raw", "BGRX", 0, 1), (x, y))
        except TimeoutError:
            break
        time.sleep(0.08)
    picture.save(path)


def main():
    words = sys.argv[1:]
    if not words:
        raise SystemExit(__doc__)
    machine = Machine()

    def numbers(count):
        return [float(words.pop(0)) for _ in range(count)]

    while words:
        command = words.pop(0)
        if command == "shot":
            screenshot(words.pop(0))
        elif command == "key":
            machine.press(words.pop(0))
        elif command in ("down", "up"):
            machine.hold(words.pop(0), command == "down")
        elif command == "type":
            machine.type(words.pop(0))
        elif command == "move":
            machine.move(*numbers(2))
        elif command == "click":
            x, y = numbers(2)
            has_button = words and words[0] in ("left", "right", "middle")
            machine.click(x, y, words.pop(0) if has_button else "left")
        elif command == "drag":
            machine.drag(*numbers(4))
        elif command == "sleep":
            time.sleep(*numbers(1))
        else:
            raise SystemExit(f"unknown command: {command}")


main()
