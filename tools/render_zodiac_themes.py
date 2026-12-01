#!/usr/bin/env python3
"""Arrange the guzheng plucks, drum, gong and chime into one looping bed per zodiac.

Each theme is a pentatonic phrase on the samples already in Sounds/. The loop wraps
note tails to the start so the file can repeat without a click. Output is AAC so the
twelve beds stay small next to the journey track.
"""

import array
import math
import subprocess
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SOUNDS = ROOT / "SpringFestivalCrush" / "Sounds"
OUT = SOUNDS / "bgMusic"
RATE = 22050

# Quarter-note tokens. "." is a rest. "4+0" plays two strings together.
THEMES = {
    "Rat": dict(bpm=108, line="4 6 5 4 | 6 5 4 2 | 3 4 5 6 | 4 . 2 . | 5 7 6 4 | 3 4 2 1 | 4 5 6 7 | 5 2 0 .",
                drum=2, drum_gain=0.11),
    "Ox": dict(bpm=72, line="0 . 2 . | 0 . 1 . | 2 0 . . | 0 . . . | 1 . 0 . | 2 . 4 . | 0 2 . . | 0 . . .",
                drum=4, drum_gain=0.2, gong=0.09, pad=True),
    "Tiger": dict(bpm=100, line="0 4 7 4 | 5 2 6 3 | 7 4 2 0 | 4 7 . . | 0 5 7 5 | 6 3 4 2 | 7 4 0 . | 4 . 0 .",
                  drum=2, drum_gain=0.18, gong=0.06),
    "Rabbit": dict(bpm=80, line="4 5 4 3 | 2 3 4 . | 3 4 5 6 | 4 . . . | 5 4 3 2 | 3 4 5 . | 4 3 2 3 | 4 . . .",
                   chime=(0, 16), chime_gain=0.1, pad=True),
    "Dragon": dict(bpm=86, line="0 4 7 4 | 6 7 4 2 | 0 7 5 3 | 4 2 0 . | 0 5 7 4 | 6 4 2 0 | 7 4 2 . | 0 . . .",
                   drum=4, drum_gain=0.14, gong=0.1),
    "Snake": dict(bpm=74, line="2 3 2 1 | 0 1 2 3 | 4 3 2 1 | 2 . 0 . | 3 2 1 0 | 1 2 3 4 | 2 1 0 . | 2 . . ."),
    "Horse": dict(bpm=120, line="4 4 5 4 | 6 4 5 7 | 4 5 6 4 | 5 . 4 . | 4 6 5 4 | 7 5 4 2 | 4 5 7 4 | 5 4 0 .",
                  drum=2, drum_gain=0.14),
    "Goat": dict(bpm=84, line="3 4 5 4 | 3 2 3 4 | 5 4 3 2 | 3 . . . | 4 3 2 3 | 4 5 4 2 | 3 4 3 . | 2 . . .",
                 chime=(16,), chime_gain=0.07, pad=True),
    "Monkey": dict(bpm=116, line=". 5 . 7 | 5 . 6 4 | 7 5 . 3 | 4 6 5 . | . 6 . 4 | 7 . 5 3 | 6 4 . 2 | 5 . 4 .",
                   drum=2, drum_gain=0.09, pad=True),
    "Rooster": dict(bpm=102, line="0 2 4 5 | 2 4 5 7 | 4 5 7 5 | 4 2 0 . | 2 4 5 7 | 5 4 2 0 | 4 5 7 . | 4 . 0 .",
                    chime=(7, 23), chime_gain=0.12, drum=4, drum_gain=0.08),
    "Dog": dict(bpm=92, line="2 4 3 2 | 4 3 2 0 | 2 3 4 5 | 4 2 . . | 2 3 4 2 | 5 4 3 2 | 4 2 0 . | 2 . . .",
                drum=4, drum_gain=0.1),
    "Pig": dict(bpm=104, line="0+4 2+5 4+7 2+5 | 0+4 . 4+7 . | 2+5 4 0+4 2 | 0+4 . . . | 0+4 2+6 4+7 5 | 2+5 4 2 0+4 | 4+7 2+5 0 . | 0+4 . . .",
                drum=2, drum_gain=0.13, chime=(0, 16), chime_gain=0.08, pad=True),
}


def read_mono(path: Path) -> list[float]:
    with wave.open(str(path)) as handle:
        if handle.getnchannels() != 1 or handle.getframerate() != RATE:
            raise SystemExit(f"{path.name} must be mono {RATE} Hz")
        frames = handle.getnframes()
        samples = array.array("h")
        samples.frombytes(handle.readframes(frames))
    peak = max((abs(sample) for sample in samples), default=1) or 1
    return [sample / peak for sample in samples]


def tokens(line: str) -> list[str]:
    return [token for token in line.replace("|", " ").split() if token]


def render(name: str, spec: dict, sources: dict[str, list[float]]) -> list[float]:
    notes = tokens(spec["line"])
    if len(notes) != 32:
        raise SystemExit(f"{name} has {len(notes)} beats, expected 32")
    beat = 60 / spec["bpm"]
    total = int(round(len(notes) * beat * RATE))
    mix = [0.0] * total

    def place(buffer: list[float], start: int, gain: float) -> None:
        for index, sample in enumerate(buffer):
            mix[(start + index) % total] += sample * gain

    for index, token in enumerate(notes):
        if token == ".":
            continue
        accent = 1.05 if index % 4 == 0 else 0.78 if index % 2 == 0 else 0.62
        for degree in token.split("+"):
            place(sources[f"Pluck{int(degree) + 1}"], int(index * beat * RATE), 0.5 * accent)
    # Quiet strings on the rests, so a sparse phrase stays full without raising the peak.
    if spec.get("pad"):
        for index, token in enumerate(notes):
            if token != ".": continue
            place(sources["Pluck1"], int(index * beat * RATE), 0.22)
            if index % 2 == 0:
                place(sources["Pluck3"], int(index * beat * RATE), 0.12)
    if "drum" in spec:
        step = spec["drum"]
        for index in range(0, len(notes), step):
            place(sources["Drum"], int(index * beat * RATE), spec["drum_gain"])
    if spec.get("gong"):
        place(sources["Gong"], 0, spec["gong"])
    for hit in spec.get("chime", ()):
        place(sources["Chime"], int(hit * beat * RATE), spec["chime_gain"])
    if spec.get("pad"):
        mix = [math.copysign(abs(sample) ** 0.9, sample) for sample in mix]
    peak = max((abs(sample) for sample in mix), default=1) or 1
    return [sample / peak * 0.55 for sample in mix]


def write_wav(path: Path, mix: list[float]) -> None:
    with wave.open(str(path), "w") as handle:
        handle.setnchannels(1)
        handle.setsampwidth(2)
        handle.setframerate(RATE)
        frames = array.array("h", (max(-32767, min(32767, int(sample * 32767))) for sample in mix))
        handle.writeframes(frames.tobytes())


def main() -> None:
    raise SystemExit("The shipped zodiac themes are licensed recordings. This sampler is no longer the soundtrack.")


if __name__ == "__main__":
    main()
