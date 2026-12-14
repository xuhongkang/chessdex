#!/usr/bin/env python3
"""Synthesize ChessDex's chiptune UI/game sounds (stdlib only).

Usage: python3 tool/gen_sfx.py

Every sound is a list of notes rendered on NES-style voices (pulse,
triangle, noise) with short attack/decay envelopes and optional pitch
sweeps. Output: 16-bit mono 22.05 kHz WAVs in assets/sfx/.
"""

from __future__ import annotations

import math
import pathlib
import random
import struct
import wave
from dataclasses import dataclass

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "sfx"
RATE = 22050


@dataclass
class Note:
    start: float  # seconds
    dur: float  # seconds
    freq: float  # Hz (ignored for noise)
    voice: str = "pulse"  # pulse | pulse25 | pulse12 | tri | sine | noise
    vol: float = 0.5
    sweep: float = 1.0  # end freq = freq * sweep (exponential)
    attack: float = 0.004
    release: float = 0.6  # fraction of dur spent decaying


def note_hz(name: str) -> float:
    names = {"C": -9, "D": -7, "E": -5, "F": -4, "G": -2, "A": 0, "B": 2}
    base = names[name[0]]
    i = 1
    if name[i] in "#b":
        base += 1 if name[i] == "#" else -1
        i += 1
    octave = int(name[i:])
    return 440.0 * 2 ** ((base + (octave - 4) * 12) / 12)


def render(notes: list[Note], tail: float = 0.02) -> list[float]:
    total = max(n.start + n.dur for n in notes) + tail
    buf = [0.0] * int(total * RATE)
    rng = random.Random(7)
    for n in notes:
        start = int(n.start * RATE)
        length = int(n.dur * RATE)
        phase = 0.0
        noise_val = 0.0
        noise_clock = 0.0
        for i in range(length):
            t = i / max(1, length - 1)
            freq = n.freq * (n.sweep**t)
            phase = (phase + freq / RATE) % 1.0
            if n.voice == "tri":
                s = 4 * abs(phase - 0.5) - 1
            elif n.voice == "sine":
                s = math.sin(2 * math.pi * phase)
            elif n.voice == "noise":
                noise_clock += freq / RATE
                if noise_clock >= 1:
                    noise_clock -= 1
                    noise_val = rng.uniform(-1, 1)
                s = noise_val
            else:
                duty = {"pulse": 0.5, "pulse25": 0.25, "pulse12": 0.125}[n.voice]
                s = 1.0 if phase < duty else -1.0
            secs = i / RATE
            env = min(1.0, secs / n.attack) if n.attack > 0 else 1.0
            rel_start = 1 - n.release
            if t > rel_start:
                env *= max(0.0, 1 - (t - rel_start) / n.release) ** 1.5
            idx = start + i
            if idx < len(buf):
                buf[idx] += s * env * n.vol
    return buf


def lowpass(samples: list[float], cutoff: float) -> list[float]:
    """Two one-pole passes: rounds off clicks and buzz for UI sounds."""
    a = 1 - math.exp(-2 * math.pi * cutoff / RATE)
    out = samples
    for _ in range(2):
        y = 0.0
        filtered = []
        for x in out:
            y += a * (x - y)
            filtered.append(y)
        out = filtered
    return out


def write(name: str, samples: list[float], gain: float = 0.55) -> None:
    peak = max(1e-6, max(abs(s) for s in samples))
    scale = gain / peak
    path = OUT / f"{name}.wav"
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(
            b"".join(
                struct.pack("<h", int(max(-1, min(1, s * scale)) * 32767))
                for s in samples
            )
        )
    print("wrote", path.relative_to(ROOT), f"{len(samples) / RATE:.2f}s")


def seq(names: list[str], step: float, voice: str = "pulse25", vol: float = 0.5,
        start: float = 0.0, hold: float = 1.0) -> list[Note]:
    return [
        Note(start + i * step, step * hold, note_hz(n), voice, vol)
        for i, n in enumerate(names)
    ]


