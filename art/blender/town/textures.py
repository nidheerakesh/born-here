"""All tiling surface textures. Each function returns colour, height (metres), roughness and, if any, metal.
Pale, near-neutral ones (plaster, paint, brick) are tinted by vertex colour on the models."""
import numpy as np
from noise import blur, cells, cloud, hollow, mix, ramp, rgb, rng, smooth, stamp

N = 1024


def plaster():
    """Trowelled lime plaster: soft waves, sand grain, a few hairline cracks, thin worn patches. 2.4 m."""
    wave = cloud(N, 1, 1, 10, 1.4)
    trowel = cloud(N, 2, 6, 60, 1.2, (1, 0.45))
    grain = cloud(N, 3, 90, 420, 0.3)
    pit = smooth(2.1, 3.2, cloud(N, 4, 40, 200, 0.5))
    warp = (cloud(N, 5, 3, 20, 1.2) * 0.12, cloud(N, 6, 3, 20, 1.2) * 0.12)
    f1, f2, _ = cells(N, 4, 7, warp=warp)
    crack = smooth(0.012, 0.003, f2 - f1) * smooth(1.4, 2.1, cloud(N, 8, 1, 4, 1))
    worn = smooth(1.5, 2.1, cloud(N, 9, 2, 40, 1.3))
    h = wave * 0.0007 + trowel * 0.00025 + grain * 0.00010 - pit * 0.0003 - crack * 0.0016 - worn * 0.0008
    shade = 0.80 + 0.014 * wave + 0.007 * trowel + 0.010 * grain - 0.02 * pit - 0.09 * crack
    c = np.stack([shade * 1.005, shade, shade * 0.985], -1)
    c = mix(c, rgb(190, 183, 171), worn * 0.08)
    c = mix(c, c * rgb(232, 222, 204), smooth(0.3, 1.8, cloud(N, 10, 1, 14, 1.5)) * 0.14)
    return dict(colour=c, height=h, rough=0.88 + 0.04 * grain * 0.5 - 0.05 * wave * 0.3, size=2.4, deep=0.003)


def brick():
    """Handmade bricks, 8 long by 24 courses, running bond. 1.8 m."""
    r = rng(20)
    warpx, warpy = cloud(N, 21, 4, 40, 1.3) * 1.3, cloud(N, 22, 4, 40, 1.3) * 1.2
    y, x = np.mgrid[0:N, 0:N].astype(float)
    x, y = x + warpx, y + warpy
    ch, bw = N / 24, N / 8
    row = np.floor(y / ch).astype(int) % 24
    shift = np.where(row % 2 == 0, 0.0, 0.5) + r.normal(0, 0.03, 24)[row]
    u = x / bw + shift
    col = np.floor(u).astype(int) % 8
    who = row * 8 + col
    fx, fy = (u % 1) * bw, (y / ch % 1) * ch
    wob = r.normal(0, 0.8, 192)[who]
    edge = np.minimum(np.minimum(fx, bw - fx), np.minimum(fy, ch - fy)) + cloud(N, 23, 20, 160, 0.8) * 0.5 + wob * 0.5
    body = smooth(2.2, 6.5, edge)
    chip = smooth(1.7, 2.6, cloud(N, 24, 12, 90, 0.9)) * smooth(26, 6, edge)
    body = body * (1 - chip * 0.8)
    grain = cloud(N, 25, 60, 400, 0.4)
    pits = smooth(1.9, 3.0, cloud(N, 26, 50, 260, 0.5))
    tilt = (r.normal(0, 1, 192)[who] * (fx / bw - 0.5) + r.normal(0, 1, 192)[who] * (fy / ch - 0.5)) * 0.0016
    h = body * (0.007 + r.normal(0, 0.0007, 192)[who] + tilt) + grain * 0.00028 - pits * body * 0.001
    tone, hue = r.normal(0, 1, 192)[who], r.random(192)[who]
    base = ramp(hue, [(0, rgb(142, 78, 58)), (0.45, rgb(163, 92, 68)), (0.75, rgb(176, 112, 82)), (0.93, rgb(120, 74, 62)), (1, rgb(94, 72, 68))])
    base = base * (1 + 0.075 * tone + 0.035 * grain + 0.06 * cloud(N, 27, 5, 40, 1.0))[..., None]
    base = mix(base, rgb(205, 188, 170), smooth(1.1, 2.4, cloud(N, 28, 3, 50, 1.2)) * 0.35)
    joint = rgb(172, 163, 148) * (1 + 0.05 * grain + 0.05 * cloud(N, 29, 3, 30, 1))[..., None]
    return dict(colour=mix(joint, base, body), height=h, rough=0.86 + 0.05 * (1 - body), size=1.8, deep=0.006)


