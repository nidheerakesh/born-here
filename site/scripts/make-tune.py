"""Writes the page's own tune: plucked strings, a soft keyboard, a bass and a little percussion.
python3 scripts/make-tune.py out.wav   (64 seconds, 90 beats a minute, 24 bars)"""
import sys
import wave
import numpy as np

RATE, BEAT = 44100, 60 / 90
LENGTH = int(RATE * 66)
rng = np.random.default_rng(4)
left, right = np.zeros(LENGTH), np.zeros(LENGTH)


def hz(n):
    return 440 * 2 ** ((n - 69) / 12)


def put(at, sound, loud, pan=0.0):
    i = int(at * RATE)
    if i >= LENGTH:
        return
    s = sound[: LENGTH - i] * loud
    left[i : i + len(s)] += s * np.sqrt((1 - pan) / 2)
    right[i : i + len(s)] += s * np.sqrt((1 + pan) / 2)


def pluck(n, sec=2.2, soft=0.5):
    f, size = hz(n), int(RATE * sec)
    period = RATE / f
    p = int(period - 0.5)
    frac = period - 0.5 - p
    buf = rng.uniform(-1, 1, p + 1)
    for _ in range(int(2 + soft * 5)):
        buf = 0.5 * (buf + np.roll(buf, 1))
    buf -= buf.mean()
    buf /= np.abs(buf).max() + 1e-9
    out = np.zeros(size)
    out[: p + 1] = buf
    keep = 0.9965 ** (f / 220) if f > 220 else 0.9975
    # One period at a time, so numpy can do the work.
    i = p + 1
    while i < size:
        n2 = min(p - 1, size - i)
        a = out[i - p - 1 : i - p - 1 + n2]
        b = out[i - p : i - p + n2]
        c = out[max(i - p - 2, 0) : max(i - p - 2, 0) + n2]
        out[i : i + n2] = keep * ((1 - frac) * 0.5 * (a + b) + frac * 0.5 * (a + c))
        i += n2
    return out * np.minimum(1, np.linspace(sec * 12, 0, size))


def keys(n, sec=2.6):
    t = np.arange(int(RATE * sec)) / RATE
    f = hz(n)
    s = sum(a * np.sin(2 * np.pi * f * k * t) * np.exp(-t * d) for k, a, d in [(1, 1, 1.5), (2, 0.28, 2.6), (3, 0.09, 4), (4.01, 0.05, 7)])
    return s * np.minimum(1, t * 160) * np.minimum(1, (sec - t) * 6)


def pad(notes, sec):
    t = np.arange(int(RATE * sec)) / RATE
    s = sum(np.sin(2 * np.pi * hz(n) * d * t + n) + 0.25 * np.sin(4 * np.pi * hz(n) * d * t) for n in notes for d in (0.998, 1.002))
    return s * np.minimum(1, t / 0.9) * np.minimum(1, (sec - t) / 0.9) / len(notes)


def shaker(loud=1.0):
    t = np.arange(int(RATE * 0.09)) / RATE
    return np.diff(rng.uniform(-1, 1, len(t)), prepend=0) * np.exp(-t * 55) * np.minimum(1, t * 220) * loud


def knock():
    t = np.arange(int(RATE * 0.25)) / RATE
    return np.sin(2 * np.pi * (70 * t + 4 * (1 - np.exp(-t * 40)))) * np.exp(-t * 17)