# High-frequency UI sounds are sine-based, soft-attacked and low-passed so
# they read as warm, rounded taps rather than chiptune beeps. Entries may
# carry a third element: low-pass cutoff in Hz.
SOUNDS: dict[str, tuple] = {
    # --- UI (frequent: keep warm and quiet) ---
    "soft_press": ([
        Note(0, 0.06, note_hz("D5"), "sine", 0.5, attack=0.012, release=0.9),
        Note(0, 0.06, note_hz("D4"), "sine", 0.2, attack=0.012, release=0.9),
    ], 0.14, 1600),
    "select": ([
        Note(0, 0.05, note_hz("E5"), "sine", 0.5, attack=0.008, release=0.9),
    ], 0.18, 2000),
    "click": ([
        Note(0, 0.075, note_hz("G4"), "sine", 0.55, sweep=1.12, attack=0.003, release=0.85),
        Note(0.012, 0.055, note_hz("D5"), "sine", 0.22, attack=0.004, release=0.9),
        Note(0, 0.08, note_hz("G3"), "tri", 0.25, attack=0.004, release=0.85),
    ], 0.4, 2200),
    # A piece picked up: a soft rising pip.
    "lift": ([
        Note(0, 0.05, note_hz("C5"), "sine", 0.4, sweep=1.25, attack=0.006, release=0.85),
    ], 0.22, 1800),
    "soft_engage": ([
        Note(0, 0.09, note_hz("C5"), "sine", 0.4, sweep=1.26, attack=0.015, release=0.8),
    ], 0.14, 1500),
    "soft_release": ([
        Note(0, 0.08, note_hz("E5"), "sine", 0.35, sweep=0.8, attack=0.015, release=0.85),
    ], 0.11, 1400),
    # A coach line appears: a soft two-note "mm-hm".
    "coach": ([
        Note(0, 0.07, note_hz("A4"), "sine", 0.45, attack=0.015, release=0.8),
        Note(0.075, 0.1, note_hz("D5"), "sine", 0.4, attack=0.015, release=0.85),
    ], 0.22, 1800),
    "whoosh_open": ([
        Note(0, 0.16, 300, "noise", 0.25, sweep=8.0, release=0.5),
        Note(0, 0.14, note_hz("C5"), "pulse12", 0.3, sweep=2.0),
    ], 0.45),
    "whoosh_close": ([
        Note(0, 0.14, 2400, "noise", 0.25, sweep=0.15, release=0.5),
        Note(0, 0.12, note_hz("C6"), "pulse12", 0.3, sweep=0.5),
    ], 0.45),
    "confirm": (seq(["C5", "E5", "G5", "C6"], 0.055, "pulse25", hold=1.4), 0.55),
    "notify": (seq(["G5", "D6"], 0.08, "pulse", 0.45, hold=1.3), 0.5),
    "badge": (
        seq(["C5", "E5", "G5", "C6", "E6", "G6"], 0.05, "pulse25", hold=1.2)
        + [Note(0.3, 0.3, note_hz("C7"), "pulse12", 0.35, release=0.9)]
        + [Note(0.3, 0.3, note_hz("C4"), "tri", 0.5, release=0.9)],
        0.6,
    ),
    # --- Game ---
    "move": ([
        Note(0, 0.03, 900, "noise", 0.35, sweep=0.5),
        Note(0, 0.05, note_hz("G4"), "tri", 0.6, sweep=0.7),
    ], 0.55),
    # Quiet moves by piece: one wooden "thock", weighted to the piece. Pawns
    # tick, knights hop then land, bishops glide in, rooks and queens land
    # solid, the king sets down heaviest.
    "move_pawn": ([
        Note(0, 0.025, 1600, "noise", 0.3, sweep=0.5),
        Note(0, 0.04, note_hz("A4"), "tri", 0.55, sweep=0.75),
    ], 0.45),
    "move_knight": ([
        Note(0, 0.05, note_hz("E5"), "sine", 0.22, sweep=1.5, attack=0.005, release=0.8),
        Note(0.045, 0.03, 1000, "noise", 0.35, sweep=0.5),
        Note(0.045, 0.05, note_hz("D4"), "tri", 0.6, sweep=0.7),
    ], 0.55),
    "move_bishop": ([
        Note(0, 0.06, 3000, "noise", 0.12, sweep=0.3, release=0.9),
        Note(0.03, 0.03, 1100, "noise", 0.3, sweep=0.5),
        Note(0.03, 0.05, note_hz("F4"), "tri", 0.6, sweep=0.72),
    ], 0.5),
    "move_rook": ([
        Note(0, 0.035, 700, "noise", 0.4, sweep=0.5),
        Note(0, 0.07, note_hz("C4"), "tri", 0.7, sweep=0.65),
        Note(0, 0.05, note_hz("C3"), "tri", 0.3),
    ], 0.6),
    "move_queen": ([
        Note(0, 0.035, 800, "noise", 0.35, sweep=0.5),
        Note(0, 0.07, note_hz("B3"), "tri", 0.7, sweep=0.7),
        Note(0.01, 0.12, note_hz("B5"), "pulse12", 0.1, release=0.9),
    ], 0.6),
    "move_king": ([
        Note(0, 0.045, 500, "noise", 0.45, sweep=0.4),
        Note(0, 0.1, note_hz("G3"), "tri", 0.75, sweep=0.6),
        Note(0, 0.12, note_hz("G2"), "tri", 0.4, sweep=0.8),
    ], 0.65),
    "capture": ([
        Note(0, 0.09, 1800, "noise", 0.55, sweep=0.2, release=0.7),
        Note(0, 0.08, note_hz("C5"), "pulse", 0.4, sweep=0.35),
        Note(0.02, 0.08, note_hz("C3"), "tri", 0.6, sweep=0.6),
    ], 0.65),
    # Taking a rook or queen: a deeper crunch with a low boom under it.
    "capture_heavy": ([
        Note(0, 0.12, 1400, "noise", 0.6, sweep=0.15, release=0.75),
        Note(0, 0.1, note_hz("A4"), "pulse", 0.35, sweep=0.3),
        Note(0.015, 0.18, note_hz("A2"), "tri", 0.7, sweep=0.55, release=0.7),
    ], 0.7),
    # Check: the move lands, then a low tritone stabs twice over a rumble.
    "check": ([
        Note(0, 0.035, 600, "noise", 0.45, sweep=0.5),
        Note(0, 0.06, note_hz("C4"), "tri", 0.5, sweep=0.7),
        Note(0.03, 0.1, note_hz("F#3"), "pulse", 0.36),
        Note(0.03, 0.1, note_hz("C4"), "pulse25", 0.28),
        Note(0.15, 0.17, note_hz("F#3"), "pulse", 0.36, sweep=0.94, release=0.8),
        Note(0.15, 0.17, note_hz("C4"), "pulse25", 0.28, sweep=0.94, release=0.8),
        Note(0.03, 0.32, note_hz("C2"), "tri", 0.55, release=0.6),
    ], 0.6),
    # Castling: the king sets down, the rook slides past and lands beside it.
    "castle": ([
        Note(0, 0.03, 800, "noise", 0.35, sweep=0.5),
        Note(0, 0.06, note_hz("G3"), "tri", 0.65, sweep=0.65),
        Note(0.05, 0.08, 2500, "noise", 0.12, sweep=0.3, release=0.9),
        Note(0.1, 0.03, 1000, "noise", 0.3, sweep=0.5),
        Note(0.1, 0.05, note_hz("C4"), "tri", 0.6, sweep=0.7),
    ], 0.55),
    "promote": (
        seq(["G4", "C5", "E5", "G5", "C6"], 0.04, "pulse25", hold=1.2)
        + [Note(0.2, 0.2, note_hz("C7"), "pulse12", 0.3, release=0.9)],
        0.55,
    ),
    "game_start": (
        seq(["C5", "G4", "C5", "E5", "G5"], 0.07, "pulse", 0.45, hold=0.9)
        + [Note(0.35, 0.25, note_hz("C6"), "pulse", 0.45, release=0.8),
           Note(0, 0.6, note_hz("C3"), "tri", 0.5, release=0.4)],
        0.55,
    ),
    "win": (
        seq(["C5", "E5", "G5"], 0.09, "pulse", 0.45, hold=0.9)
        + seq(["E5", "G5", "C6"], 0.09, "pulse25", 0.35, start=0.27, hold=0.9)
        + [Note(0.54, 0.45, note_hz("C6"), "pulse", 0.45, release=0.7),
           Note(0.54, 0.45, note_hz("G5"), "pulse25", 0.3, release=0.7),
           Note(0, 0.99, note_hz("C3"), "tri", 0.5, release=0.3)],
        0.6,
    ),
    "lose": (
        seq(["G4", "F#4", "F4"], 0.16, "pulse", 0.45, hold=0.95)
        + [Note(0.48, 0.6, note_hz("E4"), "pulse", 0.45, sweep=0.94, release=0.8),
           Note(0, 1.08, note_hz("E2"), "tri", 0.5, release=0.4)],
        0.55,
    ),
    "draw": (
        seq(["E5", "C5", "E5", "D5"], 0.1, "pulse25", 0.45, hold=1.0)
        + [Note(0, 0.45, note_hz("G3"), "tri", 0.45, release=0.5)],
        0.5,
    ),
    "low_time": ([
        Note(0, 0.05, note_hz("E6"), "pulse", 0.5),
        Note(0.12, 0.05, note_hz("E6"), "pulse", 0.5),
        Note(0.24, 0.05, note_hz("E6"), "pulse", 0.5),
    ], 0.5),
    "illegal": ([
        Note(0, 0.09, note_hz("C3"), "pulse", 0.5, sweep=0.8),
        Note(0.1, 0.12, note_hz("A2"), "pulse", 0.5, sweep=0.8),
    ], 0.45),
    "tick": ([
        Note(0, 0.03, note_hz("A5"), "sine", 0.5, attack=0.004, release=0.85),
    ], 0.12, 2400),
    # --- Commentary ---
    "tactic": ([
        Note(0, 0.05, 2600, "noise", 0.4, sweep=0.3),
        Note(0, 0.06, note_hz("E5"), "pulse", 0.45),
        Note(0.06, 0.06, note_hz("A5"), "pulse", 0.45),
        Note(0.12, 0.16, note_hz("E6"), "pulse25", 0.4, release=0.8),
        Note(0, 0.28, note_hz("A3"), "tri", 0.5, release=0.6),
    ], 0.55),
    "brilliant": (
        seq(["E6", "G#6", "B6", "E7"], 0.045, "pulse12", 0.35, hold=1.5)
        + seq(["B5", "E6", "G#6", "B6"], 0.045, "pulse25", 0.3, start=0.02, hold=1.5)
        + [Note(0.18, 0.35, note_hz("E7"), "pulse12", 0.3, release=0.9),
           Note(0, 0.5, note_hz("E3"), "tri", 0.45, release=0.6)],
        0.55,
    ),
    "blunder": ([
        Note(0, 0.14, note_hz("D#4"), "pulse", 0.45, sweep=0.92),
        Note(0.16, 0.14, note_hz("D4"), "pulse", 0.45, sweep=0.92),
        Note(0.32, 0.38, note_hz("C#4"), "pulse", 0.45, sweep=0.8, release=0.8),
        Note(0, 0.7, note_hz("C#2"), "tri", 0.5, release=0.5),
    ], 0.5),
    # Accuracy letter moves: up / down, one step, two, three or more.
    "grade_up_1": (seq(["E5", "A5"], 0.05, "pulse25", 0.35, hold=1.3), 0.38),
    "grade_up_2": (
        seq(["E5", "A5", "C#6"], 0.05, "pulse25", 0.38, hold=1.3)
        + [Note(0, 0.22, note_hz("A3"), "tri", 0.4, release=0.6)],
        0.45,
    ),
    "grade_up_3": (
        [Note(0, 0.18, 400, "noise", 0.18, sweep=6.0, release=0.6)]
        + seq(["A4", "C#5", "E5", "A5", "C#6", "E6"], 0.04, "pulse25", 0.38, hold=1.3)
        + [Note(0.24, 0.32, note_hz("A6"), "pulse12", 0.3, release=0.9),
           Note(0, 0.56, note_hz("A2"), "tri", 0.5, release=0.5)],
        0.55,
    ),
    "grade_down_1": (seq(["A4", "E4"], 0.07, "pulse25", 0.3, hold=1.2), 0.32),
    "grade_down_2": (
        [Note(0, 0.08, note_hz("A4"), "pulse", 0.35),
         Note(0.09, 0.08, note_hz("F4"), "pulse", 0.35),
         Note(0.18, 0.2, note_hz("D4"), "pulse", 0.35, sweep=0.94, release=0.8),
         Note(0, 0.38, note_hz("D2"), "tri", 0.45, release=0.5)],
        0.45,
    ),
    "grade_down_3": (
        [Note(0, 0.12, 700, "noise", 0.45, sweep=0.2, release=0.7),
         Note(0, 0.09, note_hz("A4"), "pulse", 0.4),
         Note(0.1, 0.09, note_hz("F4"), "pulse", 0.4),
         Note(0.2, 0.09, note_hz("D4"), "pulse", 0.4),
         Note(0.3, 0.4, note_hz("A3"), "pulse", 0.4, sweep=0.75, release=0.85),
         Note(0, 0.75, note_hz("D2"), "tri", 0.55, sweep=0.8, release=0.5)],
        0.55,
    ),
    "objective": (
        seq(["A5", "E6"], 0.06, "pulse25", 0.4, hold=1.2)
        + [Note(0.12, 0.18, note_hz("A6"), "pulse12", 0.3, release=0.9)],
        0.45,
    ),
}


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for name, spec in SOUNDS.items():
        notes, gain = spec[0], spec[1]
        samples = render(notes)
        if len(spec) > 2:
            samples = lowpass(samples, spec[2])
        write(name, samples, gain)


if __name__ == "__main__":
    main()