def _grain(n, seed, h=None, bend=1.0):
    """Wood figure running along U: long fibres, year rings that bend, and pores."""
    h = h or n
    y = np.mgrid[0:h, 0:n][0] / h
    bendy = cloud(n, seed, 1, 5, 1.6, (1, 1), h) * 0.05 * bend
    rings = np.sin((y + bendy) * 2 * np.pi * 9 + cloud(n, seed + 1, 1, 8, 1.4, (3, 1), h) * 1.3) * 0.5 + 0.5
    fibre = cloud(n, seed + 2, 20, 500, 0.6, (14, 1), h)
    pore = smooth(1.5, 2.6, cloud(n, seed + 3, 60, 500, 0.3, (9, 1), h))
    return rings ** 1.6, fibre, pore


def wood():
    """Planed, oiled, used wood: warm mid brown, scratches, a few dents. Grain along U. 1 m."""
    rings, fibre, pore = _grain(N, 40, bend=0.35)
    broad = cloud(N, 45, 1, 6, 1.3, (2, 1))
    t = 0.46 + 0.13 * rings + 0.075 * fibre + 0.05 * broad
    c = ramp(t, [(0.1, rgb(104, 66, 38)), (0.45, rgb(158, 110, 68)), (0.8, rgb(192, 146, 98)), (1.1, rgb(208, 166, 116))])
    c = c * (1 - 0.34 * pore)[..., None]
    scratch = smooth(2.3, 3.2, cloud(N, 46, 10, 300, 0.5, (0.5, 8))) + smooth(2.4, 3.2, cloud(N, 47, 10, 300, 0.5, (8, 0.7)))
    c = mix(c, c * 1.22, np.clip(scratch, 0, 1) * 0.5)
    h = -rings * 0.00012 + fibre * 0.00005 - pore * 0.00022 - np.clip(scratch, 0, 1) * 0.00012
    return dict(colour=c, height=h, rough=0.55 + 0.05 * fibre * 0.6 + 0.13 * pore + 0.06 * cloud(N, 48, 1, 12, 1.2), size=1.0, deep=0.0008)


def paint():
    """Painted timber: brush marks along U, raised grain, and chips down to grey wood. Tinted. 1.6 m."""
    rings, fibre, pore = _grain(N, 60, bend=0.6)
    brush = cloud(N, 61, 20, 300, 0.7, (20, 1))
    split = smooth(2.2, 3.3, cloud(N, 63, 12, 200, 0.6, (12, 1)))
    where = smooth(0.7, 1.9, cloud(N, 64, 1, 6, 1.2))
    flake = smooth(1.95, 2.2, cloud(N, 62, 6, 130, 1.05, (3.2, 1)) * 0.72 + where * 0.9)
    shade = 0.80 + 0.014 * brush + 0.02 * cloud(N, 65, 1, 9, 1.2) - 0.035 * rings * 0.6
    c = np.stack([shade] * 3, -1)
    bare = ramp(0.5 + 0.2 * fibre + 0.2 * rings, [(0, rgb(96, 84, 72)), (1, rgb(168, 154, 134))])
    c = mix(c, bare, flake * 0.92)
    c = c * (1 - 0.4 * split)[..., None]
    h = brush * 0.00005 - rings * 0.00016 - flake * 0.0004 - split * 0.0012 + fibre * 0.00003 * flake
    return dict(colour=c, height=h, rough=0.5 + 0.03 * brush + 0.35 * flake + 0.2 * split, size=1.6, deep=0.001)


