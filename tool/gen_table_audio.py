#!/usr/bin/env python3
"""Original WAV beds + SFX for Lamp Table. No borrowed samples.

Physical dice (pour/settle/hold) are noise transients + damped wood,
not pitches. Jazz beds are additive Rhodes/bass/brush, not MIDI squares.

Fires (see lib/audio/table_audio.dart):
  music/after_midnight.wav  album 0 loop
  music/sunday_gin.wav      album 1 loop
  music/kitchen_radio.wav   album 2 loop
  music/low_light.wav       album 3 loop
  sfx/pour_1..4             cup pour onto wood/felt
  sfx/settle_1..4           last clicks as cubes stop
  sfx/hold_1..4             tap a die to hold
  sfx/bank_1..4             quiet pad .. late-race bank
  sfx/hot_1..4              hot dice (hotter than a quiet bank)
  sfx/farkle_1..4           consecutive Farkles, heavier
  sfx/six_die_1..2          rare six-die sting
  sfx/hand_1..3             Hand to
  sfx/win_1..3              pad closed
  sfx/card_1..4             cardstock onto walnut (discard)
  sfx/chip_1..4             bone/bakelite chip into a square
  sfx/lift_1..3             one-eyed chip off felt
  sfx/lock_1..3             a run locks
  sfx/dead_1..3             dead-card trade
"""

from __future__ import annotations

import math
import os
import struct
import wave

SR = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio")


class Rng:
    def __init__(self, seed: int) -> None:
        self.x = seed & 0x7FFFFFFF

    def unit(self) -> float:
        self.x = (self.x * 1103515245 + 12345) & 0x7FFFFFFF
        return self.x / 0x7FFFFFFF

    def signed(self) -> float:
        return self.unit() * 2 - 1

    def between(self, a: float, b: float) -> float:
        return a + (b - a) * self.unit()


def write_wav(path: str, samples: list[float]) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    peak = max(0.001, max(abs(v) for v in samples))
    gain = 0.92 / peak if peak > 0.92 else 1.0
    raw = bytearray()
    for s in samples:
        v = max(-1.0, min(1.0, s * gain))
        raw += struct.pack("<h", int(v * 32767))
    with wave.open(path, "w") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(SR)
        f.writeframes(bytes(raw))


def env(i: int, n: int, a=0.01, r=0.08) -> float:
    at = int(SR * a)
    rt = int(SR * r)
    if i < at:
        return i / max(1, at)
    if i > n - rt:
        return max(0.0, (n - i) / max(1, rt))
    return 1.0


def mix(*parts: list[float]) -> list[float]:
    n = max((len(p) for p in parts), default=0)
    out = [0.0] * n
    for p in parts:
        for i, v in enumerate(p):
            out[i] += v
    return out


def overlay(base: list[float], extra: list[float], at: int) -> None:
    for i, v in enumerate(extra):
        j = at + i
        if 0 <= j < len(base):
            base[j] += v


def lp(seq: list[float], alpha: float) -> list[float]:
    y = 0.0
    out = []
    for s in seq:
        y += alpha * (s - y)
        out.append(y)
    return out


def hp(seq: list[float], alpha: float) -> list[float]:
    y = 0.0
    out = []
    for s in seq:
        y += alpha * (s - y)
        out.append(s - y)
    return out


def delay(seq: list[float], samples: int, gain: float) -> list[float]:
    out = list(seq)
    for i, v in enumerate(seq):
        j = i + samples
        if j < len(out):
            out[j] += v * gain
    return out


def midi(n: float) -> float:
    return 440.0 * (2 ** ((n - 69) / 12))