C, G, Am, F, Dm, Em = (48, 52, 55, 60, 64), (43, 50, 55, 59, 62), (45, 52, 57, 60, 64), (41, 48, 53, 57, 60), (38, 50, 53, 57, 62), (40, 52, 55, 59, 64)
#        town        rosa        walk     market      cook        feed        work        people       home        night
CHORDS = [C, F, Am, Em, C, G, F, C, Am, F, F, C, G, Dm, C, G, F, C, F, G, F, G, C, C]
# melody: (bar, beat, note, beats)
TUNE = [
    (0, 0, 76, 1), (0, 1, 79, 1), (0, 2, 84, 2), (1, 0, 81, 1.5), (1, 1.5, 79, .5), (1, 2, 76, 2),
    (2, 1, 72, 1), (2, 2, 74, 1), (2, 3, 76, 1), (3, 0, 71, 3),
    (4, 0, 76, 1), (4, 1, 79, 1), (4, 2, 84, 1), (4, 3, 86, 1), (5, 0, 83, 1.5), (5, 1.5, 79, .5), (5, 2, 74, 2),
    (6, 0, 77, .5), (6, .5, 79, .5), (6, 1, 81, 1), (6, 2, 84, 1), (6, 3, 81, 1), (7, 0, 79, 2), (7, 2, 76, 2),
    (8, 0, 72, 1), (8, 1, 76, 1), (8, 2, 81, 2), (9, 0, 79, 1), (9, 1, 77, 1), (9, 2, 72, 2),
    (10, 1, 77, 1), (10, 2, 76, 1), (10, 3, 74, 1), (11, 0, 72, 1.5), (11, 1.5, 74, .5), (11, 2, 76, 2),
    (12, 0, 79, .5), (12, .5, 81, .5), (12, 1, 83, 1), (12, 2, 86, 1), (12, 3, 83, 1), (13, 0, 81, 2), (13, 2, 77, 2),
    (14, 0, 76, 1), (14, 1, 79, 1), (14, 2, 84, 2), (15, 0, 83, 1), (15, 1, 79, 1), (15, 2, 74, 2),
    (16, 0, 81, 1.5), (16, 1.5, 79, .5), (16, 2, 77, 1), (16, 3, 76, 1), (17, 0, 79, 3),
    (18, 0, 77, 1), (18, 1, 81, 1), (18, 2, 84, 2), (19, 0, 86, 1), (19, 1, 83, 1), (19, 2, 79, 2),
    (20, 0, 81, 2), (20, 2, 84, 2), (21, 0, 83, 2), (21, 2, 86, 2), (22, 0, 84, 4),
]
for bar, chord in enumerate(CHORDS):
    at = bar * 4 * BEAT
    quiet = bar in (0, 1, 2, 3, 9, 10, 11, 20, 21, 22, 23)
    put(at, pad(chord[2:], 4 * BEAT + 1.2), 0.05 if quiet else 0.04)
    put(at, pluck(chord[0] - (12 if chord[0] > 47 else 0), 3, 1), 0.34)
    if bar < 22:
        if not quiet:
            put(at + 2 * BEAT, pluck(chord[0], 2, 1), 0.2)
        for k, step in enumerate([1, 2, 3, 4, 3, 2, 3, 2]):
            late = 0.012 * rng.random() + (0.035 if k % 2 else 0)
            put(at + k * BEAT / 2 + late, pluck(chord[step] + (12 if step < 3 and k % 4 == 3 else 0)), (0.17 if k % 4 == 0 else 0.12) * (0.75 if quiet else 1), 0.35)
    if not quiet:
        for k in range(8):
            put(at + k * BEAT / 2 + (0.035 if k % 2 else 0), shaker(), 0.05 if k % 2 else 0.025, -0.4)
        for k in (0, 2.5) if bar % 2 else (0, 2):
            put(at + k * BEAT, knock(), 0.2)
for bar, beat, note, _ in TUNE:
    at = (bar * 4 + beat) * BEAT + 0.01 * rng.random()
    put(at, keys(note), 0.13, -0.15)
    if bar >= 12:
        put(at, pluck(note - 12, 1.6, 0.8), 0.07, 0.2)
for k, n in enumerate([60, 64, 67, 72, 76, 84]):
    put(23 * 4 * BEAT + k * 0.13, pluck(n, 3.5, 0.8), 0.15, 0.1 * k - 0.2)

# A small room, then an even level.
for side, times in ((left, (0.031, 0.047, 0.083, 0.127)), (right, (0.037, 0.053, 0.089, 0.139))):
    dry = side.copy()
    for i, t in enumerate(times):
        d = int(t * RATE)
        side[d:] += dry[:-d] * 0.2 * 0.75**i
both = np.stack([left, right], 1)
both = np.tanh(both / np.abs(both).max() * 1.5) * 0.8
fade = np.minimum(1, np.minimum(np.arange(LENGTH) / (0.05 * RATE), (LENGTH - np.arange(LENGTH)) / (2.0 * RATE)))
both *= fade[:, None]
with wave.open(sys.argv[1], "wb") as w:
    w.setnchannels(2); w.setsampwidth(2); w.setframerate(RATE)
    w.writeframes((both * 32767).astype("<i2").tobytes())
