"""Generate the regional exploration/alert pairs and the challenge score."""

from dataclasses import dataclass
from pathlib import Path
import wave

import numpy as np


RATE = 22050
OUTPUT = Path(__file__).resolve().parent.parent / "assets" / "music"


@dataclass(frozen=True)
class Score:
    tempo: int
    harmony: tuple
    motif: tuple
    lead: str
    pad: str
    percussion: str


SCORES = {
    "dam": Score(
        76, ((38, (0, 7, 15, 21)), (34, (0, 7, 14, 21)), (41, (0, 7, 16, 21)), (36, (0, 7, 14, 22))),
        (19, None, 15, 14, None, 12, 19, None), "piano", "string", "water",
    ),
    "lab": Score(
        90, ((42, (0, 7, 13, 21)), (45, (0, 7, 14, 19)), (38, (0, 6, 14, 21)), (40, (0, 7, 13, 22))),
        (18, 13, None, 24, 19, None, 13, 21), "glass", "glass_pad", "relay",
    ),
    "harbor": Score(
        99, ((37, (0, 7, 15, 22)), (33, (0, 7, 14, 21)), (40, (0, 7, 14, 21)), (35, (0, 7, 14, 21))),
        (12, None, 19, 22, None, 15, 14, 19), "brass", "string", "metal",
    ),
    "hell": Score(
        106, ((36, (0, 7, 13, 20)), (37, (0, 6, 12, 19)), (32, (0, 7, 15, 18)), (34, (0, 7, 13, 20))),
        (12, 13, None, 19, 18, None, 13, 12), "distorted", "brass", "forge",
    ),
    "heaven": Score(
        74, ((43, (0, 7, 16, 18)), (40, (0, 7, 15, 22)), (45, (0, 7, 14, 22)), (38, (0, 7, 16, 21))),
        (24, None, 21, 19, 28, None, 23, 26), "chime", "choir", "bells",
    ),
    "challenge": Score(
        146, ((38, (0, 7, 15, 20)), (34, (0, 7, 14, 21)), (36, (0, 7, 15, 20)), (37, (0, 6, 13, 18))),
        (12, 19, 15, 24, 22, 19, 13, 15), "brass", "string", "arena",
    ),
}


class Orchestra:
    def __init__(self, score: Score, bars: int, seed: int):
        self.beat = 60.0 / score.tempo
        length = round(RATE * bars * 4.0 * self.beat)
        self.audio = np.zeros((length, 2), dtype=np.float32)
        self.random = np.random.default_rng(seed)

    def _mix(self, sound, beat, gain, pan=0.0):
        pan_angle = (pan + 1.0) * np.pi / 4
        stereo = (sound * gain)[:, None] * np.array([np.cos(pan_angle), np.sin(pan_angle)])
        offset = round(beat * self.beat * RATE) % len(self.audio)
        until_wrap = min(len(stereo), len(self.audio) - offset)
        self.audio[offset:offset + until_wrap] += stereo[:until_wrap]
        if until_wrap < len(stereo):
            self.audio[:len(stereo) - until_wrap] += stereo[until_wrap:]

    def note(self, note, beat, length, gain, patch, pan=0.0):
        duration = length * self.beat
        t = np.arange(round(duration * RATE)) / RATE
        phase = (2 * np.pi * 440 * 2 ** ((note - 69) / 12)) * t
        if patch in ("string", "choir", "glass_pad", "brass"):
            phase += 0.24 * np.sin(t * 2 * np.pi * 4.4)
        tone = np.sin(phase)
        if patch == "string":
            tone += 0.30 * np.sin(phase * 2.003) + 0.16 * np.sin(phase * 3)
        elif patch == "choir":
            tone += 0.21 * np.sin(phase * 2) + 0.30 * np.sin(phase * 3.009) + 0.06 * np.sin(phase * 5)
        elif patch in ("glass", "glass_pad", "chime"):
            ratio = 2.76 if patch == "chime" else 2.13
            tone += 0.28 * np.sin(phase * ratio) + 0.18 * np.sin(phase * 4.09)
        elif patch in ("brass", "distorted"):
            tone = np.tanh(1.7 * tone + 0.33 * np.sin(2 * phase) + 0.22 * np.sin(3 * phase))
        else:
            tone += 0.30 * np.sin(2 * phase) * np.exp(-3.0 * t) + 0.11 * np.sin(4 * phase) * np.exp(-7.0 * t)
        if patch in ("string", "choir", "glass_pad"):
            attack = min(0.86, duration * 0.33)
            decay = 0.48 * duration
            envelope = np.minimum(t / attack, 1) * np.minimum((duration - t) / decay, 1)
        else:
            attack = 0.075 if patch == "brass" else 0.009
            decay = 0.85 if patch == "chime" else 0.36 if patch == "distorted" else 0.58
            envelope = np.minimum(t / attack, 1) * np.exp(-t / decay) * np.minimum((duration - t) / 0.08, 1)
        self._mix(tone * envelope, beat, gain, pan)

    def drum(self, beat, gain, patch, pan=0.0):
        t = np.arange(round(RATE * (0.45 if patch == "water" else 0.27))) / RATE
        noise = self.random.standard_normal(len(t) + 1)
        bright = np.diff(noise) * 0.26
        if patch == "kick":
            signal = np.sin(2 * np.pi * (49.0 * t + 2.15 * (1 - np.exp(-35 * t)))) * np.exp(-t * 17)
            signal += bright * np.exp(-t * 240) * 0.25
        elif patch == "water":
            soft = np.convolve(noise[:-1], np.ones(15) / 15, mode="same")
            signal = soft * np.minimum(t / 0.15, 1) * np.exp(-t * 6.0)
        else:
            pitches = {
                "metal": (181.0, 318.5, 478.0), "forge": (89.0, 155.0, 276.0),
                "snare": (138.0, 186.0, 480.0), "bells": (523.0, 660.0, 1007.0),
                "relay": (364.0, 487.0, 709.0), "hat": (510.0, 771.0, 1353.0),
            }[patch]
            impact = sum(np.sin(2 * np.pi * pitch * t) for pitch in pitches) * 0.18
            signal = (bright * (0.90 if patch in ("snare", "hat") else 0.35) + impact) * np.exp(-t * 26)
        self._mix(signal * np.minimum(t / 0.006, 1), beat, gain, pan)

    def export(self, target):
        dry = self.audio.copy()
        for delay, wet in ((0.185, 0.13), (0.36, 0.10), (0.61, 0.057)):
            self.audio += np.roll(dry[:, ::-1], round(delay * RATE), axis=0) * wet
        rms = np.sqrt(np.mean(self.audio ** 2))
        peak = np.max(np.abs(self.audio))
        self.audio *= min(0.105 / max(rms, 1e-6), 0.70 / max(peak, 1e-6))
        with wave.open(str(OUTPUT / f"{target}.wav"), "wb") as file:
            file.setparams((2, 2, RATE, 0, "NONE", "not compressed"))
            file.writeframes((self.audio * 32767).astype("<i2").tobytes())
        print(f"{target:16} {len(self.audio) / RATE:5.1f}s")


