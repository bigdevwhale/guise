"""Synthesises the small sound effects into audio/*.wav (no samples, just numpy)."""
import wave
from pathlib import Path

import numpy as np

SR = 22050
OUT = Path(__file__).resolve().parent.parent / "audio"
rng = np.random.default_rng(3)


def t(d):
    return np.linspace(0, d, int(SR * d), endpoint=False)


def env(x, a=0.005, r=8.0):
    n = len(x)
    e = np.exp(-r * np.linspace(0, 1, n))
    k = max(1, int(SR * a))
    e[:k] *= np.linspace(0, 1, k)
    return x * e


def tone(f, d, r=8.0, harm=(1.0, 0.4, 0.2)):
    x = t(d)
    return env(sum(a * np.sin(2 * np.pi * f * (i + 1) * x) for i, a in enumerate(harm)), r=r)


def noise(d, r=10.0, lp=0.3):
    x = rng.standard_normal(int(SR * d))
    y = np.zeros_like(x)
    acc = 0.0
    for i, v in enumerate(x):
        acc += lp * (v - acc)
        y[i] = acc
    return env(y, r=r)


def mix(*parts):
    n = max(len(p) for p in parts)
    out = np.zeros(n)
    for p in parts:
        out[:len(p)] += p
    return out


def seq(parts, gap):
    out = np.zeros(int(SR * (gap * len(parts) + 0.6)))
    for i, p in enumerate(parts):
        s = int(SR * gap * i)
        out[s:s + len(p)] += p[:len(out) - s]
    return out


def save(name, x, vol=0.7):
    x = x / (np.max(np.abs(x)) + 1e-9) * vol
    OUT.mkdir(exist_ok=True)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype(np.int16).tobytes())


save("card", noise(0.09, 14, 0.55), 0.45)
save("flip", mix(noise(0.07, 12, 0.7), np.concatenate([np.zeros(int(SR * 0.06)), noise(0.08, 14, 0.5)])), 0.4)
save("hit", mix(noise(0.12, 16, 0.25), tone(110, 0.14, 14)), 0.75)
save("block", mix(tone(520, 0.12, 16, (1, 0.6, 0.5, 0.3)), noise(0.05, 20, 0.8) * 0.5), 0.45)
save("hurt", mix(tone(82, 0.25, 9), noise(0.18, 10, 0.15)), 0.8)
save("unmask", mix(seq([tone(1760, 0.2, 12), tone(2217, 0.2, 12), tone(1480, 0.3, 9)], 0.05), noise(0.25, 9, 0.9) * 0.5), 0.6)
save("die", seq([tone(294, 0.25, 7), tone(220, 0.25, 7), tone(147, 0.5, 5)], 0.11), 0.55)
save("coin", seq([tone(1568, 0.12, 12, (1, 0.5)), tone(2093, 0.3, 8, (1, 0.5))], 0.07), 0.4)
save("cour", seq([tone(660, 0.1, 10), tone(880, 0.22, 8)], 0.06), 0.4)
save("win", seq([tone(523, 0.25, 5), tone(659, 0.25, 5), tone(784, 0.25, 5), tone(1047, 0.7, 3)], 0.13), 0.5)
# a card dealt into the hand: a short soft slide; the discard shuffled into the deck: a quick riffle
save("deal", noise(0.06, 18, 0.35), 0.3)
save("shuffle", seq([noise(0.03, 20, 0.6) for _ in range(9)], 0.028), 0.35)
print("ok")
