"""Noise and image helpers. Every array wraps at its edges, so every texture tiles."""
import numpy as np


def rng(seed):
    return np.random.default_rng(seed)


def _freq(h, w):
    return np.fft.fftfreq(h)[:, None] * h, np.fft.rfftfreq(w)[None, :] * w


def cloud(n, seed, lo, hi, slope=1.0, stretch=(1.0, 1.0), h=None):
    """Smooth noise from `lo` to `hi` waves per tile, scaled to mean 0, deviation 1."""
    h = h or n
    fy, fx = _freq(h, n)
    f = np.hypot(fx * stretch[0], fy * stretch[1])
    amp = np.where((f >= lo) & (f <= hi), 1.0 / np.maximum(f, 1e-6) ** slope, 0.0)
    white = np.fft.rfft2(rng(seed).standard_normal((h, n)))
    a = np.fft.irfft2(white * amp, s=(h, n))
    return (a - a.mean()) / (a.std() + 1e-12)


def blur(a, px, py=None):
    h, w = a.shape[:2]
    fy, fx = _freq(h, w)
    k = np.exp(-2 * np.pi ** 2 * ((fx * px / w) ** 2 + (fy * (px if py is None else py) / h) ** 2))
    if a.ndim == 3:
        return np.stack([np.fft.irfft2(np.fft.rfft2(a[..., i]) * k, s=(h, w)) for i in range(a.shape[2])], -1)
    return np.fft.irfft2(np.fft.rfft2(a) * k, s=(h, w))


def cells(n, count, seed, jitter=0.9, warp=None, stretch=1.0):
    """Wrapping Voronoi on a jittered count x count grid. Returns F1, F2 (in cells) and the id of the nearest."""
    r = rng(seed)
    pts = r.random((count, count, 2)) * jitter + (1 - jitter) / 2
    y, x = np.mgrid[0:n, 0:n] / n * count
    if warp is not None:
        x, y = x + warp[0], y + warp[1]
    cx, cy = np.floor(x).astype(int), np.floor(y).astype(int)
    f1, f2, who = np.full((n, n), 9.0), np.full((n, n), 9.0), np.zeros((n, n), int)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            gx, gy = cx + dx, cy + dy
            p = pts[gy % count, gx % count]
            d = np.hypot((gx + p[..., 0] - x) * stretch, gy + p[..., 1] - y)
            near = d < f1
            f2 = np.where(near, f1, np.minimum(f2, d))
            who = np.where(near, (gy % count) * count + gx % count, who)
            f1 = np.where(near, d, f1)
    return f1, f2, who


def smooth(lo, hi, x):
    t = np.clip((x - lo) / (hi - lo), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    t = np.asarray(t)
    if np.ndim(a) == 3 or np.ndim(b) == 3 or np.shape(a) == (3,) or np.shape(b) == (3,):
        t = t[..., None]
    return np.asarray(a) * (1 - t) + np.asarray(b) * t


def rgb(*c):
    return np.array(c, float) / 255.0


def rich(c, k=0.30, lift=0.94):
    """Cleaner, warmer paint: pushes a colour (0-1) away from grey, more where it is only a little coloured."""
    c = np.asarray(c, float)
    top, low = c.max(-1, keepdims=True), c.min(-1, keepdims=True)
    s = (top - low) / np.maximum(top, 1e-6)
    t = s + k * s * (1 - s) * np.clip(s / 0.12, 0, 1)
    return np.clip((top - (top - c) * t / np.maximum(s, 1e-6)) / np.maximum(top, 1e-6) * top ** lift, 0, 1)


def ramp(t, stops):
    """Colour from a value: stops = [(position, rgb), ...]."""
    xs = [s[0] for s in stops]
    return np.stack([np.interp(t, xs, [s[1][i] for s in stops]) for i in range(3)], -1)


def normal(height, strength):
    """Tangent normal map (Y up) from a height in metres; strength = pixels per metre."""
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * 0.5 * strength
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * 0.5 * strength
    v = np.stack([-dx, dy, np.ones_like(dx)], -1)
    return v / np.linalg.norm(v, axis=-1, keepdims=True) * 0.5 + 0.5


def hollow(height, depth, px=(3, 10, 28)):
    """Occlusion: how far a point lies below its surroundings, at several widths."""
    a = sum(np.clip((blur(height, p) - height) / depth, 0, 1) for p in px) / len(px)
    return np.clip(1 - 1.3 * a, 0.15, 1)


def stamp(canvas, colour, x, y, rx, ry, turn, soft=0.15):
    """Paints a soft ellipse, wrapping round the edges. Canvas is an RGBA or single float image."""
    n = canvas.shape[0]
    r = int(max(rx, ry) * 1.2) + 2
    yy, xx = np.mgrid[-r:r + 1, -r:r + 1]
    c, s = np.cos(turn), np.sin(turn)
    d = np.hypot((xx * c + yy * s) / rx, (-xx * s + yy * c) / ry)
    a = smooth(1 + soft, 1 - soft, d)
    iy, ix = (yy + int(y)) % n, (xx + int(x)) % canvas.shape[1]
    if canvas.ndim == 3:
        canvas[iy, ix] = mix(canvas[iy, ix], np.asarray(colour), a)
    else:
        canvas[iy, ix] = np.maximum(canvas[iy, ix], a * colour)