def dice_hit(rng: Rng, wood: float, felt: float) -> list[float]:
    """One cube kissing wood, then a felt thud. Not a beep."""
    n = int(SR * 0.11)
    click = []
    for i in range(n):
        t = i / SR
        click.append(rng.signed() * math.exp(-t * 900) * 0.95)
    click = hp(click, 0.72)
    thunk = []
    for i in range(n):
        t = i / SR
        w = math.exp(-t * (28 + felt * 18))
        thunk.append(
            math.sin(2 * math.pi * wood * t) * 0.42 * w
            + math.sin(2 * math.pi * wood * 1.67 * t) * 0.14 * math.exp(-t * 48)
            + math.sin(2 * math.pi * wood * 2.35 * t) * 0.06 * math.exp(-t * 70)
        )
    dull = lp(
        [rng.signed() * 0.35 * math.exp(-(i / SR) * (40 + felt * 20)) for i in range(n)],
        0.22,
    )
    hit = mix(click, thunk, dull)
    # Tiny table bounce
    bounce_at = int(SR * rng.between(0.012, 0.028))
    bounce = [v * 0.28 for v in hit[: int(SR * 0.04)]]
    overlay(hit, bounce, bounce_at)
    return delay(hit, int(SR * 0.006), 0.18)


def pour_wav(idx: int) -> None:
    rng = Rng(4100 + idx * 97)
    n = int(SR * 0.62)
    bed = lp([rng.signed() * 0.03 for _ in range(n)], 0.12)  # felt hiss
    count = 6 + idx
    t = 0.02
    for k in range(count):
        wood = rng.between(165, 310)
        hit = dice_hit(rng, wood, felt=rng.between(0.2, 0.8))
        overlay(bed, [v * (0.85 - k * 0.04) for v in hit], int(SR * t))
        t += rng.between(0.028, 0.07)
    write_wav(os.path.join(OUT, "sfx", f"pour_{idx}.wav"), bed)


def settle_wav(idx: int) -> None:
    rng = Rng(8800 + idx * 53)
    n = int(SR * 0.42)
    bed = [0.0] * n
    t = 0.01
    for k in range(3 + idx % 2):
        hit = dice_hit(rng, rng.between(140, 240), felt=0.7)
        overlay(bed, [v * (0.55 - k * 0.12) for v in hit], int(SR * t))
        t += rng.between(0.06, 0.12)
    write_wav(os.path.join(OUT, "sfx", f"settle_{idx}.wav"), bed)


def hold_wav(idx: int) -> None:
    rng = Rng(1200 + idx * 19)
    hit = dice_hit(rng, 210 + idx * 18, felt=0.35)
    # Fingernail / ivory tap — shorter, drier
    n = int(SR * 0.08)
    tap = hp([rng.signed() * math.exp(-(i / SR) * 1200) * 0.4 for i in range(n)], 0.8)
    write_wav(os.path.join(OUT, "sfx", f"hold_{idx}.wav"), mix(hit[:n], tap))


def rhodes(freq: float, n: int, vol: float, trem: float = 4.8) -> list[float]:
    out = []
    for i in range(n):
        t = i / SR
        e = env(i, n, 0.014, 0.5) * math.exp(-t * 1.15)
        tremolo = 0.88 + 0.12 * math.sin(2 * math.pi * trem * t)
        s = (
            math.sin(2 * math.pi * freq * t)
            + 0.32 * math.sin(2 * math.pi * freq * 2.004 * t) * math.exp(-t * 2.6)
            + 0.12 * math.sin(2 * math.pi * freq * 3.01 * t) * math.exp(-t * 5.5)
            + 0.05 * math.sin(2 * math.pi * freq * 5.04 * t) * math.exp(-t * 11)
        )
        hammer = rng_one(i) * 0.04 * math.exp(-t * 80) if t < 0.008 else 0.0
        out.append((s + hammer) * vol * e * tremolo)
    return out


def rng_one(i: int) -> float:
    x = (i * 1103515245 + 12345) & 0x7FFFFFFF
    return (x / 0x7FFFFFFF) * 2 - 1


def upright_bass(freq: float, n: int, vol: float) -> list[float]:
    out = []
    for i in range(n):
        t = i / SR
        e = env(i, n, 0.008, 0.22) * math.exp(-t * 3.4)
        s = (
            math.sin(2 * math.pi * freq * t)
            + 0.22 * math.sin(2 * math.pi * freq * 2 * t) * math.exp(-t * 8)
            + 0.08 * math.sin(2 * math.pi * freq * 3 * t) * math.exp(-t * 14)
        )
        out.append(s * vol * e)
    return out


def brush(n: int, vol: float, seed: int) -> list[float]:
    rng = Rng(seed)
    raw = [rng.signed() * vol for _ in range(n)]
    return lp(raw, 0.09)


