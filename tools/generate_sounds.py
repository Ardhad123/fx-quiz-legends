#!/usr/bin/env python3
"""Generate the FX Quiz Legends v0.2.0 sound effects.

All files are real 16-bit PCM mono WAVs at 22050 Hz, synthesised from sine
waves (with a simple exponential decay envelope). No placeholder or empty
files — each one is a genuine audible tone sequence.

Run from anywhere:
    python3 tools/generate_sounds.py
Output: app/assets/sounds/*.wav
"""
import math
import os
import struct
import wave

SAMPLE_RATE = 22050
OUT_DIR = os.path.join(
    os.path.dirname(os.path.abspath(__file__)), "..", "app", "assets", "sounds"
)


def _samples(segments):
    """segments: list of (freq_hz, duration_s, volume, decay).
    Returns a list of float samples in [-1, 1]."""
    out = []
    for freq, dur, vol, decay in segments:
        n = int(SAMPLE_RATE * dur)
        for i in range(n):
            t = i / SAMPLE_RATE
            # Exponential decay envelope so the tone fades naturally.
            env = math.exp(-decay * t) if decay else 1.0
            out.append(vol * env * math.sin(2.0 * math.pi * freq * t))
    return out


def _write(name, samples):
    os.makedirs(OUT_DIR, exist_ok=True)
    path = os.path.join(OUT_DIR, name)
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)          # mono
        wf.setsampwidth(2)          # 16-bit
        wf.setframerate(SAMPLE_RATE)
        frames = b"".join(
            struct.pack("<h", max(-32768, min(32767, int(s * 32767))))
            for s in samples
        )
        wf.writeframes(frames)
    print(f"{name}: {len(samples)} samples, "
          f"{len(samples) / SAMPLE_RATE:.2f}s -> {path}")


def main():
    # Short 880 Hz blip for button taps.
    _write("tap.wav", _samples([(880, 0.07, 0.5, 18)]))
    # Two-note chime, 660 -> 880 Hz, for a correct answer.
    _write("correct.wav", _samples([
        (660, 0.17, 0.55, 3),
        (880, 0.18, 0.55, 3),
    ]))
    # Low 160 Hz buzz for a wrong answer.
    _write("wrong.wav", _samples([(160, 0.30, 0.6, 4)]))
    # Quick 1000 Hz tick for the final countdown seconds.
    _write("tick.wav", _samples([(1000, 0.05, 0.5, 22)]))
    # C-E-G-C arpeggio (C5 E5 G5 C6) for a win.
    _write("win.wav", _samples([
        (523.25, 0.22, 0.55, 2),
        (659.25, 0.22, 0.55, 2),
        (783.99, 0.22, 0.55, 2),
        (1046.50, 0.24, 0.55, 2),
    ]))
    # Descending 400 -> 200 Hz for a loss.
    _write("lose.wav", _samples([
        (400, 0.20, 0.55, 2),
        (300, 0.20, 0.55, 2),
        (200, 0.20, 0.55, 2),
    ]))


if __name__ == "__main__":
    main()
