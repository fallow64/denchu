#!/usr/bin/env python3
"""Makes the sounds of the desktop: the hum of a transformer, the bird call of a pedestrian crossing, and a relay.

usage: make.py OUTPUT_FOLDER     (the ones in use are in theme/sounds/denchu)

Needs numpy and ffmpeg.
"""
import subprocess
import sys
from pathlib import Path

import numpy as np

RATE = 48000
noise = np.random.default_rng(98)  # always the same noise, so always the same sounds

THEME_INDEX = """[Sound Theme]
Name=denchu
Comment=transformer hum and crossing birds
Inherits=ocean,freedesktop
Directories=stereo

[stereo]
OutputProfile=stereo
"""


def seconds(length):
    """The time at every sample of a sound of this length."""
    return np.arange(int(length * RATE)) / RATE


def sine(frequency, t, phase=0):
    return np.sin(2 * np.pi * frequency * t + phase)


def ramp(t):
    """0 below 0, 1 above 1."""
    return np.clip(t, 0, 1)


def fade(t, fade_in, fade_out):
    return ramp(t / fade_in) * ramp((t[-1] - t) / fade_out)


# ---------------------------------------------------------------- the instruments


def hum(length):
    """A transformer on 50 Hz mains. It hums at twice that, with overtones, and wavers a little."""
    overtones = [  # (multiple of 50 Hz, loudness, phase)
        (1, 0.25, 0), (2, 1, 0.4), (3, 0.18, 1), (4, 0.55, 2), (6, 0.35, 0.7), (8, 0.16, 1.9), (12, 0.09, 0.2), (17, 0.03, 1),
    ]
    t = seconds(length)
    sound = sum(loudness * sine(50 * multiple, t, phase) for multiple, loudness, phase in overtones)
    return sound / 2.4 * (1 + 0.05 * sine(0.9, t))


def relay(loudness=1):
    """A click: a burst of noise, with a high ring and a low knock."""
    t = seconds(0.06)
    burst = noise.standard_normal(len(t)) * np.exp(-420 * t) * 0.6
    ring = sine(1850, t) * np.exp(-190 * t) * 0.4
    knock = sine(310, t) * np.exp(-90 * t) * 0.5
    return loudness * (burst + ring + knock)


def chirp(from_frequency, to_frequency, length):
    t = seconds(length)
    frequency = from_frequency + (to_frequency - from_frequency) * (t / length) ** 0.6
    phase = 2 * np.pi * np.cumsum(frequency) / RATE
    swell = np.sin(np.pi * ramp(t / length)) ** 0.7
    return (np.sin(phase) + 0.18 * np.sin(2 * phase)) * swell


def chime(frequency, length):
    t = seconds(length)
    sound = sine(frequency, t) + 0.25 * sine(2 * frequency, t) + 0.07 * sine(3 * frequency, t)
    return sound * np.exp(-2.75 * t / length) * fade(t, 0.012, 0.05)


def mix(length, *parts):
    """Puts sounds together. Each part is (when it starts, sound)."""
    result = np.zeros(int(length * RATE))
    for start, sound in parts:
        first = int(start * RATE)
        last = min(len(result), first + len(sound))
        result[first:last] += sound[: last - first]
    return result


def in_a_room(sound, loudness=0.22):
    """Adds an echo that dies away over half a second."""
    length = int(0.55 * RATE)
    echo = noise.standard_normal(length) * np.exp(-9 * np.arange(length) / RATE)
    echo /= np.sqrt((echo**2).sum())
    total = len(sound) + length
    echoed = np.fft.irfft(np.fft.rfft(sound, total) * np.fft.rfft(echo, total))
    return np.pad(sound, (0, length)) * (1 - loudness) + echoed * loudness


# ---------------------------------------------------------------- the sounds


def make_sounds():
    # the two calls of a crossing
    chick = mix(0.42, (0, chirp(2500, 3300, 0.10)), (0.13, chirp(3300, 2350, 0.16)))
    cuckoo = mix(0.62, (0, chime(988, 0.24)), (0.27, chime(784, 0.32)))

    # the power comes on, and goes off
    t = seconds(2.6)
    swelling_hum = hum(2.6) * ramp(t / 0.9) ** 2 * ramp((2.6 - t) / 1.5) * 0.55
    login = mix(3, (0, relay(0.9)), (0.05, swelling_hum), (0.9, chick * 0.22), (1.55, chick * 0.14))
    t = seconds(1.6)
    dying_hum = hum(1.6) * ramp((1.3 - t) / 1.3) ** 1.4 * 0.5
    logout = mix(1.8, (0, dying_hum), (0.02, relay(0.5)), (1.2, relay(0.8)))

    def short_hum(length, fade_in, fade_out, loudness):
        return hum(length) * fade(seconds(length), fade_in, fade_out) * loudness

    return {
        "desktop-login": login,
        "desktop-logout": logout,
        "message-new-instant": chick * 0.5,
        "dialog-information": chick * 0.4,
        "dialog-question": mix(0.6, (0, chirp(2100, 2900, 0.13) * 0.45)),
        "dialog-warning": cuckoo * 0.55,
        "dialog-error": mix(0.9, (0, cuckoo * 0.5), (0.05, short_hum(0.5, 0.01, 0.3, 0.35))),
        "bell": relay(0.55),
        "audio-volume-change": relay(0.35),
        "button-pressed": relay(0.3),
        "device-added": mix(0.4, (0, relay(0.5)), (0.1, relay(0.8))),
        "device-removed": mix(0.4, (0, relay(0.8)), (0.1, relay(0.4))),
        "power-plug": mix(1, (0, relay()), (0.03, short_hum(0.9, 0.02, 0.8, 0.4))),
        "power-unplug": mix(0.6, (0, relay()), (0.02, short_hum(0.4, 0.005, 0.38, 0.35))),
        "trash-empty": mix(0.6, *[(i * 0.045 + 0.01 * (i % 3), relay(0.5 - 0.05 * i)) for i in range(8)]),
        "completion-success": mix(0.95, (0, chick * 0.45), (0.45, chick * 0.35)),
        "alarm-clock-elapsed": mix(3.2, *[(i * 0.8, cuckoo * 0.6) for i in range(4)]),
        "battery-low": mix(1.4, (0, cuckoo * 0.5), (0.7, cuckoo * 0.4)),
    }


def save(sound, path):
    stereo = np.stack([in_a_room(sound), in_a_room(sound)], axis=1)  # a different echo for each ear
    samples = (np.clip(stereo, -1, 1) * 32767).astype("<i2").tobytes()
    command = ["ffmpeg", "-v", "error", "-y", "-f", "s16le", "-ar", str(RATE), "-ac", "2", "-i", "-"]
    command += ["-c:a", "libvorbis", "-q:a", "5", str(path)]
    subprocess.run(command, input=samples, check=True)


def main():
    theme = Path(sys.argv[1])
    (theme / "stereo").mkdir(parents=True, exist_ok=True)
    for name, sound in make_sounds().items():
        save(sound, theme / "stereo" / f"{name}.oga")
    (theme / "index.theme").write_text(THEME_INDEX)


main()