def jazz_bed(name: str, seed: int, seconds: float = 20.0) -> None:
    n = int(SR * seconds)
    rng = Rng(200 + seed * 17)
    bed = [rng.signed() * 0.008 for _ in range(n)]  # room
    bed = lp(bed, 0.04)
    # Sparse lounge voicings — space, not a MIDI cocktail loop.
    roots = [
        [36, 36, 41, 43, 38, 36, 34, 36],
        [38, 41, 38, 36, 33, 38, 41, 38],
        [41, 43, 45, 43, 41, 38, 36, 41],
        [33, 36, 38, 36, 31, 33, 34, 36],
    ][seed % 4]
    voicings = [
        [63, 67, 70],
        [65, 69, 72],
        [62, 65, 69],
        [60, 65, 69],
        [67, 70, 74],
    ]
    beat = int(SR * 0.52)
    for b, root in enumerate(roots * 6):
        start = (b * beat) % n
        overlay(bed, upright_bass(midi(root), int(SR * 0.46), 0.22), start)
        overlay(
            bed,
            brush(int(SR * 0.05), 0.045 + 0.01 * (seed % 3), seed + b),
            start,
        )
        if b % 2 == 0:
            ch = voicings[(b // 2 + seed) % len(voicings)]
            for k, m in enumerate(ch):
                overlay(
                    bed,
                    rhodes(midi(m), int(SR * 1.15), 0.055, trem=4.2 + seed * 0.3),
                    start + k * 90,
                )
        if b % 8 == 5:
            overlay(
                bed,
                rhodes(midi(root + 24), int(SR * 0.35), 0.04, trem=5.5),
                start + int(SR * 0.12),
            )
    # Slow breathe already in Rhodes tremolo; light tape wobble
    for i in range(n):
        bed[i] *= 0.92 + 0.08 * math.sin(2 * math.pi * i / (SR * 7.5))
    write_wav(os.path.join(OUT, "music", f"{name}.wav"), delay(bed, int(SR * 0.018), 0.12))


def muted_fall(freq: float, n: int, vol: float, extra_sad: float) -> list[float]:
    out = []
    slide = freq * (1 - 0.08 * extra_sad)
    for i in range(n):
        t = i / SR
        f = freq + (slide - freq) * min(1.0, t / 0.22)
        e = env(i, n, 0.01, 0.22 + 0.1 * extra_sad) * math.exp(-t * (2.2 - extra_sad * 0.4))
        s = math.sin(2 * math.pi * f * t) * 0.7 + math.sin(2 * math.pi * f * 1.5 * t) * 0.18 * math.exp(
            -t * 6
        )
        out.append(s * vol * e)
    rng = Rng(int(freq * 10))
    air = lp([rng.signed() * 0.06 * vol * math.exp(-(i / SR) * 8) for i in range(n)], 0.15)
    return mix(out, air)


def bank_sting(idx: int) -> None:
    # idx 1 quiet wood + soft chord; 4 late-race punch.
    heat = (idx - 1) / 3
    n = int(SR * (0.28 + heat * 0.18))
    root = midi(55 + idx)  # warm G-ish cluster, not a fanfare
    body = mix(
        rhodes(root, n, 0.1 + heat * 0.05),
        rhodes(root * 1.25, n, 0.06 + heat * 0.04, trem=5.1),
        rhodes(root * 1.5, int(n * 0.8), 0.04 + heat * 0.04, trem=4.4),
    )
    rng = Rng(300 + idx)
    knock = dice_hit(rng, 190, 0.4)
    knock = [v * (0.25 + heat * 0.2) for v in knock]
    write_wav(os.path.join(OUT, "sfx", f"bank_{idx}.wav"), mix(body, knock))


def hot_sting(idx: int) -> None:
    heat = (idx - 1) / 3
    n = int(SR * (0.32 + heat * 0.2))
    root = midi(67 + idx)
    body = mix(
        rhodes(root, n, 0.12 + heat * 0.06, trem=6.2),
        rhodes(root * 5 / 4, n, 0.08 + heat * 0.05, trem=5.4),
        rhodes(root * 3 / 2, int(n * 0.9), 0.07 + heat * 0.05, trem=4.8),
    )
    rng = Rng(900 + idx)
    rattles = [0.0] * n
    t = 0.0
    for _ in range(3 + idx):
        overlay(rattles, [v * (0.35 + heat * 0.2) for v in dice_hit(rng, 260, 0.2)], int(SR * t))
        t += 0.04
    write_wav(os.path.join(OUT, "sfx", f"hot_{idx}.wav"), mix(body, rattles))


def farkle_sting(idx: int) -> None:
    sad = (idx - 1) / 3  # 0 .. 1
    n = int(SR * (0.38 + sad * 0.28))
    f = 148 - sad * 42
    body = muted_fall(f, n, 0.22 + sad * 0.08, sad)
    rng = Rng(70 + idx)
    drop = dice_hit(rng, 120 - sad * 20, 0.9)
    write_wav(os.path.join(OUT, "sfx", f"farkle_{idx}.wav"), mix(body, [v * 0.35 for v in drop]))


def six_die_sting(idx: int) -> None:
    n = int(SR * 0.85)
    rng = Rng(44 + idx * 9)
    bed = muted_fall(62 + idx * 4, n, 0.28, 0.85)
    rattles = [0.0] * n
    t = 0.02
    for k in range(8):
        overlay(
            rattles,
            [v * (0.55 - k * 0.04) for v in dice_hit(rng, rng.between(90, 160), 0.85)],
            int(SR * t),
        )
        t += rng.between(0.04, 0.09)
    shimmer = rhodes(midi(70 + idx), int(SR * 0.4), 0.06, trem=7)
    write_wav(os.path.join(OUT, "sfx", f"six_die_{idx}.wav"), mix(bed, rattles, shimmer))


def hand_wav(idx: int) -> None:
    rng = Rng(55 + idx)
    n = int(SR * 0.22)
    wood = mix(
        dice_hit(rng, 150 + idx * 12, 0.5),
        lp([rng.signed() * 0.08 * math.exp(-(i / SR) * 12) for i in range(n)], 0.2),
    )
    write_wav(os.path.join(OUT, "sfx", f"hand_{idx}.wav"), wood)


def card_hit(rng: Rng) -> list[float]:
    """Cardstock slap on walnut — paper rustle, then a dry tap. Not a beep."""
    n = int(SR * 0.14)
    rustle = hp(
        [rng.signed() * 0.55 * math.exp(-(i / SR) * 70) for i in range(n)],
        0.55,
    )
    slap_n = int(SR * 0.035)
    slap = []
    wood = rng.between(220, 340)
    for i in range(slap_n):
        t = i / SR
        slap.append(
            rng.signed() * math.exp(-t * 1400) * 0.7
            + math.sin(2 * math.pi * wood * t) * 0.18 * math.exp(-t * 90)
        )
    slap = hp(slap, 0.68)
    out = rustle[:]
    overlay(out, slap, int(SR * rng.between(0.012, 0.028)))
    return delay(lp(out, 0.18), int(SR * 0.004), 0.12)


def chip_sit(rng: Rng) -> list[float]:
    """Bone/bakelite chip dropping into a square — denser than a die."""
    n = int(SR * 0.16)
    well = rng.between(280, 420)
    body = []
    for i in range(n):
        t = i / SR
        w = math.exp(-t * 38)
        body.append(
            math.sin(2 * math.pi * well * t) * 0.55 * w
            + math.sin(2 * math.pi * well * 1.53 * t) * 0.18 * math.exp(-t * 55)
            + math.sin(2 * math.pi * well * 2.1 * t) * 0.07 * math.exp(-t * 80)
        )
    click = hp(
        [rng.signed() * math.exp(-(i / SR) * 1100) * 0.85 for i in range(int(SR * 0.04))],
        0.75,
    )
    felt = lp(
        [rng.signed() * 0.28 * math.exp(-(i / SR) * 32) for i in range(n)],
        0.2,
    )
    hit = mix(body, felt)
    overlay(hit, click, 0)
    bounce = [v * 0.22 for v in hit[: int(SR * 0.03)]]
    overlay(hit, bounce, int(SR * rng.between(0.018, 0.032)))
    return delay(hit, int(SR * 0.005), 0.16)


def chip_lift(rng: Rng) -> list[float]:
    """Chip peeled off felt — scrape then a light click."""
    n = int(SR * 0.15)
    scrape = hp(
        [rng.signed() * 0.4 * math.exp(-(i / SR) * 28) for i in range(n)],
        0.42,
    )
    scrape = lp(scrape, 0.16)
    tick = hp(
        [rng.signed() * math.exp(-(i / SR) * 900) * 0.5 for i in range(int(SR * 0.03))],
        0.7,
    )
    out = scrape[:]
    overlay(out, tick, int(SR * rng.between(0.04, 0.07)))
    return out


def card_wav(idx: int) -> None:
    rng = Rng(2100 + idx * 41)
    write_wav(os.path.join(OUT, "sfx", f"card_{idx}.wav"), card_hit(rng))


def chip_wav(idx: int) -> None:
    rng = Rng(3300 + idx * 37)
    write_wav(os.path.join(OUT, "sfx", f"chip_{idx}.wav"), chip_sit(rng))


def lift_wav(idx: int) -> None:
    rng = Rng(5100 + idx * 23)
    write_wav(os.path.join(OUT, "sfx", f"lift_{idx}.wav"), chip_lift(rng))


def lock_wav(idx: int) -> None:
    """A finished line: chips seat, then a short brass pin. Not a fanfare."""
    rng = Rng(6400 + idx * 29)
    n = int(SR * 0.38)
    bed = [0.0] * n
    t = 0.01
    for k in range(3 + idx % 2):
        overlay(bed, [v * (0.7 - k * 0.12) for v in chip_sit(rng)], int(SR * t))
        t += rng.between(0.035, 0.055)
    pin_n = int(SR * 0.16)
    brass = rng.between(480, 620)
    pin = []
    for i in range(pin_n):
        tt = i / SR
        pin.append(
            math.sin(2 * math.pi * brass * tt) * 0.12 * math.exp(-tt * 14)
            + math.sin(2 * math.pi * brass * 2.02 * tt) * 0.04 * math.exp(-tt * 22)
        )
    overlay(bed, pin, int(SR * (t + 0.02)))
    write_wav(os.path.join(OUT, "sfx", f"lock_{idx}.wav"), bed)


def dead_wav(idx: int) -> None:
    """Dead card leaves the hand — slide, then a quiet discard tap."""
    rng = Rng(7700 + idx * 17)
    n = int(SR * 0.2)
    slide = lp(
        [rng.signed() * 0.22 * math.exp(-(i / SR) * 16) for i in range(n)],
        0.14,
    )
    tap = card_hit(rng)
    out = slide[:]
    overlay(out, [v * 0.7 for v in tap], int(SR * 0.06))
    write_wav(os.path.join(OUT, "sfx", f"dead_{idx}.wav"), out)


def run_table_sfx() -> None:
    for i in range(1, 5):
        card_wav(i)
        chip_wav(i)
    for i in range(1, 4):
        lift_wav(i)
        lock_wav(i)
        dead_wav(i)
    print("wrote run table sfx", os.path.abspath(OUT))


def win_wav(idx: int) -> None:
    n = int(SR * 0.85)
    root = midi(60 + idx * 2)
    chord = mix(
        rhodes(root, n, 0.1, trem=4.0),
        rhodes(root * 5 / 4, n, 0.07, trem=4.5),
        rhodes(root * 3 / 2, n, 0.07, trem=3.8),
        rhodes(root * 2, int(n * 0.7), 0.05, trem=5.0),
    )
    write_wav(os.path.join(OUT, "sfx", f"win_{idx}.wav"), chord)


def main() -> None:
    jazz_bed("after_midnight", 0)
    jazz_bed("sunday_gin", 1)
    jazz_bed("kitchen_radio", 2)
    jazz_bed("low_light", 3)
    for i in range(1, 5):
        pour_wav(i)
        settle_wav(i)
        hold_wav(i)
        bank_sting(i)
        hot_sting(i)
        farkle_sting(i)
    for i in range(1, 3):
        six_die_sting(i)
    for i in range(1, 4):
        hand_wav(i)
        win_wav(i)
    run_table_sfx()
    print("wrote", os.path.abspath(OUT))


if __name__ == "__main__":
    import sys

    if len(sys.argv) > 1 and sys.argv[1] == "run":
        run_table_sfx()
    else:
        main()