def compose(name, score, active, seed):
    challenge = name == "challenge"
    bars = 24 if challenge else 12
    band = Orchestra(score, bars, seed)
    for bar in range(bars):
        root, chord = score.harmony[(bar // 2) % len(score.harmony)]
        start = bar * 4
        section = bar // 4
        for index, interval in enumerate(chord):
            band.note(root + interval, start, 4.9, 0.040, score.pad, (index - 1.5) * 0.32)
        band.note(root - 12, start, 4.6, 0.085 if not active else 0.055, "string")
        for index, interval in enumerate(score.motif):
            if interval is None or (not active and (index + bar) % 4 == 3):
                continue
            offset = index * 0.5
            band.note(root + interval + (12 if section % 3 == 1 and index == 4 else 0),
                      start + offset, 1.8, 0.046 if index % 2 else 0.064, score.lead, (-1) ** index * 0.34)
        if challenge or active:
            lead = "distorted" if name in ("hell", "challenge") else "brass"
            bassline = (0, 0, 7, 0, 0, 12, 7, 3)
            for index, interval in enumerate(bassline):
                band.note(root - 12 + interval, start + index * 0.5, 0.48, 0.12 if challenge else 0.078, lead)
            for beat in (0, 1.5, 2, 3.5) if challenge else (0, 2):
                band.drum(start + beat, 0.25 if challenge else 0.125, "kick")
            for beat in (1, 3):
                band.drum(start + beat, 0.14 if challenge else 0.067, "snare", (-1) ** int(beat) * 0.15)
            if challenge or name in ("lab", "harbor"):
                for index in range(8):
                    band.drum(start + index * 0.5 + 0.25, 0.05 if index % 2 else 0.036, "hat", (-1) ** index * 0.46)
            if bar % 4 == 3:
                band.note(root + chord[-1] + 12, start + 2.5, 1.6, 0.082, score.lead, 0.52)
        if not challenge:
            for index, beat in enumerate((0.5, 2.75) if name in ("dam", "heaven") else (1.25, 3.5)):
                band.drum(start + beat, 0.065 if active else 0.044, score.percussion, (-1) ** (index + bar) * 0.52)
    band.export(name if not active or challenge else f"{name}_combat")


if __name__ == "__main__":
    for index, (name, score) in enumerate(SCORES.items()):
        if name == "challenge":
            compose(name, score, True, 8708)
        else:
            compose(name, score, False, 6500 + index)
            compose(name, score, True, 6500 + index)
