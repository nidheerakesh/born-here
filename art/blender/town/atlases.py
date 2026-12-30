"""Sheets shared by many small models: leaves, small plants, food skins, pictures and patterns."""
import numpy as np
from noise import blur, cells, cloud, hollow, mix, ramp, rgb, rich, rng, smooth, stamp

# --- leaves and plants: RGBA, cut out ---------------------------------------------------------


def _leaf(img, x, y, ln, wd, a, col, shape=0.75, curl=0.0, vein=0.05, teeth=0.0):
    """Paints one leaf starting at x,y and pointing along angle a (0 = right, up = positive)."""
    h, w = img.shape[:2]
    r = int(ln) + 3
    x0, x1 = max(int(x) - r, 0), min(int(x) + r, w)
    y0, y1 = max(int(y) - r, 0), min(int(y) + r, h)
    if x1 <= x0 or y1 <= y0:
        return
    yy, xx = np.mgrid[y0:y1, x0:x1]
    dx, dy = xx - x, -(yy - y)
    u = (dx * np.cos(a) + dy * np.sin(a)) / ln
    v = (-dx * np.sin(a) + dy * np.cos(a)) / wd - curl * u * u
    ok = (u > 0) & (u < 1)
    uu = np.clip(u, 0, 1)
    edge = np.sin(np.pi * uu ** shape) * (1 + teeth * np.sin(uu * 40))
    d = edge - np.abs(v) * 2
    al = smooth(0, 2.4 / wd, d) * ok
    side = np.abs(((uu * 6 + np.abs(v) * 1.6) % 1) - 0.5) * 2
    shade = 1 + 0.09 * (v > 0) - 0.08 * (uu < 0.15) - vein * smooth(0.25, 0.0, side) + 0.14 * smooth(0.07, 0.0, np.abs(v))
    c = np.clip(np.asarray(col) * shade[..., None], 0, 1)
    s = img[y0:y1, x0:x1]
    s[..., :3] = s[..., :3] * (1 - al[..., None]) + c * al[..., None]
    s[..., 3] = np.maximum(s[..., 3], al)


def _line(img, pts, w0, w1, col):
    pts = np.asarray(pts, float)
    n = int(np.hypot(*(np.diff(pts, axis=0).T)).sum() * 1.5) + 2
    t = np.linspace(0, len(pts) - 1, n)
    xs, ys = np.interp(t, range(len(pts)), pts[:, 0]), np.interp(t, range(len(pts)), pts[:, 1])
    for q, x, y in zip(t / max(len(pts) - 1, 1), xs, ys):
        w = w0 + (w1 - w0) * q
        r = int(w) + 2
        x0, y0 = int(x), int(y)
        if x0 - r < 0 or y0 - r < 0 or x0 + r >= img.shape[1] or y0 + r >= img.shape[0]:
            continue
        yy, xx = np.mgrid[y0 - r:y0 + r + 1, x0 - r:x0 + r + 1]
        al = smooth(w + 0.6, w - 0.6, np.hypot(xx - x, yy - y))
        s = img[y0 - r:y0 + r + 1, x0 - r:x0 + r + 1]
        side = 1 + 0.25 * np.clip((yy - y) / -(w + .5), -1, 1)
        s[..., :3] = s[..., :3] * (1 - al[..., None]) + np.asarray(col) * side[..., None] * al[..., None]
        s[..., 3] = np.maximum(s[..., 3], al)


def _bleed(img):
    """Spreads leaf colour into the empty area so edges do not turn dark when seen small."""
    a = img[..., 3:4]
    c, k = img[..., :3] * a, a.copy()
    out, seen = img[..., :3].copy(), a[..., 0] > 0.5
    for p in (2, 6, 18, 60):
        bc, bk = blur(c, p), blur(k, p)
        fill = np.clip(bc / np.maximum(bk, 1e-4), 0, 1)
        new = (~seen) & (bk[..., 0] > 0.004)
        out[new] = fill[new]
        seen |= new
    return np.concatenate([out, a], -1)


def _spray(img, r, col, ln, wd, twigs, per, shape, spread=0.9, droop=0.0, teeth=0.0, bark_=rgb(92, 78, 60), pair=True):
    """A twig with side twigs and leaves, growing up from the bottom middle of the cell."""
    n = img.shape[0]
    base = np.array([n * 0.5, n * 0.98])
    paths = []
    for k in range(twigs):
        q = k / max(twigs - 1, 1)
        a = np.pi / 2 + (r.random() - 0.5) * 0.3 if k == 0 else np.pi / 2 + (1 if k % 2 else -1) * (0.35 + spread * r.random())
        start = base if k == 0 else base + np.array([0, -n * (0.06 + 0.55 * q)])
        reach = n * (0.92 if k == 0 else 0.50 - 0.12 * q)
        pts = [start]
        for _ in range(8):
            a += (r.random() - 0.5) * 0.22 - droop * np.cos(a) * 0.12
            pts.append(pts[-1] + np.array([np.cos(a), -np.sin(a)]) * reach / 8)
        paths.append(np.array(pts))
        _line(img, pts, n * 0.008 if k == 0 else n * 0.0045, 0.9, bark_)
    todo = []
    for pts in paths:
        for i in range(per):
            t = (i + 0.6 + r.random() * 0.5) / per * (len(pts) - 1)
            i0 = min(int(t), len(pts) - 2)
            p = pts[i0] + (pts[i0 + 1] - pts[i0]) * (t - i0)
            d = pts[i0 + 1] - pts[i0]
            fwd = np.arctan2(-d[1], d[0])
            for s in ((1, -1) if pair else (r.choice([1, -1]),)):
                todo.append((r.random(), p, fwd + s * (0.5 + 0.6 * r.random()), 0.7 + 0.5 * r.random()))
        todo.append((1.0, pts[-1], fwd, 1.0))
    for depth, p, a, s in sorted(todo, key=lambda q: q[0]):
        l = ln * s
        end = p + np.array([np.cos(a), -np.sin(a)]) * l
        if not (3 < end[0] < n - 3 and 3 < end[1] < n - 3):
            continue
        tone = 0.80 + 0.26 * depth + (r.random() - 0.5) * 0.10
        hue = np.array([1 + 0.10 * (r.random() - 0.4), 1, 1 + 0.1 * (r.random() - 0.5)])
        _leaf(img, p[0], p[1], l, wd * s, a, np.clip(col * tone * hue, 0, 1), shape, (r.random() - 0.5) * 0.5, teeth=teeth)


