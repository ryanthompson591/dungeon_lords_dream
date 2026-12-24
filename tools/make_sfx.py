"""Generates the game's sound effects into assets/audio (needs numpy). Run: python3 tools/make_sfx.py"""
import os, wave
import numpy as np
R = 44100
rng = np.random.default_rng(7)
out = os.path.join(os.path.dirname(__file__), "..", "assets", "audio")

def t(d): return np.arange(int(R * d)) / R
def noise(d): return rng.uniform(-1, 1, int(R * d))
def low(x, k):
    """Moving-average low-pass; larger k is duller."""
    return np.convolve(x, np.ones(k) / k, "same")
def sweep(f0, f1, d): return np.sin(2 * np.pi * np.cumsum(np.linspace(f0, f1, int(R * d))) / R)
def dec(d, k): return np.exp(-k * t(d))
def mix(d, *parts):
    y = np.zeros(int(R * d))
    for at, x in parts:
        i = int(at * R); n = min(len(x), len(y) - i); y[i:i + n] += x[:n]
    return y
def note(f, d, k=8): return (np.sin(2*np.pi*f*t(d)) + .35*np.sin(4*np.pi*f*t(d)) + .12*np.sin(6*np.pi*f*t(d))) * dec(d, k)
def save(name, x, vol=.7):
    x = x / np.max(np.abs(x)) * vol
    n = min(200, len(x)); x[-n:] *= np.linspace(1, 0, n)
    with wave.open(os.path.join(out, name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes((x * 32767).astype("<i2").tobytes())

d = .2;  save("swing", (low(noise(d), 6) - low(noise(d), 40)) * np.sin(np.pi * t(d) / d) ** 2, .4)
d = .22; save("hit", low(noise(d), 4) * dec(d, 35) + sweep(220, 60, d) * dec(d, 18))
d = .3;  save("hurt", sweep(300, 90, d) * dec(d, 10) + low(noise(d), 10) * dec(d, 25))
d = .25; save("dodge", low(noise(d), 14) * np.sin(np.pi * t(d) / d), .35)
d = .7;  save("bones", mix(d, *[(a, note(f, .1, 45) + low(noise(.1), 3) * dec(.1, 60)) for a, f in [(0, 520), (.07, 700), (.13, 430), (.22, 610), (.33, 380), (.46, 500)]]), .6)
d = .35; save("coin", mix(d, (0, note(1319, .3, 14)), (.07, note(1976, .28, 12))), .4)
d = .9;  save("chest", mix(d, (0, sweep(110, 170, .35) * low(noise(.35), 30) * 6), (.3, note(784, .5, 6)), (.4, note(988, .5, 6)), (.5, note(1319, .4, 6))), .55)
d = .16; save("place", sweep(180, 90, d) * dec(d, 22) + low(noise(d), 8) * dec(d, 40), .6)
d = .2;  save("deny", np.sign(sweep(150, 110, d)) * dec(d, 10), .2)
d = .25; save("hammer", note(330, d, 25) + low(noise(d), 3) * dec(d, 60), .6)
d = .3;  save("alert", sweep(200, 420, d) * np.sin(np.pi * t(d) / d), .3)
d = 1.6; save("dream", mix(d, *[(i * .16, note(f, 1.0, 3)) for i, f in enumerate([330, 392, 494, 659, 784])]), .4)
d = 1.6; save("death", mix(d, *[(i * .25, note(f, .9, 4)) for i, f in enumerate([330, 294, 247, 165])]), .5)
d = 1.6; save("fanfare", mix(d, *[(a, note(f, 1.0, 4)) for a, f in [(0, 392), (.14, 523), (.28, 659), (.42, 784), (.42, 523)]]), .5)