def floor():
    """Floorboards along U, 0.14 m wide, worn varnish, dark gaps, nails. 2 m."""
    r = rng(80)
    rows = 14
    y, x = np.mgrid[0:N, 0:N].astype(float)
    pw = N / rows
    row = np.floor(y / pw).astype(int)
    off = (r.random(rows) * N)[row]
    seg = np.floor(((x + off) % N) / (N / 2)).astype(int)
    who = row * 2 + seg
    along = (x + off) % (N / 2)
    c, h, ro = np.zeros((N, N, 3)), np.zeros((N, N)), np.zeros((N, N))
    rings, fibre, pore = _grain(N, 82, bend=0.7)
    sy, sx = r.integers(0, N, 28)[who], r.integers(0, N, 28)[who]
    iy, ix = (y.astype(int) + sy) % N, (x.astype(int) + sx) % N
    rings, fibre, pore = rings[iy, ix], fibre[iy, ix], pore[iy, ix]
    t = 0.46 + 0.13 * rings + 0.07 * fibre + r.normal(0, 0.10, 28)[who]
    c = ramp(t, [(0.0, rgb(84, 54, 34)), (0.4, rgb(138, 95, 60)), (0.8, rgb(176, 131, 88)), (1.1, rgb(194, 154, 108))])
    c = c * (1 - 0.3 * pore)[..., None]
    wear = smooth(-0.2, 1.8, cloud(N, 86, 1, 12, 1.3, (0.6, 1)))
    grey = c.mean(-1, keepdims=True)
    c = mix(c, c * 0.72 + grey * 0.28, 0.6)
    c = mix(c, (c * 0.5 + grey * 0.5) * 1.12, wear * 0.6)
    fy = y % pw
    gap = np.minimum(np.minimum(fy, pw - fy), np.minimum(along, N / 2 - along) + 0.6)
    seam = smooth(2.3, 0.5, gap + cloud(N, 87, 10, 90, 1) * 0.3)
    c = mix(c, rgb(34, 25, 19), seam * 0.9)
    h = r.normal(0, 0.0003, 28)[who] + fibre * 0.00005 - pore * 0.00015 - seam * 0.002 - rings * 0.00012
    for k in range(rows):
        for e in (0, N // 2):
            for q in (0.25, 0.75):
                stamp(c, rgb(58, 50, 46), (e - off[int((k + 0.5) * pw), 0] + 9) % N, (k + q) * pw, 2.4, 2.4, 0)
    ro = 0.46 + 0.2 * wear + 0.25 * seam + 0.04 * fibre
    return dict(colour=c, height=h, rough=ro, size=2.0, deep=0.002)


def tile():
    """Glazed square wall and floor tiles, 0.15 m, slightly uneven, grey joints. Tinted. 1.2 m."""
    r = rng(100)
    k = 8
    y, x = np.mgrid[0:N, 0:N].astype(float)
    p = N / k
    who = (np.floor(y / p) * k + np.floor(x / p)).astype(int)
    fx, fy = x % p, y % p
    e = np.minimum(np.minimum(fx, p - fx), np.minimum(fy, p - fy))
    rad = 7.0
    cx, cy = np.minimum(fx, p - fx), np.minimum(fy, p - fy)
    corner = np.where((cx < rad + 2) & (cy < rad + 2), rad + 2 - np.hypot(rad + 2 - cx, rad + 2 - cy), e)
    e = np.minimum(e, corner) + cloud(N, 101, 5, 60, 1) * 0.35
    body, dome = smooth(1.6, 3.2, e), smooth(1.5, 12, e)
    tilt = (r.normal(0, 1, 64)[who] * (fx / p - .5) + r.normal(0, 1, 64)[who] * (fy / p - .5)) * 0.0011
    wave = cloud(N, 102, 6, 30, 1.2)
    h = body * (0.0016 + dome * 0.0009 + tilt) + wave * body * 0.00009
    shade = 0.82 + r.normal(0, 0.028, 64)[who] + 0.012 * wave - 0.05 * (1 - dome)
    speck = smooth(2.6, 3.4, cloud(N, 103, 60, 300, 0.3))
    c = np.stack([shade, shade, shade], -1) * (1 - 0.25 * speck)[..., None]
    joint = rgb(158, 152, 142) * (1 + 0.09 * cloud(N, 104, 2, 90, 0.9))[..., None]
    joint = mix(joint, rgb(104, 94, 80), smooth(0.2, 1.8, cloud(N, 105, 1, 12, 1.2)) * 0.7)
    return dict(colour=mix(joint, c, body), height=h, rough=mix(0.85 * np.ones((N, N)), 0.16 + 0.035 * wave + 0.1 * speck + 0.05 * cloud(N, 106, 2, 30, 1.2), body), size=1.2, deep=0.003)


def roof():
    """Flat interlocking clay tiles, neutral so each roof takes its own colour. 8 across, 6 rows. 2 m."""
    r = rng(120)
    nx, ny = 8, 6
    y, x = np.mgrid[0:N, 0:N].astype(float)
    x = x + cloud(N, 121, 3, 30, 1.2) * 1.0
    y = y + cloud(N, 122, 3, 40, 1.2) * 1.6
    pw, ph = N / nx, N / ny
    row = np.floor(y / ph).astype(int) % ny
    u = x / pw + (row % 2) * 0.5
    col = np.floor(u).astype(int) % nx
    who = row * nx + col
    fx, fy = (u % 1), (y / ph % 1)
    lip = r.normal(0, 0.012, 48)[who]
    # Rows overlap: thick at the lower edge, tucked under at the top. Row 0 is the image top.
    slope = fy * 0.022
    round_ = 0.007 * np.sqrt(np.clip(1 - (2 * fx - 1) ** 2, 0, 1))
    side = smooth(0.0, 0.035, np.minimum(fx, 1 - fx))
    foot = smooth(1.0, 0.965, fy + lip)
    h = slope * foot + round_ * side - (1 - side) * 0.006
    grain = cloud(N, 123, 50, 400, 0.4)
    h = h + grain * 0.0002 + cloud(N, 124, 8, 60, 1) * 0.0005
    tone = 0.74 + r.normal(0, 0.05, 48)[who] + 0.03 * grain + 0.035 * cloud(N, 125, 2, 30, 1.2)
    hue = r.normal(0, 0.011, 48)[who]
    c = np.stack([tone * (1 + hue), tone, tone * (1 - hue)], -1)
    under = smooth(0.0, 0.10, fy)
    c = c * (0.42 + 0.58 * under * side * (0.55 + 0.45 * foot))[..., None]
    moss = smooth(1.15, 2.2, cloud(N, 126, 2, 90, 1.0) + (1 - side) * 0.9 + (1 - under) * 0.4)
    c = mix(c, rgb(98, 104, 74) * (0.85 + 0.12 * grain)[..., None], moss * 0.75)
    lichen = smooth(1.75, 2.0, cloud(N, 127, 6, 40, 0.9))
    c = mix(c, rgb(188, 186, 168), lichen * 0.6)
    return dict(colour=c, height=h + moss * 0.0014, rough=0.82 + 0.08 * moss, size=2.0, deep=0.016)


def stone():
    """Rubble stone wall: uneven grey-brown blocks set in mortar. 2 m."""
    warp = (cloud(N, 141, 3, 24, 1.2) * 0.07, cloud(N, 142, 3, 24, 1.2) * 0.07)
    f1, f2, who = cells(N, 8, 143, 0.75, warp, 0.72)
    r = rng(144)
    e = f2 - f1 + cloud(N, 145, 12, 120, 1) * 0.018
    body, dome = smooth(0.05, 0.12, e), smooth(0.04, 0.42, e)
    grain, lump = cloud(N, 146, 40, 400, 0.5), cloud(N, 147, 6, 60, 1.1)
    h = body * 0.010 + dome * 0.016 + lump * body * 0.0016 + grain * 0.0004 + r.normal(0, 0.003, 64)[who] * body
    tone, hue = r.normal(0, 0.11, 64)[who], r.random(64)[who]
    c = ramp(hue, [(0, rgb(126, 120, 112)), (0.4, rgb(146, 136, 120)), (0.7, rgb(132, 126, 120)), (1, rgb(150, 139, 121))])
    c = c * (1 + tone + 0.05 * grain + 0.07 * lump)[..., None]
    joint = rgb(148, 141, 128) * (1 + 0.06 * grain)[..., None]
    c = mix(joint, c, body)
    c = mix(c, rgb(96, 102, 74), smooth(1.0, 2.2, cloud(N, 148, 2, 60, 1.1)) * 0.4)
    return dict(colour=c, height=h, rough=0.88 + 0.03 * grain, size=2.0, deep=0.016)


def concrete():
    """Cast concrete: blotches, fine sand, air holes, a few cracks. 2.5 m."""
    grain, blot = cloud(N, 160, 80, 450, 0.3), cloud(N, 161, 1, 30, 1.3)
    f1, _, who = cells(N, 40, 162, 1.0)
    pick = rng(163).random(1600)[who]
    hole = smooth(0.20, 0.10, f1 / (0.4 + pick)) * (pick > 0.93)
    warp = (cloud(N, 164, 3, 30, 1.2) * 0.14, cloud(N, 165, 3, 30, 1.2) * 0.14)
    a, b, _ = cells(N, 3, 166, warp=warp)
    crack = smooth(0.009, 0.002, b - a) * smooth(0.2, 1.0, cloud(N, 167, 1, 4, 1))
    shade = 0.60 + 0.03 * blot + 0.022 * grain - 0.10 * hole - 0.22 * crack
    c = np.stack([shade * 1.02, shade, shade * 0.955], -1)
    c = mix(c, c * rgb(214, 206, 186), smooth(0.5, 2, cloud(N, 168, 2, 60, 1.2)) * 0.6)
    return dict(colour=c, height=blot * 0.0004 + grain * 0.00016 - hole * 0.002 - crack * 0.002, rough=0.86 - 0.03 * blot, size=2.5, deep=0.003)


def asphalt():
    """Old road: grey stones in dark binder, worn paler, with filled cracks. 3 m."""
    f1, f2, who = cells(N, 110, 180, 0.95)
    r = rng(181)
    pick = r.random(12100)[who]
    pebble = smooth(0.52, 0.12, f1 / (0.55 + 0.6 * pick))
    g = r.random(12100)[who]
    st = ramp(g, [(0, rgb(74, 72, 70)), (0.5, rgb(112, 109, 104)), (0.85, rgb(146, 140, 130)), (1, rgb(178, 172, 162))])
    c = mix(rgb(56, 55, 54) * np.ones((N, N, 3)), st, pebble * 0.8)
    wear = cloud(N, 182, 1, 20, 1.3)
    c = c * (1 + 0.07 * wear)[..., None]
    warp = (cloud(N, 183, 3, 40, 1.1) * 0.2, cloud(N, 184, 3, 40, 1.1) * 0.2)
    a, b, _ = cells(N, 3, 185, warp=warp)
    crack = smooth(0.018, 0.005, b - a) * smooth(0.0, 0.9, cloud(N, 186, 1, 4, 1))
    c = mix(c, rgb(34, 33, 32), crack * 0.85)
    dust = smooth(0.4, 2.0, cloud(N, 187, 2, 80, 1.1))
    c = mix(c, rgb(140, 130, 114), dust * 0.35)
    return dict(colour=c, height=pebble * 0.0028 + wear * 0.0006 - crack * 0.005, rough=0.84 - 0.05 * pebble + 0.06 * dust, size=3.0, deep=0.004)


def _pebbles(count, seed, keep):
    f1, f2, who = cells(N, count, seed, 0.95, stretch=0.85)
    pick = rng(seed + 1).random(count * count)[who]
    dome = np.sqrt(np.clip(1 - (f1 / (0.42 + 0.22 * pick)) ** 2, 0, 1)) * smooth(0.0, 0.10, f2 - f1)
    return dome * (pick < keep), rng(seed + 2).random(count * count)[who], pick


def gravel():
    """Compacted gravel path: three sizes of stone in sandy earth. 2 m."""
    grain = cloud(N, 200, 60, 450, 0.3)
    h = cloud(N, 201, 1, 20, 1.3) * 0.0016 + grain * 0.0005
    c = rgb(140, 126, 105) * (1 + 0.09 * grain + 0.05 * cloud(N, 202, 2, 40, 1.1))[..., None]
    tones = [(0, rgb(108, 102, 95)), (0.3, rgb(142, 133, 120)), (0.55, rgb(166, 155, 138)), (0.8, rgb(150, 126, 102)), (1, rgb(196, 188, 174))]
    for count, seed, keep, tall in ((90, 203, 0.85, 0.004), (44, 206, 0.55, 0.008), (22, 209, 0.22, 0.013)):
        d, tone, _ = _pebbles(count, seed, keep)
        m = smooth(0.05, 0.3, d)
        col = ramp(tone, tones) * (0.80 + 0.22 * d + 0.05 * grain)[..., None]
        c, h = mix(c, col, m), h * (1 - m * 0.4) + d * tall
    c = mix(c, c * rgb(196, 186, 168), smooth(0.4, 1.8, cloud(N, 212, 1, 10, 1.2)) * 0.4)
    return dict(colour=c, height=h, rough=0.9 - 0.02 * grain, size=2.0, deep=0.012)


def soil():
    """Dark crumbly garden and field earth with bits of straw and small stones. 2.4 m."""
    lump, grain = cloud(N, 220, 4, 60, 0.9), cloud(N, 221, 40, 420, 0.4)
    d1, t1, _ = _pebbles(60, 222, 0.75)
    d2, t2, _ = _pebbles(28, 226, 0.5)
    h = lump * 0.004 + grain * 0.0007 + d1 * 0.005 + d2 * 0.010
    c = ramp(0.5 + 0.16 * lump + 0.12 * grain + 0.12 * (t1 - 0.5) * (d1 > 0), [(0, rgb(52, 38, 28)), (0.5, rgb(88, 66, 48)), (1, rgb(126, 98, 73))])
    c = c * (0.72 + 0.30 * smooth(-0.004, 0.012, h))[..., None]
    r = rng(230)
    for _ in range(170):
        x, y, a = r.random() * N, r.random() * N, r.random() * np.pi
        stamp(c, mix(rgb(150, 128, 88), rgb(196, 176, 130), r.random()), x, y, 5 + r.random() * 13, 0.9 + r.random() * 0.5, a)
    for _ in range(60):
        s = 2 + r.random() * 5
        stamp(c, mix(rgb(120, 112, 102), rgb(168, 160, 148), r.random()), r.random() * N, r.random() * N, s, s * 0.75, r.random() * 3)
    return dict(colour=c, height=h, rough=0.95 * np.ones((N, N)), size=2.4, deep=0.012)


def grass():
    """Ground under the grass blades: short turf, clover, dry stems and bare spots. 3 m."""
    r = rng(240)
    soil_c = rgb(96, 82, 58) * (1 + 0.12 * cloud(N, 241, 20, 300, 0.5))[..., None]
    c, h = soil_c.copy(), cloud(N, 242, 3, 40, 1) * 0.002
    patch = cloud(N, 243, 5, 22, .8)
    greens = [rgb(66, 88, 36), rgb(84, 106, 46), rgb(104, 122, 58), rgb(72, 96, 46), rgb(132, 134, 78), rgb(150, 142, 92)]
    for layer in range(3):
        for _ in range(15000):
            x, y = r.random() * N, r.random() * N
            if patch[int(y), int(x)] < -2.9 + r.random() * 0.6:
                continue
            k = greens[min(int(r.random() ** 1.5 * 6), 5)] * (0.56 + 0.22 * layer + r.random() * 0.22)
            a = r.random() * np.pi
            _blade(c, h, k, x, y, 6 + r.random() * 9, 1.0 + r.random() * 0.7, a, 0.003 * (layer + 1))
    for _ in range(420):
        x, y, s = r.random() * N, r.random() * N, 2.6 + r.random() * 2
        for q in range(3):
            stamp(c, rgb(88, 116, 56) * (0.8 + r.random() * 0.35), x + np.cos(q * 2.1) * s, y + np.sin(q * 2.1) * s, s, s * 0.85, 0)
    c = c * (1 + 0.03 * patch)[..., None]
    low = np.stack([blur(c[..., k], 60) for k in range(3)], -1)        # evens out the slow changes, or they would show as a grid from afar
    c = c * (low.mean((0, 1)) / low) ** .85
    return dict(colour=c, height=blur(h, 0.7), rough=0.93 * np.ones((N, N)), size=3.0, deep=0.01)


def _blade(c, h, k, x, y, ln, w, a, top):
    """A quick short stroke; far cheaper than a full stamp."""
    n = c.shape[0]
    t = np.linspace(-1, 1, int(ln * 1.6))
    for o in (-0.5, 0.5) if w > 1.3 else (0.0,):
        ix = (x + np.cos(a) * t * ln * 0.5 - np.sin(a) * o + t * t * 2).astype(int) % n
        iy = (y + np.sin(a) * t * ln * 0.5 + np.cos(a) * o).astype(int) % n
        c[iy, ix] = k * (0.78 + 0.3 * (t[:, None] * 0.5 + 0.5))
        h[iy, ix] = top * (0.6 + 0.4 * (1 - t * t))


def cloth(n=512):
    """Plain woven cotton with slubs and slight fading. Tinted. 0.25 m."""
    y, x = np.mgrid[0:n, 0:n].astype(float)
    k = 64
    x2, y2 = x + cloud(n, 260, 2, 30, 1.1) * 0.9, y + cloud(n, 261, 2, 30, 1.1) * 0.9
    a, b = np.sin(x2 / n * 2 * np.pi * k), np.sin(y2 / n * 2 * np.pi * k)
    over = (np.floor(x / n * k * 2) + np.floor(y / n * k * 2)) % 2
    h = np.where(over > 0, np.abs(a), np.abs(b))
    slub = cloud(n, 262, 4, 200, 0.6, (12, 1)) + cloud(n, 263, 4, 200, 0.6, (1, 12))
    fuzz = cloud(n, 264, 60, 250, 0.3)
    shade = 0.70 + 0.11 * h + 0.022 * slub + 0.02 * fuzz + 0.02 * cloud(n, 265, 1, 6, 1)
    return dict(colour=np.stack([shade] * 3, -1), height=h * 0.0004 + slub * 0.00004, rough=0.92 * np.ones((n, n)), size=0.25, deep=0.0006)


def metal(n=512):
    """Used steel and aluminium: fine round-and-round scratches, smudges, dull spots. Tinted. 0.4 m."""
    s1, s2 = cloud(n, 280, 30, 250, 0.3, (24, 1)), smooth(2.0, 3.0, cloud(n, 281, 10, 250, 0.5, (1, 16)) + cloud(n, 282, 10, 250, 0.5, (16, 3)))
    smudge = cloud(n, 283, 1, 20, 1.2)
    spot = smooth(1.9, 2.6, cloud(n, 284, 10, 90, 0.8))
    shade = 0.78 + 0.02 * s1 + 0.03 * smudge - 0.16 * spot + 0.05 * s2
    c = np.stack([shade * 1.005, shade, shade * 0.99], -1)
    ro = 0.36 + 0.05 * s1 + 0.07 * smudge + 0.22 * spot + 0.1 * s2
    return dict(colour=c, height=s1 * 0.000008 - s2 * 0.00003 - spot * 0.00003, rough=ro, metal=0.72 - 0.3 * spot, size=0.4, deep=0.001)


def iron(n=512):
    """Painted steel gone rusty at chips and runs. Paint is tinted, rust keeps its own colour. 0.8 m."""
    base = cloud(n, 300, 2, 100, 1.05)
    chip = smooth(1.75, 1.92, base + 0.25 * cloud(n, 301, 20, 200, 0.6))
    halo = smooth(1.2, 1.9, base)
    run = blur(chip, 1.2, 26)
    run = run / (run.max() + 1e-9)
    grain = cloud(n, 302, 30, 250, 0.4)
    shade = 0.80 + 0.012 * grain + 0.02 * cloud(n, 303, 1, 10, 1.2)
    c = np.stack([shade] * 3, -1)
    rust = ramp(0.5 + 0.2 * grain + 0.2 * cloud(n, 304, 4, 60, 1), [(0, rgb(70, 36, 22)), (0.5, rgb(122, 64, 34)), (1, rgb(168, 98, 52))])
    c = mix(c, rgb(178, 130, 92), np.clip(halo * 0.35 + run * 0.4, 0, 0.6))
    c = mix(c, rust, chip)
    return dict(colour=c, height=-chip * 0.0003 + grain * chip * 0.0002, rough=0.42 + 0.45 * chip + 0.1 * halo, metal=0.0 * chip, size=0.8, deep=0.0008)


def glaze(n=512):
    """Glazed pottery and enamel: near smooth, tiny specks, faint crazing, knife marks. Tinted. 0.3 m."""
    speck = smooth(2.5, 3.2, cloud(n, 320, 30, 220, 0.4))
    wave = cloud(n, 321, 3, 24, 1.3)
    mark = smooth(2.4, 3.2, cloud(n, 322, 10, 250, 0.4, (1, 14)) + 0.3 * wave)
    shade = 0.84 + 0.012 * wave - 0.18 * speck - 0.06 * mark
    c = np.stack([shade, shade * 0.995, shade * 0.98], -1)
    return dict(colour=c, height=wave * 0.00006 - speck * 0.00005, rough=0.17 + 0.03 * wave + 0.2 * speck + 0.25 * mark, size=0.3, deep=0.001)


def weave():
    """Basket and chair cane: over-and-under strips. 0.4 m."""
    n = 512
    y, x = np.mgrid[0:n, 0:n].astype(float)
    k = 16
    x, y = x + cloud(n, 340, 2, 20, 1.1) * 1.4, y + cloud(n, 341, 2, 20, 1.1) * 1.4
    u, v = x / n * k, y / n * k
    iu, iv = np.floor(u).astype(int) % k, np.floor(v).astype(int) % k
    au, av = np.sin((u % 1) * np.pi), np.sin((v % 1) * np.pi)
    over = (iu + iv) % 2 == 0
    h = np.where(over, av ** 0.5 * (0.45 + 0.55 * au), au ** 0.5 * (0.45 + 0.55 * av))
    r = rng(342)
    tone = np.where(over, r.random(k)[iv], r.random(k)[iu])
    fib = np.where(over, cloud(n, 343, 20, 250, 0.5, (14, 1)), cloud(n, 344, 20, 250, 0.5, (1, 14)))
    c = ramp(0.25 + 0.5 * tone + 0.12 * fib, [(0, rgb(132, 96, 58)), (0.5, rgb(178, 138, 88)), (1, rgb(208, 174, 122))])
    c = c * (0.35 + 0.65 * smooth(0.1, 0.75, h))[..., None]
    return dict(colour=c, height=h * 0.0035 + fib * 0.00008, rough=0.72 * np.ones((n, n)), size=0.4, deep=0.003)


def bark():
    """Rough bark, ridges along V. Neutral brown grey, tinted per tree. 1 m around and up."""
    n = 512
    warp = (cloud(n, 360, 2, 40, 1.2, (1, 0.5)) * 0.10, cloud(n, 361, 2, 20, 1.2) * 0.15)
    f1, f2, who = cells(n, 9, 362, 0.9, warp, 2.4)
    e = f2 - f1
    ridge = smooth(0.03, 0.55, e)
    fib = cloud(n, 363, 10, 240, 0.7, (1, 7))
    grain = cloud(n, 364, 40, 250, 0.4)
    h = ridge * 0.016 + fib * 0.0016 + grain * 0.0004
    c = ramp(0.15 + 0.6 * ridge + 0.09 * fib + 0.05 * grain, [(0, rgb(52, 44, 38)), (0.45, rgb(112, 100, 88)), (1, rgb(168, 156, 140))])
    c = mix(c, rgb(112, 122, 88), smooth(0.9, 2.2, cloud(n, 365, 2, 40, 1.1)) * 0.5)
    return dict(colour=c, height=h, rough=0.94 * np.ones((n, n)), size=1.0, deep=0.012)


ALL = dict(plaster=plaster, brick=brick, wood=wood, paint=paint, floor=floor, tile=tile, roof=roof, stone=stone,
           concrete=concrete, asphalt=asphalt, gravel=gravel, soil=soil, grass=grass, cloth=cloth, metal=metal,
           iron=iron, glaze=glaze, weave=weave, bark=bark)


def finish(t):
    """Adds occlusion and packs occlusion, roughness and metal into one image."""
    h = t["height"]
    ao = hollow(h, t["deep"])
    metal_ = t.get("metal", np.zeros_like(h))
    orm = np.stack([ao, np.clip(t["rough"], 0.05, 1), metal_], -1)
    return np.clip(t["colour"], 0, 1), orm, h.shape[1] / t["size"]