def leaves():
    """2 x 2 cells of 512: 0 broad oval, 1 small round, 2 needles, 3 long narrow. Row 0 is the image top."""
    out = np.zeros((1024, 1024, 4))
    r = rng(400)
    cell = lambda k: out[k // 2 * 512:k // 2 * 512 + 512, k % 2 * 512:k % 2 * 512 + 512]
    _spray(cell(0), r, rgb(104, 166, 58), 108, 74, 7, 5, 0.75)
    _spray(cell(1), r, rgb(122, 182, 68), 74, 66, 9, 6, 0.60, spread=1.0, bark_=rgb(110, 96, 84))
    im = cell(2)
    for k in range(15):
        q = k / 14
        a = np.pi / 2 if k == 0 else np.pi / 2 + (1 if k % 2 else -1) * (0.75 + 0.35 * r.random())
        p = np.array([256.0, 505 - (0 if k == 0 else 60 + 390 * q)])
        reach = 480 if k == 0 else 235 * (1 - 0.62 * q)
        pts = [p + np.array([np.cos(a), -np.sin(a)]) * reach * t + np.array([0, 24 * t * t * (k > 0)]) for t in np.linspace(0, 1, 7)]
        _line(im, pts, 3.4 if k == 0 else 2.2, 1.0, rgb(98, 76, 56))
        m = int(reach / 6.5)
        for i in range(m):
            t = i / m * 5.99
            b = np.array(pts[int(t)]) + (np.array(pts[int(t) + 1]) - pts[int(t)]) * (t % 1)
            for s in (1, -1):
                g = rgb(66, 136, 86) * (0.80 + 0.32 * r.random())
                _leaf(im, b[0], b[1], 40 * (0.8 + 0.4 * r.random()) * (1 - 0.35 * t / 6), 12, a + s * (0.55 + 0.5 * r.random()), g, 0.5, vein=0)
    _spray(cell(3), r, rgb(134, 182, 82), 104, 30, 8, 7, 0.8, spread=0.7, droop=0.6, bark_=rgb(130, 112, 70))
    return _bleed(out)


def plants():
    """4 x 4 cells of 256: grass, flowers, crops and garden leaves."""
    out = np.zeros((1024, 1024, 4))
    r = rng(420)
    cell = lambda k: out[k // 4 * 256:k // 4 * 256 + 256, k % 4 * 256:k % 4 * 256 + 256]

    def tuft(im, count, tall, col, wide=7.0, lean=0.5, dry=0.0):
        count, wide = max(8, int(count * .42)), wide * 2.3
        for i in range(count):
            q = i / count
            c = mix(col, rgb(168, 156, 96), 0.75) if r.random() < dry else col
            x = 128 + (r.random() - 0.5) * 120 * (0.4 + 0.6 * (1 - q))
            a = np.pi / 2 - (x - 128) / 128 * lean + (r.random() - 0.5) * 0.35
            ln = tall * (0.55 + 0.45 * r.random())
            bend = (r.random() - 0.5) * 0.9
            pts = [np.array([x, 254.0])]
            for s in range(7):
                pts.append(pts[-1] + np.array([np.cos(a), -np.sin(a)]) * ln / 7)
                a += bend * 0.17
            _line(im, pts, wide * 0.5 * (0.7 + 0.5 * r.random()), 0.5, c * (0.78 + 0.22 * q + 0.10 * r.random()))

    def flower(im, count, petal, heart, size, petals, tall, leafy):
        size, petals = size * 2.0, min(petals, 6)
        tuft(im, 24, tall * 0.6, rgb(108, 168, 60), 6)
        for _ in range(count):
            x, top = 128 + (r.random() - 0.5) * 170, 256 - tall * (0.65 + 0.35 * r.random())
            _line(im, [(128 + (x - 128) * 0.3, 254), (128 + (x - 128) * 0.7, (254 + top) / 2), (x, top)], 3.4, 2.4, rgb(98, 156, 62))
            for _ in range(leafy):
                q = r.random()
                _leaf(im, 128 + (x - 128) * (0.4 + 0.5 * q), 250 - (250 - top) * q, 40, 20, r.random() * 3.1, rgb(100, 160, 62))
            for k in range(petals):
                a = k * 2 * np.pi / petals + r.random() * 0.2
                _leaf(im, x, top, size, size * 0.86, a, np.clip(petal * (0.82 + 0.25 * r.random()), 0, 1), 1.4, vein=0.05)
            _line(im, [(x, top), (x + 0.5, top)], size * 0.30, size * 0.30, heart)

    tuft(cell(0), 46, 170, rgb(120, 180, 66))
    tuft(cell(1), 56, 238, rgb(128, 184, 74), 6, 0.6)
    flower(cell(2), 5, rgb(255, 250, 238), rgb(226, 180, 52), 17, 9, 190, 2)
    flower(cell(3), 5, rgb(255, 118, 150), rgb(236, 210, 130), 15, 6, 215, 3)
    flower(cell(4), 5, rgb(255, 206, 58), rgb(150, 92, 40), 15, 8, 170, 3)
    flower(cell(5), 6, rgb(118, 146, 240), rgb(255, 240, 200), 13, 5, 200, 2)
    # 6 fern, 7 broad cabbage or lettuce leaf, 8 root crop tops, 9 tall maize-like leaf, 10 bean spray, 11 herb
    im = cell(6)
    for k in range(7):
        a = np.pi / 2 + (k - 3) * 0.34
        pts = [np.array([128.0, 252.0])]
        for s in range(10):
            pts.append(pts[-1] + np.array([np.cos(a), -np.sin(a)]) * 23)
            a -= (3 - k) * -0.035
        _line(im, pts, 2.2, 0.8, rgb(108, 124, 60))
        for i in range(1, 30):
            t = i / 30 * 9.99
            p = pts[int(t)] + (pts[int(t) + 1] - pts[int(t)]) * (t % 1)
            d = pts[int(t) + 1] - pts[int(t)]
            f = np.arctan2(-d[1], d[0])
            for s in (1, -1):
                _leaf(im, p[0], p[1], 30 * np.sin(np.pi * min(t / 10 + 0.12, 1)) + 8, 13, f + s * 1.15, rgb(92, 160, 60) * (0.82 + 0.25 * r.random()), 0.7, vein=0)
    im = cell(7)
    _leaf(im, 128, 254, 246, 220, np.pi / 2, rgb(140, 196, 98), 0.72, vein=0.05, teeth=0.03)
    for i in range(9):
        for s in (1, -1):
            y = 215 - i * 21
            _line(im, [(128, y), (128 + s * 24, y - 15), (128 + s * 60 * np.sin(np.pi * ((254 - y) / 246) ** .72), y - 26)], 2.2, 0.8, rgb(196, 226, 156))
    _line(im, [(128, 254), (128, 40)], 8, 2.5, rgb(222, 240, 190))
    im = cell(8)
    for k in range(9):
        a = np.pi / 2 + (r.random() - 0.5) * 1.3
        top = np.array([128 + np.cos(a) * 120, 254 - np.sin(a) * 120])
        _line(im, [(128, 254), top], 3, 2, rgb(206, 84, 104))
        _leaf(im, top[0], top[1], 110, 66, a + (r.random() - .5) * .4, rgb(94, 160, 58) * (0.8 + 0.3 * r.random()), 0.9, (r.random() - .5) * .5, teeth=0.05)
    im = cell(9)
    _line(im, [(128, 254), (126, 130), (130, 14)], 8, 4, rgb(140, 190, 80))
    for k in range(9):
        y, s = 236 - k * 23, 1 if k % 2 else -1
        a = np.pi / 2 - s * 0.6
        pts = [np.array([128.0, y])]
        for q in range(9):
            pts.append(pts[-1] + np.array([np.cos(a), -np.sin(a)]) * 14)
            a -= s * 0.17
        _line(im, pts, 11, 1.2, rgb(104, 172, 62) * (0.75 + 0.4 * r.random()))
    _spray(cell(10), r, rgb(98, 168, 62), 58, 46, 6, 4, 0.7)
    _spray(cell(11), r, rgb(108, 178, 68), 38, 32, 9, 4, 0.6, spread=0.8, bark_=rgb(120, 150, 84))
    # 12 climbing leaves, 13 dry stalks, 14 blossom, 15 long droopy flower spikes
    im = cell(12)
    for _ in range(60):
        a = r.random() * 6.28
        _leaf(im, 24 + r.random() * 208, 24 + r.random() * 208, 50, 48, a, rgb(88, 152, 62) * (0.75 + 0.4 * r.random()), 0.5)
    tuft(cell(13), 40, 230, rgb(230, 194, 104), 5, 0.7, 0)
    im = cell(14)
    _spray(im, r, rgb(110, 172, 68), 40, 26, 7, 3, 0.8)
    for _ in range(30):
        x, y = 128 + r.normal() * 58, 120 + r.normal() * 54
        if 24 < x < 232 and 24 < y < 232:
            for k in range(5):
                _leaf(im, x, y, 21, 18, k * 1.257 + r.random(), rgb(255, 232, 238) * (0.86 + 0.14 * r.random()), 1.2, vein=0.02)
    im = cell(15)
    tuft(im, 22, 130, rgb(124, 172, 104), 5)
    for _ in range(8):
        x, top = 128 + (r.random() - .5) * 170, 20 + r.random() * 60
        _line(im, [(128 + (x - 128) * .4, 254), (x, top)], 2.6, 1.8, rgb(120, 168, 100))
        for i in range(20):
            q = i / 20 * 0.5
            _leaf(im, x + (128 - x) * .6 * q, top + (254 - top) * q, 15, 13, r.random() * 6.28, rgb(160, 122, 226) * (0.75 + 0.45 * r.random()), 1, vein=0)
    return _bleed(out)


def foliage():
    """A thick coat of plump leaves, for the round masses of trees and hedges. 1.2 m."""
    n = 1024
    r = rng(440)
    c, h = rgb(70, 128, 48) * np.ones((n, n, 3)), np.zeros((n, n))
    for layer in range(4):
        for _ in range(420):
            ln, a = 46 + r.random() * 22, r.random() * 6.283
            x, y, q = r.random() * n, r.random() * n, int(ln) + 3
            yy, xx = np.mgrid[-q:q + 1, -q:q + 1]
            u = (xx * np.cos(a) - yy * np.sin(a)) / ln + .5
            v = (xx * np.sin(a) + yy * np.cos(a)) / (ln * .36)
            d = np.sin(np.pi * np.clip(u, 0, 1) ** .7) - np.abs(v)
            m = smooth(0, .12, d) * (u > 0) * (u < 1)
            tone = (.80 + .10 * layer + .10 * r.random()) * (.90 + .16 * np.clip(u, 0, 1) + .05 * (v > 0) + .10 * smooth(.10, 0, np.abs(v)))
            iy, ix = (yy + int(y)) % n, (xx + int(x)) % n
            c[iy, ix] = mix(c[iy, ix], rgb(112, 174, 62) * tone[..., None], m)
            h[iy, ix] = mix(h[iy, ix], .006 * layer + .014 * np.sqrt(np.clip(d, 0, 1)), m)
    return dict(colour=c, height=h, rough=.8 * np.ones((n, n)), size=1.2, deep=.03)


# --- food skins, 4 x 4 cells of 256, each wraps round itself ----------------------------------

M = 256
FOOD = ["onion", "onion_cut", "tomato", "tomato_cut", "potato", "fish", "fish_flesh", "chicken",
        "banana", "garlic", "ginger", "coconut", "chilli", "bread", "flesh", "greens"]


def food():
    """Returns colour, height and roughness sheets. In skins V = 1 is the stem end."""
    col, hgt, ro = np.zeros((1024, 1024, 3)), np.zeros((1024, 1024)), np.zeros((1024, 1024))
    y, x = np.mgrid[0:M, 0:M] / M
    v = 1 - y
    cx, cy = x - 0.5, y - 0.5
    rad, ang = np.hypot(cx, cy) * 2, np.arctan2(cy, cx)
    fine = lambda s, st=(1, 1): cloud(M, s, 20, 120, 0.4, st)
    soft = lambda s, lo=1, hi=8: cloud(M, s, lo, hi, 1.2)

    def put(name, c, h, r_):
        k = FOOD.index(name)
        sl = (slice(k // 4 * M, k // 4 * M + M), slice(k % 4 * M, k % 4 * M + M))
        col[sl], hgt[sl], ro[sl] = np.clip(c, 0, 1), h, r_

    lines = cloud(M, 501, 8, 90, 0.5, (1, 14))
    c = ramp(0.5 + 0.17 * lines + 0.16 * soft(502), [(0, rgb(126, 62, 30)), (0.5, rgb(186, 110, 52)), (1, rgb(218, 158, 90))])
    c = mix(c, rgb(214, 190, 146), smooth(0.80, 0.97, v) * 0.7 + smooth(0.12, 0.0, v) * 0.8)
    papery = smooth(1.2, 1.5, soft(503, 2, 20))
    put("onion", mix(c, c * 0.72, papery * 0.6), lines * 0.0001 - papery * 0.0003, 0.34 + 0.2 * papery)
    ring = rad * 7 + 0.10 * soft(504) + 0.12 * np.sin(ang * 2)
    line = np.abs(ring % 1 - 0.5) * 2
    c = ramp(line, [(0, rgb(246, 242, 226)), (0.75, rgb(238, 230, 214)), (1, rgb(206, 176, 178))]) * (1 + 0.012 * fine(505))[..., None]
    c = mix(c, rgb(176, 84, 110), smooth(0.90, 0.98, rad))
    put("onion_cut", c, -smooth(0.8, 1, line) * 0.0006, 0.22 + 0 * x)
    c = ramp(0.5 + 0.06 * soft(506) + 0.25 * smooth(0.6, 0.95, v), [(0, rgb(168, 26, 18)), (0.6, rgb(206, 46, 28)), (1, rgb(222, 104, 48))])
    speck = smooth(2.0, 3.0, fine(507))
    c = mix(c, rgb(236, 150, 90), speck * 0.4)
    c = mix(c, rgb(118, 128, 52), smooth(0.955, 0.985, v))
    put("tomato", c, soft(508) * 0.0001, 0.17 + 0.1 * speck)
    chamber = smooth(0.1, 0.5, np.cos(ang * 5 + 0.3 * soft(509)) * smooth(0.12, 0.3, rad) * smooth(0.86, 0.72, rad))
    c = mix(rgb(222, 92, 66) * np.ones((M, M, 3)), rgb(196, 52, 30), chamber)
    seed_, _, _ = cells(M, 15, 510)
    s = smooth(0.32, 0.18, seed_) * chamber
    c = mix(mix(c, rgb(232, 200, 118), s), rgb(188, 30, 20), smooth(0.92, 0.97, rad))
    c = mix(c, rgb(238, 176, 140), smooth(0.16, 0.05, rad) * 0.7) * (1 + 0.03 * fine(511))[..., None]
    put("tomato_cut", c, s * 0.0008 - chamber * 0.001, 0.10 + 0.08 * (1 - chamber))
    eye, _, who = cells(M, 6, 512, 1.0)
    pick = rng(513).random(36)[who] < 0.45
    e = smooth(0.17, 0.05, eye) * pick
    net = cloud(M, 514, 12, 110, 0.7)
    c = ramp(0.5 + 0.13 * net + 0.12 * soft(515), [(0, rgb(128, 92, 54)), (0.5, rgb(176, 138, 90)), (1, rgb(206, 174, 124))])
    c = mix(c, rgb(98, 70, 44), np.clip(e + smooth(1.6, 2.4, net) * 0.6, 0, 1))
    put("potato", c, net * 0.00012 - e * 0.0016, 0.78 + 0 * x)
    # Fish: U runs from nose to tail, V from belly to back.
    k = 20
    sc = np.ones((M, M)) * 9
    for o in (0.0, 0.5):
        sx, sy = x * k * 1.2 + o, y * k + o
        sc = np.minimum(sc, np.hypot(((sx % 1) - 0.35) * 1.1, (sy % 1) - 0.5) * 1.5)
    tone = 0.25 + 0.75 * v + 0.05 * soft(516)
    c = ramp(tone, [(0.2, rgb(226, 222, 212)), (0.5, rgb(196, 200, 198)), (0.72, rgb(120, 134, 138)), (1, rgb(54, 66, 74))])
    c = c * (0.80 + 0.26 * smooth(1.0, 0.45, sc))[..., None]
    c = mix(c, rgb(206, 156, 150), np.exp(-((v - 0.52) / 0.05) ** 2) * 0.35)
    body = smooth(0.19, 0.22, x)
    head = ramp(v, [(0.1, rgb(214, 206, 196)), (0.6, rgb(168, 164, 156)), (1, rgb(66, 74, 80))]) * (1 + 0.05 * soft(517))[..., None]
    c = mix(head, c, body)
    c = mix(c, rgb(112, 62, 58), np.exp(-((x - 0.205 - 0.03 * np.cos((v - .5) * 5)) / 0.008) ** 2) * (np.abs(v - 0.5) < 0.36))
    ey = np.hypot((x - 0.095) * 1.0, (v - 0.64) * 0.55)
    c = mix(mix(c, rgb(214, 196, 130), smooth(0.034, 0.030, ey)), rgb(14, 14, 16), smooth(0.021, 0.017, ey))
    c = mix(c, rgb(92, 60, 56), (np.abs(v - 0.44 + x * .6) < 0.012) * (x < 0.06))
    put("fish", c, -smooth(0.45, 1.0, sc) * 0.0005 * body, 0.20 + 0.06 * fine(518) * body)
    flake = np.sin((y + 0.10 * np.abs(cx) * 4 + 0.02 * soft(519)) * 2 * np.pi * 12)
    c = ramp(0.5 + 0.25 * flake + 0.08 * fine(520), [(0, rgb(222, 184, 172)), (0.6, rgb(238, 212, 200)), (1, rgb(248, 234, 224))])
    put("fish_flesh", c, flake * 0.0003, 0.24 + 0 * x)
    bump, _, _ = cells(M, 26, 521)
    b = smooth(0.4, 0.05, bump) * smooth(-0.6, 0.8, soft(522, 1, 5))
    c = ramp(0.5 + 0.16 * soft(523) + 0.05 * fine(524), [(0, rgb(224, 156, 140)), (0.5, rgb(236, 190, 168)), (1, rgb(244, 216, 184))])
    c = mix(c, rgb(246, 224, 170), smooth(0.9, 1.9, soft(525, 2, 12)) * 0.7)
    put("chicken", c * (1 - 0.05 * b)[..., None], b * 0.0006 + soft(526, 3, 16) * 0.0002, 0.26 + 0 * x)
    c = ramp(0.5 + 0.12 * soft(527) + 0.03 * fine(528, (1, 6)), [(0, rgb(208, 160, 44)), (0.5, rgb(232, 194, 66)), (1, rgb(240, 212, 100))])
    c = mix(c, rgb(168, 174, 70), smooth(0.80, 1.0, v) * 0.7 + smooth(0.10, 0.0, v) * 0.4)
    spot = smooth(2.2, 2.6, cloud(M, 529, 4, 40, 1.0, (1, 0.5)))
    c = mix(c, rgb(98, 62, 30), np.clip(spot * 0.85 + smooth(0.035, 0.0, v) + smooth(0.985, 1.0, v), 0, 1))
    put("banana", c, -spot * 0.0001, 0.48 + 0 * x)
    c = ramp(0.55 + 0.14 * cloud(M, 530, 10, 60, .6, (1, 14)) + 0.12 * soft(531), [(0, rgb(196, 172, 160)), (0.5, rgb(234, 226, 212)), (1, rgb(246, 242, 232))])
    vein = smooth(1.3, 2.0, cloud(M, 532, 6, 40, 0.6, (1, 12)))
    c = mix(c, rgb(168, 118, 142), vein * 0.4)
    c = mix(c, rgb(176, 150, 112), smooth(0.1, 0.0, v) + smooth(0.92, 1.0, v) * 0.6)
    put("garlic", c, cloud(M, 533, 8, 60, 0.7, (1, 10)) * 0.0002, 0.52 + 0 * x)
    band = np.sin((v + 0.012 * soft(534, 2, 9)) * 2 * np.pi * 11)
    c = ramp(0.55 + 0.12 * soft(535) + 0.08 * fine(536), [(0, rgb(152, 114, 68)), (0.5, rgb(192, 156, 104)), (1, rgb(218, 188, 140))])
    c = mix(c, rgb(118, 86, 52), smooth(0.86, 0.99, band) * 0.7)
    put("ginger", c, -smooth(0.8, 1, band) * 0.0005 + fine(537) * 0.0001, 0.7 + 0 * x)
    f = cloud(M, 538, 14, 125, 0.4, (1, 9)) + 0.6 * cloud(M, 539, 10, 90, 0.5, (2, 5))
    c = ramp(0.45 + 0.17 * f + 0.1 * soft(540), [(0, rgb(58, 36, 22)), (0.5, rgb(112, 76, 46)), (1, rgb(172, 130, 84))])
    put("coconut", c, f * 0.0007, 0.93 + 0 * x)
    c = ramp(0.5 + 0.12 * soft(541), [(0, rgb(44, 84, 30)), (0.6, rgb(74, 120, 44)), (1, rgb(112, 148, 64))])
    put("chilli", mix(c, rgb(122, 148, 74), smooth(0.9, 0.96, v)), soft(542) * 0.0001, 0.20 + 0 * x)
    c = ramp(0.5 + 0.24 * soft(543, 1, 12) + 0.09 * fine(544), [(0, rgb(128, 70, 30)), (0.5, rgb(190, 122, 60)), (1, rgb(224, 172, 104))])
    blis = smooth(1.2, 2.0, cloud(M, 545, 6, 50, 0.8))
    put("bread", mix(c, rgb(104, 54, 24), blis * 0.5), blis * 0.0007 + fine(546) * 0.0001, 0.5 + 0.15 * blis)
    c = 0.90 + 0.02 * soft(547) + 0.022 * fine(548)
    put("flesh", np.stack([c, c, c * 0.99], -1), fine(549) * 0.00006, 0.26 + 0.03 * fine(550))
    ve = smooth(0.12, 0.0, np.abs(((v + np.abs(cx) * 1.2) * 7) % 1 - 0.5)) * 0.6 + smooth(0.03, 0.0, np.abs(cx))
    c = ramp(0.5 + 0.16 * soft(551) + 0.05 * fine(552), [(0, rgb(52, 88, 34)), (0.5, rgb(82, 122, 50)), (1, rgb(128, 156, 80))])
    put("greens", mix(c, rgb(158, 180, 116), np.clip(ve, 0, 1) * 0.7), -ve * 0.0004, 0.45 + 0 * x)
    return dict(colour=blur(rich(col, .6, .88), 1.6), height=hgt, rough=ro, size=0.32, deep=0.0012)


# --- pictures and patterns, 4 x 4 cells of 256, no letters anywhere ---------------------------

DECOR = ["hills", "sea", "portrait", "abstract", "sun", "bird", "books", "books2",
         "rug", "rug2", "quilt", "stripes", "cross", "clock", "notice", "fruit"]


def decor():
    out = np.ones((1024, 1024, 3)) * 0.8
    y, x = np.mgrid[0:M, 0:M] / M
    r = rng(600)

    def put(name, c):
        k = DECOR.index(name)
        if name in ("hills", "sea", "portrait", "abstract", "bird", "fruit"):       # pictures on a wall must still glow in a lamp-lit room
            c = np.clip(c, 0, 1) ** .66
            c = c.mean(-1, keepdims=True) * -.35 + c * 1.35
        out[k // 4 * M:k // 4 * M + M, k % 4 * M:k % 4 * M + M] = np.clip(c, 0, 1)

    paper = 1 + 0.02 * cloud(M, 601, 30, 120, 0.3)
    brush = cloud(M, 602, 4, 90, 0.8, (5, 1))
    ink = lambda c, m, k: mix(c, k, np.clip(m, 0, 1))
    c = ramp(y + 0.03 * brush, [(0, rgb(150, 178, 196)), (0.45, rgb(232, 214, 184))])
    for i, k in enumerate([rgb(132, 146, 158), rgb(108, 128, 116), rgb(122, 134, 84), rgb(86, 102, 58)]):
        top = 0.40 + i * 0.13 + 0.06 * np.sin(x * (5 + i * 2) + i * 2) + 0.02 * np.sin(x * 23 + i)
        c = ink(c, smooth(top - 0.004, top + 0.004, y), k * (1 + 0.08 * brush)[..., None])
    put("hills", c * paper[..., None])
    c = ramp(y + 0.02 * brush, [(0, rgb(226, 170, 122)), (0.42, rgb(240, 214, 170)), (0.44, rgb(70, 112, 128)), (1, rgb(34, 66, 88))])
    c = ink(c, smooth(0.5, 1.6, cloud(M, 603, 6, 60, 0.8, (7, 1))) * (y > 0.44) * 0.5, rgb(222, 214, 194))
    sail = (y > 0.24) * (y < 0.46) * (x > 0.6) * (x < 0.6 + (y - 0.24) * 0.6)
    put("sea", ink(c, sail * 1.0, rgb(240, 236, 224)) * paper[..., None])
    c = mix(rgb(94, 88, 74), rgb(142, 130, 104), smooth(-1, 2, brush))
    for ox, s, k in ((0.34, 1.0, rgb(116, 76, 54)), (0.66, 0.92, rgb(196, 148, 116))):
        c = ink(c, smooth(1.03, 0.97, np.hypot((x - ox) / (0.24 * s), (y - 1.02) / 0.42)), mix(k, rgb(60, 90, 110) if ox < .5 else rgb(168, 70, 58), 0.85))
        c = ink(c, smooth(1.04, 0.98, np.hypot((x - ox) / 0.135, (y - 0.40) / 0.17)), rgb(44, 32, 28) if ox < .5 else rgb(120, 92, 70))
        c = ink(c, smooth(1.03, 0.97, np.hypot((x - ox) / 0.10, (y - 0.44) / 0.14)), k * (1 + 0.2 * (0.5 - (x - ox) * 3))[..., None])
    put("portrait", c * paper[..., None])
    c = np.ones((M, M, 3)) * rgb(228, 218, 198)
    for i in range(9):
        px, py, a, w, l = r.random(), r.random(), r.random() * 3, 0.05 + 0.1 * r.random(), 0.15 + .25 * r.random()
        u, w_ = (x - px) * np.cos(a) + (y - py) * np.sin(a), -(x - px) * np.sin(a) + (y - py) * np.cos(a)
        k = [rgb(190, 84, 54), rgb(48, 84, 104), rgb(214, 162, 62), rgb(72, 100, 76), rgb(60, 50, 52)][i % 5]
        c = ink(c, smooth(0.006, -0.006, np.maximum(np.abs(u) - l, np.abs(w_) - w)) * 0.92, k * (1 + 0.07 * brush)[..., None])
    put("abstract", c * paper[..., None])
    # A child's drawing: sun, house, two people, in crayon.
    c = np.ones((M, M, 3)) * rgb(244, 240, 228)
    cray = smooth(-0.4, 0.8, cloud(M, 604, 20, 120, 0.4))
    a_, d_ = np.arctan2(y - .2, x - .8), np.hypot(x - .8, y - .2)
    c = ink(c, (smooth(.095, .085, d_) + (np.sin(a_ * 10) > .55) * (d_ > .11) * (d_ < .18)) * cray, rgb(238, 180, 40))
    c = ink(c, (y > 0.86) * cray, rgb(92, 150, 70))
    c = ink(c, (np.abs(x - .3) < .17) * (y > .52) * (y < .87) * cray, rgb(206, 86, 70))
    c = ink(c, (np.abs(x - .3) < (y - .32) * 1.1) * (y > .32) * (y < .53) * cray, rgb(82, 98, 168))
    c = ink(c, (np.abs(x - .3) < .045) * (y > .68) * (y < .87) * cray, rgb(120, 82, 52))
    for px, h, k in ((.62, .32, rgb(170, 84, 160)), (.78, .22, rgb(52, 130, 140))):
        c = ink(c, (np.abs(x - px) < (y - (.87 - h * .75)) * .35) * (y > .87 - h * .75) * (y < .87 - h * .15) * cray, k)
        c = ink(c, smooth(.05, .042, np.hypot(x - px, y - (.87 - h * .9))) * cray, rgb(150, 104, 74))
        c = ink(c, ((np.abs(np.abs(x - px) - .018) < .007) * (y > .87 - h * .15) * (y < .88)), rgb(60, 50, 50))
    put("sun", c * paper[..., None])
    c = np.ones((M, M, 3)) * rgb(214, 220, 206)
    c = ink(c, smooth(0.012, 0.004, np.abs(y - 0.74 - 0.08 * np.sin(x * 4))), rgb(92, 72, 54))
    c = ink(c, smooth(1.03, .97, np.hypot(((x - .48) + (y - .52) * .5) / .20, (y - .52) / .15)), rgb(74, 104, 128) * (1 + 0.1 * brush)[..., None])
    c = ink(c, smooth(1.03, .97, np.hypot((x - .47) / .10, (y - .60) / .09)), rgb(214, 140, 92))
    c = ink(c, smooth(.088, .08, np.hypot(x - .62, y - .36)), rgb(62, 90, 114))
    c = ink(c, (np.abs(y - .37) < (.76 - x) * .3) * (x > .69) * (x < .76), rgb(60, 52, 40))
    c = ink(c, smooth(.014, .009, np.hypot(x - .64, y - .345)), rgb(240, 236, 220))
    c = ink(c, (np.abs((y - .62) - (.32 - x) * .5) < .035) * (x < .34) * (x > .14), rgb(54, 78, 100))
    put("bird", c * paper[..., None])
    for name, seed in (("books", 610), ("books2", 611)):
        q, edge, c = rng(seed), 0.0, np.ones((M, M, 3)) * 0.06
        while edge < 1:
            w, tall = 0.05 + 0.06 * q.random(), 0.72 + 0.26 * q.random()
            k = [rgb(126, 48, 42), rgb(44, 66, 88), rgb(62, 84, 62), rgb(188, 168, 128), rgb(84, 60, 46), rgb(206, 196, 176), rgb(170, 118, 52), rgb(74, 58, 86)][q.integers(8)]
            m = (x >= edge + .003) * (x < min(edge + w, 1.0)) * (y > 1 - tall)
            t = (x - edge) / w
            c = ink(c, m * 1.0, (k * (0.72 + 0.5 * np.sin(np.pi * np.clip(t, 0, 1)))[..., None]) * (1 + .04 * brush)[..., None])
            for b in (q.random() * .2 + .1, q.random() * .2 + .55):
                c = ink(c, m * (np.abs(y - (1 - tall) - b * tall) < .012), k * 1.8 if k.mean() < .4 else k * .55)
            edge += w
        put(name, c)
    weft = 1 + 0.10 * np.sin(x * M * np.pi / 2) * np.sin(y * M * np.pi / 2) + 0.05 * cloud(M, 605, 3, 100, .7)
    d = np.minimum(np.minimum(x, 1 - x), np.minimum(y, 1 - y))
    dia = np.abs((x * 4) % 1 - .5) + np.abs((y * 4) % 1 - .5)
    c = np.ones((M, M, 3)) * rgb(134, 52, 44)
    c = ink(c, (dia < .36) * 1.0, rgb(38, 54, 74)); c = ink(c, (dia < .22) * 1.0, rgb(206, 178, 132)); c = ink(c, (dia < .1) * 1.0, rgb(150, 66, 48))
    c = ink(c, (d < .13) * 1.0, rgb(42, 50, 66)); c = ink(c, (np.abs(d - .10) < .012) + (np.abs(d - .035) < .01), rgb(206, 178, 132))
    c = ink(c, (np.abs(d - .067) < .014) * (np.sin((x + y) * 80) > 0), rgb(168, 84, 58))
    put("rug", c * weft[..., None])
    c = np.ones((M, M, 3)) * rgb(202, 192, 168)
    c = ink(c, (np.abs(((y * 9) % 1) - .5) < .16) * 1.0, rgb(92, 112, 104))
    c = ink(c, (np.abs(((y * 3 + np.abs((x * 8) % 1 - .5) * .5) % 1) - .5) < .06) * 1.0, rgb(180, 108, 62))
    put("rug2", c * weft[..., None])
    ci, cj = np.floor(x * 4).astype(int), np.floor(y * 4).astype(int)
    pal = np.array([rgb(188, 120, 92), rgb(206, 190, 160), rgb(104, 128, 136), rgb(150, 160, 122), rgb(214, 170, 110), rgb(140, 92, 100)])
    a1, a2 = rng(606).integers(0, 6, 16)[cj * 4 + ci], rng(607).integers(0, 6, 16)[cj * 4 + ci]
    c = np.where((((x * 4) % 1 > (y * 4) % 1) ^ ((ci + cj) % 2 == 0))[..., None], pal[a1], pal[a2])
    seam = np.minimum(np.minimum((x * 4) % 1, 1 - (x * 4) % 1), np.minimum((y * 4) % 1, 1 - (y * 4) % 1))
    put("quilt", c * (0.72 + .3 * smooth(0, .1, seam))[..., None] * weft[..., None])
    c = np.ones((M, M, 3)) * rgb(230, 224, 208)
    for a, w, k in ((.18, .07, rgb(70, 100, 128)), (.34, .02, rgb(70, 100, 128)), (.62, .09, rgb(186, 92, 70)), (.80, .02, rgb(186, 92, 70))):
        c = ink(c, (np.abs(x - a) < w) * 1.0, k)
    put("stripes", c * weft[..., None])
    c = np.ones((M, M, 3)) * rgb(238, 238, 230)
    c = ink(c, smooth(.40, .39, np.hypot(x - .5, y - .5)), rgb(64, 138, 118))
    c = ink(c, ((np.abs(x - .5) < .075) * (np.abs(y - .5) < .24) + (np.abs(y - .5) < .075) * (np.abs(x - .5) < .24)) > 0, rgb(244, 244, 238))
    put("cross", c * paper[..., None])
    c = np.ones((M, M, 3)) * rgb(240, 236, 224)
    d, a = np.hypot(x - .5, y - .5), np.arctan2(x - .5, .5 - y)
    tick = np.abs(((a / (2 * np.pi) * 12) % 1 + .5) % 1 - .5)
    c = ink(c, (tick < .06) * (d > .36) * (d < .44), rgb(40, 38, 36))
    c = ink(c, smooth(.475, .485, d), rgb(60, 48, 40))
    put("clock", c)
    c = mix(rgb(176, 134, 88), rgb(150, 108, 68), smooth(-1, 1.5, cloud(M, 608, 20, 120, .3)))
    for i, (px, py, w, h, k) in enumerate([(.05, .06, .26, .34, 0), (.36, .10, .24, .2, 1), (.66, .05, .28, .38, 2), (.08, .50, .3, .22, 3), (.42, .40, .2, .3, 0), (.68, .54, .24, .3, 1), (.38, .76, .26, .18, 2), (.1, .78, .2, .16, 1)]):
        m = (x > px) * (x < px + w) * (y > py) * (y < py + h)
        c = ink(c, m * 1.0, [rgb(240, 236, 224), rgb(238, 220, 130), rgb(214, 228, 232), rgb(238, 200, 190)][k])
        c = ink(c, m * ((((y - py) * 26) % 1) < .3) * (y > py + .06) * (x > px + .03) * (x < px + w * (.55 + .4 * r.random())) * .7, rgb(108, 104, 100))
        c = ink(c, smooth(.014, .009, np.hypot(x - px - w / 2, y - py - .015)), [rgb(190, 50, 40), rgb(50, 90, 150), rgb(60, 130, 70)][i % 3])
    put("notice", c)
    c = np.ones((M, M, 3)) * rgb(236, 224, 196)
    for px, py, s, k in ((.36, .58, .2, rgb(206, 60, 44)), (.62, .62, .17, rgb(226, 150, 46)), (.5, .40, .16, rgb(120, 156, 66))):
        dd = np.hypot(x - px, y - py) / s
        c = ink(c, smooth(1.03, .97, dd), k * (1.1 - .35 * np.hypot(x - px + s * .3, y - py + s * .3) / s)[..., None])
    c = ink(c, (np.abs(x - .5 - (0.26 - y) * .3) < .009) * (y > .16) * (y < .27), rgb(84, 62, 42))
    c = ink(c, smooth(1.05, .95, np.hypot((x - .57 + (y - .2) * .4) / .07, (y - .2) / .032)), rgb(92, 130, 58))
    put("fruit", c * paper[..., None])
    return dict(colour=rich(out, .6, .85), height=np.zeros((1024, 1024)), rough=0.8 * np.ones((1024, 1024)), size=1.0, deep=1.0)
