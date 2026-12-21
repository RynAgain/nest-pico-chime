"""Synthesize the bundled chime sounds into firmware/sounds/. Standard library only."""

import array
import math
import sys
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "firmware"))
import chime_logic as logic

RATE = logic.SAMPLE_RATE

NOTE = {"G4": 392.00, "C5": 523.25, "D5": 587.33, "E5": 659.25, "G5": 783.99, "C6": 1046.50, "E6": 1318.51}

# (frequency ratio, relative amplitude, decay per second)
BELL = [(1.0, 1.0, 1.1), (2.0, 0.55, 1.7), (2.76, 0.3, 2.6), (4.07, 0.18, 3.6), (5.4, 0.1, 5.0)]
MARIMBA = [(1.0, 1.0, 3.5), (3.93, 0.35, 9.0), (9.2, 0.08, 18.0)]

SOUNDS = {
    "dingdong.wav": (BELL, [(0.0, "E5"), (0.6, "C5")], 3.2),
    "westminster.wav": (
        BELL,
        [(0.0, "E5"), (0.45, "C5"), (0.9, "D5"), (1.35, "G4"), (2.3, "G4"), (2.75, "D5"), (3.2, "E5"), (3.65, "C5")],
        6.0,
    ),
    "modern.wav": (MARIMBA, [(0.0, "C6"), (0.14, "E6"), (0.28, "G5"), (0.42, "C6")], 2.0),
}


def render(partials, notes, seconds):
    total = int(seconds * RATE)
    mix = [0.0] * total
    attack = int(0.004 * RATE)
    for start_s, note in notes:
        base = NOTE[note]
        start = int(start_s * RATE)
        for ratio, amp, decay in partials:
            freq = base * ratio
            if freq >= RATE / 2:
                continue
            step = 2 * math.pi * freq / RATE
            fall = math.exp(-decay / RATE)
            level = amp
            for i in range(total - start):
                ramp = min(1.0, i / attack) if attack else 1.0
                mix[start + i] += level * ramp * math.sin(step * i)
                level *= fall
                if level < 1e-4:
                    break
    peak = max(abs(s) for s in mix) or 1.0
    fade = int(0.25 * RATE)
    samples = array.array("h")
    for i, value in enumerate(mix):
        tail = min(1.0, (total - i) / fade)
        samples.append(int(value / peak * 0.89 * tail * 32767))
    return samples


def write_wav(path, samples):
    with wave.open(str(path), "wb") as out:
        out.setnchannels(logic.CHANNELS)
        out.setsampwidth(logic.BITS_PER_SAMPLE // 8)
        out.setframerate(RATE)
        out.writeframes(samples.tobytes())


def main():
    out_dir = ROOT / "firmware" / "sounds"
    out_dir.mkdir(parents=True, exist_ok=True)
    for name, (partials, notes, seconds) in SOUNDS.items():
        write_wav(out_dir / name, render(partials, notes, seconds))
        print("wrote", out_dir / name)


if __name__ == "__main__":
    main()
