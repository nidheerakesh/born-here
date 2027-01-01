"""Every sound of the kitchen, made from noise and tones here. No recordings. 22 kHz, one channel, small files.
Loops end where they begin. The game turns them up and down by what the cooking does.

Run:  python3 art/blender/kitchen/sounds.py
"""
import os
import wave

import numpy as np

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../export/kitchen")
RATE = 22050
rng = np.random.default_rng(11)


def noise(n):
    return rng.standard_normal(n)


def band(x, low, high, soft=0.25):
    """Keeps what lies between two pitches, with soft edges. Works round the end, so loops stay whole."""
    f = np.fft.rfftfreq(len(x), 1 / RATE) + 1e-6
    up = 1 / (1 + np.exp(-(np.log2(f / low)) / soft))
    down = 1 / (1 + np.exp((np.log2(f / high)) / soft))
    return np.fft.irfft(np.fft.rfft(x) * up * down, len(x))


def level(x, peak):
    return x / np.abs(x).max() * peak


def put(x, at, piece):
    """Adds a short sound, going round the end of the loop."""
    i = (int(at) + np.arange(len(piece))) % len(x)
    x[i] += piece


def fade(n, start, end):
    t = np.arange(n) / RATE
    return np.minimum(t / start, 1) * np.exp(-t / end)


def bubble(pitch, long, rise=0.5):
    n = int(long * 6 * RATE)
    t = np.arange(n) / RATE
    f = pitch * (1 + rise * t / long)
    return np.sin(2 * np.pi * np.cumsum(f) / RATE) * fade(n, 0.002, long)


def slow(n, times, deep):
    """A slow waver that fits the loop."""
    t = np.arange(n) / n
    return 1 + deep * sum(np.sin(2 * np.pi * (k * t + rng.random())) for k in times) / len(times)


def sizzle():
    n = int(3.0 * RATE)
    x = level(band(noise(n), 2600, 9500), 0.20) * slow(n, (3, 5, 8, 13), 0.5)
    for _ in range(420):
        m = rng.integers(60, 500)
        put(x, rng.integers(n), band(noise(m), 1800, 10000) * fade(m, 0.0003, rng.uniform(0.0008, 0.005)) * rng.uniform(0.05, 1.0) ** 2 * 0.5)
    return level(x, 0.7)


def boil():
    n = int(4.0 * RATE)
    x = level(band(noise(n), 120, 700), 0.16) * slow(n, (5, 9, 14, 23), 0.8)
    for _ in range(260):
        put(x, rng.integers(n), bubble(rng.uniform(160, 620), rng.uniform(0.012, 0.045), rng.uniform(0.2, 1.4)) * rng.uniform(0.05, 0.34))
    return level(x, 0.7)


def plops():
    """Thick porridge: few, deep, lazy bubbles."""
    n = int(5.0 * RATE)
    x = np.zeros(n)
    for _ in range(17):
        put(x, rng.integers(n), bubble(rng.uniform(85, 190), rng.uniform(0.03, 0.06), rng.uniform(0.8, 2.0)) * rng.uniform(0.3, 1.0))
    return level(x + level(band(noise(n), 80, 300), 0.03), 0.7)


def pour():
    n = int(2.5 * RATE)
    x = level(band(noise(n), 700, 4200), 0.13) * slow(n, (7, 12, 19), 0.5)
    for _ in range(230):
        put(x, rng.integers(n), bubble(rng.uniform(500, 1900), rng.uniform(0.004, 0.016), rng.uniform(0.2, 0.9)) * rng.uniform(0.03, 0.22))
    return level(x, 0.6)


def tap():
    n = int(2.5 * RATE)
    x = band(noise(n), 900, 7000) * slow(n, (9, 17), 0.15) + 0.6 * band(noise(n), 250, 900)
    return level(x, 0.5)


def flame():
    n = int(3.0 * RATE)
    return level(band(noise(n), 60, 420) * slow(n, (4, 7, 11, 17), 0.5) + 0.12 * band(noise(n), 1500, 5000), 0.4)


def grains():
    """Rice falling out of the bag."""
    n = int(2.0 * RATE)
    x = np.zeros(n)
    for _ in range(1500):
        m = rng.integers(40, 160)
        put(x, rng.integers(n), band(noise(m), 2500, 9000) * fade(m, 0.0002, 0.0012) * rng.uniform(0.1, 1.0))
    return level(x, 0.5)


def stir():
    n = int(1.6 * RATE)
    return level(band(noise(n), 500, 2600) * slow(n, (2, 5, 9), 0.9) + 0.5 * band(noise(n), 180, 420) * slow(n, (3, 7), 0.9), 0.45)


def struck(tones, long, hit, n_s, click=0.4):
    """Something hard that was hit: a few tones that die away, and the tap itself."""
    n = int(n_s * RATE)
    t = np.arange(n) / RATE
    x = sum(a * np.sin(2 * np.pi * f * t + i) * np.exp(-t / (long / (1 + 0.5 * i))) for i, (f, a) in enumerate(tones))
    x = x + click * band(noise(n), *hit) / 0.6 * np.exp(-t / 0.004)
    return x * np.minimum(t / 0.0006, 1) * np.minimum((n - np.arange(n)) / 400, 1)


def chop():
    return level(struck([(210, 1), (390, 0.6), (820, 0.3)], 0.035, (900, 6000), 0.22, 0.9), 0.8)


def knock():
    return level(struck([(165, 1), (298, 0.5), (640, 0.25)], 0.045, (300, 2500), 0.25, 0.5), 0.7)


def clink():
    return level(struck([(1130, 1), (2710, 0.55), (4260, 0.3), (6100, 0.15)], 0.11, (2000, 8000), 0.5, 0.25), 0.55)


def clang():
    return level(struck([(410, 1), (985, 0.7), (1720, 0.45), (2950, 0.3)], 0.16, (600, 5000), 0.6, 0.5), 0.6)


def crack():
    n = int(0.3 * RATE)
    x = np.zeros(n)
    for at, much in ((0, 1.0), (0.012, 0.5), (0.05, 0.8), (0.062, 0.55), (0.075, 0.35), (0.10, 0.4)):
        m = 260
        put(x, at * RATE, band(noise(m), 1500, 8000) * fade(m, 0.0002, 0.002) * much)
    put(x, 0.12 * RATE, bubble(240, 0.022, 0.8)[:int(0.15 * RATE)] * 0.35)
    return level(x, 0.75)


def drop():
    n = int(0.22 * RATE)
    x = np.zeros(n)
    b = bubble(330, 0.018, 1.6)
    put(x, 0.012 * RATE, b[: n - 300])
    m = 500
    put(x, 0, band(noise(m), 600, 4000) * fade(m, 0.0005, 0.005) * 0.6)
    return level(x, 0.7)


def thud():
    return level(struck([(120, 1), (205, 0.4)], 0.03, (150, 1200), 0.18, 0.7), 0.6)


def light():
    """The gas catches."""
    n = int(0.6 * RATE)
    t = np.arange(n) / RATE
    x = band(noise(n), 90, 900) * np.minimum(t / 0.03, 1) * np.exp(-t / 0.14)
    for at in (0.0, 0.055):
        put(x, at * RATE, band(noise(120), 2500, 9000) * fade(120, 0.0002, 0.001) * 0.7)
    return level(x * np.minimum((n - np.arange(n)) / 800, 1), 0.7)


LOOPS = (sizzle, boil, plops, pour, tap, flame, grains, stir)
HITS = (chop, knock, clink, clang, crack, drop, thud, light)


def main():
    total = 0
    for make in LOOPS + HITS:
        path = os.path.join(OUT, make.__name__ + ".wav")
        with wave.open(path, "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(RATE)
            w.writeframes((np.clip(make(), -1, 1) * 32000).astype("<i2").tobytes())
        total += os.path.getsize(path)
    print(len(LOOPS + HITS), "sounds,", total // 1024, "kB")


main()
