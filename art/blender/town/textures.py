"""All tiling surface textures, painted simply: clear shapes, soft edges, little noise.
Each function returns colour, height (metres), roughness and, if any, metal.
Pale, near-neutral ones (plaster, paint, roof) are tinted by vertex colour on the models."""
import numpy as np
from noise import blur, cells, cloud, hollow, mix, ramp, rgb, rng, smooth, stamp

N = 1024


def grey(shade):
    return np.stack([shade] * 3, -1)


def blocks(nx, ny, gap, seed, shift=0.5, corner=9.0, wob=0.0):
    """Rounded blocks in rows. Returns distance in from the edge (px), who each pixel belongs to, and place inside (0-1)."""
    y, x = np.mgrid[0:N, 0:N].astype(float)
    if wob:
        x, y = x + cloud(N, seed, 2, 9, 1.2) * wob, y + cloud(N, seed + 1, 2, 9, 1.2) * wob
    bw, bh = N / nx, N / ny
    row = np.floor(y / bh).astype(int) % ny
    u = x / bw + shift * (row % 2)
    who = row * nx + np.floor(u).astype(int) % nx
    fx, fy = u % 1, y / bh % 1
    qx, qy = np.abs(fx - .5) * bw - (bw / 2 - gap - corner), np.abs(fy - .5) * bh - (bh / 2 - gap - corner)
    out = np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - corner
    return -out, who, fx, fy


def plaster():
    """Hand-smoothed wall: broad soft waves and brush dabs, nothing else. 2.4 m."""
    wave, dab = cloud(N, 1, 1, 7, 1.4), cloud(N, 2, 5, 26, 1.1, (1, 0.6))
    c = grey(0.84 + 0.006 * wave + 0.005 * dab) * (1.005, 1, 0.985)
    return dict(colour=c, height=wave * 0.0008 + dab * 0.0004, rough=0.80 + 0.02 * dab, size=2.4, deep=0.02)


def brick():
    """Chunky rounded bricks, 5 long by 12 courses. 1.8 m."""
    r = rng(20)
    e, who, fx, fy = blocks(5, 12, 7, 21, corner=13, wob=2.2)
    body, dome = smooth(-1, 3, e), smooth(0, 22, e)
    tone, hue = r.normal(0, 1, 60)[who], r.random(60)[who]
    c = ramp(hue, [(0, rgb(186, 92, 66)), (0.5, rgb(204, 112, 78)), (0.85, rgb(218, 134, 96)), (1, rgb(170, 84, 70))])
    c = c * (1 + 0.035 * tone + 0.03 * cloud(N, 27, 3, 20, 1.2))[..., None]
    joint = rgb(232, 214, 186) * (1 + 0.02 * cloud(N, 29, 3, 30, 1))[..., None]
    return dict(colour=mix(joint, c, body), height=body * 0.004 + dome * 0.008, rough=0.78 + 0.08 * (1 - body), size=1.8, deep=0.014)


def _grain(n, seed, lines=6, bend=1.0):
    """Wood figure along U: a few broad lines that wander, as if drawn with a brush."""
    y = np.mgrid[0:n, 0:n][0] / n
    v = y + cloud(n, seed, 1, 3, 1.4, (1, 1.2)) * 0.035 * bend
    rings = np.sin(v * 2 * np.pi * lines + cloud(n, seed + 1, 1, 6, 1.4, (3, 1)) * 1.1) * 0.5 + 0.5
    fine = np.sin(v * 2 * np.pi * lines * 3 + cloud(n, seed + 2, 1, 9, 1.4, (3, 1)) * 1.4) * 0.5 + 0.5
    return smooth(0.35, 1.0, rings), fine


def wood():
    """Warm oiled timber with a simple drawn grain. 1 m."""
    big, fine = _grain(N, 40, 5, .8)
    t = 0.64 - 0.19 * big - 0.05 * fine + 0.05 * cloud(N, 45, 1, 5, 1.3, (2, 1))
    c = ramp(t, [(0.1, rgb(150, 92, 50)), (0.45, rgb(186, 126, 76)), (0.8, rgb(212, 156, 102))])
    return dict(colour=c, height=-big * 0.0005 - fine * 0.00015, rough=0.56 + 0.06 * big, size=1.0, deep=0.004)


def paint():
    """Thick clean paint with faint brush lines along U. Tinted. 1.6 m."""
    brush = cloud(N, 61, 6, 70, 1.0, (14, 1))
    c = grey(0.85 + 0.010 * brush + 0.012 * cloud(N, 65, 1, 6, 1.2))
    return dict(colour=c, height=brush * 0.00022, rough=0.48 + 0.03 * brush, size=1.6, deep=0.004)


def floor():
    """Wide rounded floorboards along U, 0.25 m. 2 m."""
    r = rng(80)
    e, who, fx, fy = blocks(2, 8, 2.2, 81, shift=0.37, corner=7)
    y, x = np.mgrid[0:N, 0:N]
    big, fine = _grain(N, 82, 7, 1.0)
    iy, ix = (y + r.integers(0, N, 16)[who]) % N, (x + r.integers(0, N, 16)[who]) % N
    big, fine = big[iy, ix], fine[iy, ix]
    t = 0.62 - 0.15 * big - 0.04 * fine + r.normal(0, 0.07, 16)[who]
    c = ramp(t, [(0.1, rgb(150, 96, 56)), (0.45, rgb(190, 132, 82)), (0.85, rgb(216, 162, 108))])
    body = smooth(-1.2, 2.2, e)
    c = mix(rgb(104, 64, 40), c, body)
    return dict(colour=c, height=body * 0.0022 + smooth(0, 14, e) * 0.0016 - big * 0.0003, rough=0.44 + 0.05 * big + 0.2 * (1 - body), size=2.0, deep=0.004)


def tile():
    """Plump glazed square tiles, 0.15 m. Tinted. 1.2 m."""
    r = rng(100)
    e, who, fx, fy = blocks(8, 8, 3.2, 101, shift=0, corner=16, wob=.8)
    body, dome = smooth(-1, 2.5, e), smooth(0, 26, e)
    c = grey(0.83 + r.normal(0, 0.022, 64)[who] + 0.02 * dome)
    c = mix(rgb(214, 204, 186), c, body)
    return dict(colour=c, height=body * 0.0016 + dome * 0.0030, rough=mix(0.8 * np.ones((N, N)), 0.17 + 0.02 * cloud(N, 106, 2, 12, 1.2), body), size=1.2, deep=0.005)


def roof():
    """Round-ended clay tiles, 6 across and 6 rows, each a little different. Tinted. 2 m."""
    r = rng(120)
    nx, ny = 6, 6
    y, x = np.mgrid[0:N, 0:N].astype(float)
    x, y = x + cloud(N, 121, 2, 9, 1.2) * 2.4, y + cloud(N, 122, 2, 9, 1.2) * 2.6
    v = y / (N / ny)
    row, fy = np.floor(v).astype(int), v % 1
    u = x / (N / nx) + (row % 2) * 0.5
    foot = 1 - 0.36 * np.abs(2 * (u % 1) - 1) ** 2.6
    under = fy > foot                                  # past the round end the next row shows
    row2, u2 = np.where(under, row + 1, row), np.where(under, x / (N / nx) + ((row + 1) % 2) * 0.5, u)
    fy2 = np.where(under, fy - 1, fy)
    who = (row2 % ny) * nx + np.floor(u2).astype(int) % nx
    fx = u2 % 1
    end = 1 - 0.36 * np.abs(2 * fx - 1) ** 2.6
    lip = smooth(0.0, 0.07, end - fy2)                 # soft rounded edge at the round end
    side = smooth(0.0, 0.05, np.minimum(fx, 1 - fx))
    h = (fy2 + 0.4) * 0.020 + 0.006 * np.sqrt(np.clip(1 - (2 * fx - 1) ** 2, 0, 1)) - (1 - lip) * 0.006 - (1 - side) * 0.004
    shade = 0.80 + r.normal(0, 0.045, 36)[who] + 0.012 * cloud(N, 125, 2, 14, 1.2)
    dark = smooth(-0.36, 0.16, fy2 - 0.10)
    shade = shade * (0.62 + 0.38 * dark) * (0.90 + 0.10 * side) + 0.05 * smooth(0.10, 0.02, end - fy2) * lip
    hue = r.normal(0, 0.018, 36)[who]
    return dict(colour=np.stack([shade * (1 + hue), shade, shade * (1 - hue)], -1), height=h, rough=0.70 * np.ones((N, N)), size=2.0, deep=0.022)


def stone():
    """Plump field stones in pale mortar. 2 m."""
    warp = (cloud(N, 141, 2, 8, 1.3) * 0.08, cloud(N, 142, 2, 8, 1.3) * 0.08)
    f1, f2, who = cells(N, 7, 143, 0.62, warp, 0.8)
    r = rng(144)
    e = f2 - f1
    body, dome = smooth(0.05, 0.12, e), smooth(0.04, 0.60, e)
    c = ramp(r.random(49)[who], [(0, rgb(158, 150, 146)), (0.35, rgb(184, 170, 150)), (0.7, rgb(170, 164, 158)), (1, rgb(198, 180, 154))])
    c = c * (0.93 + 0.10 * dome + r.normal(0, 0.05, 49)[who] + 0.02 * cloud(N, 147, 3, 24, 1.2))[..., None]
    c = mix(rgb(206, 192, 168), c, body)
    return dict(colour=c, height=body * 0.010 + np.sqrt(dome) * 0.020, rough=0.84 * np.ones((N, N)), size=2.0, deep=0.03)


def concrete():
    """Smooth pale cast stone with soft clouds. 2.5 m."""
    blot, dab = cloud(N, 161, 1, 9, 1.3), cloud(N, 162, 6, 30, 1.2)
    c = grey(0.70 + 0.016 * blot + 0.010 * dab) * (1.025, 1, 0.95)
    return dict(colour=c, height=blot * 0.0006 + dab * 0.0005, rough=0.82 + 0.02 * dab, size=2.5, deep=0.02)


def asphalt():
    """Smooth blue-grey road with soft worn clouds and a few pale specks. 3 m."""
    wear, dab = cloud(N, 182, 1, 9, 1.3), cloud(N, 183, 8, 40, 1.1)
    f1, _, who = cells(N, 34, 180, 0.95)
    speck = smooth(0.17, 0.10, f1) * (rng(181).random(1156)[who] > .55)
    c = rgb(112, 114, 124) * (1 + 0.030 * wear + 0.022 * dab + 0.13 * speck)[..., None]
    return dict(colour=c, height=dab * 0.0005 + speck * 0.0012, rough=0.86 - 0.02 * wear, size=3.0, deep=0.02)


def _pebbles(count, seed, keep, big=0.40):
    f1, f2, who = cells(N, count, seed, 0.9, stretch=0.85)
    pick = rng(seed + 1).random(count * count)[who]
    dome = np.sqrt(np.clip(1 - (f1 / (big * (.6 + .5 * pick / keep))) ** 2, 0, 1)) * smooth(0.0, 0.10, f2 - f1)
    return dome * (pick < keep), rng(seed + 2).random(count * count)[who]


def gravel():
    """Sandy path with round pebbles pressed in. 2 m."""
    dab = cloud(N, 200, 4, 30, 1.2)
    h = dab * 0.0010
    c = rgb(226, 200, 154) * (1 + 0.026 * dab)[..., None]
    for count, seed, keep, tall in ((26, 206, 0.34, 0.006), (13, 209, 0.24, 0.010)):
        d, tone = _pebbles(count, seed, keep)
        col = ramp(tone, [(0, rgb(196, 178, 152)), (0.5, rgb(238, 220, 186)), (1, rgb(206, 184, 164))]) * (0.90 + 0.12 * d)[..., None]
        c, h = mix(c, col, smooth(0.05, 0.4, d)), h + d * tall
    return dict(colour=c, height=h, rough=0.86 * np.ones((N, N)), size=2.0, deep=0.016)


def soil():
    """Rich crumbly earth in soft round lumps. 2.4 m."""
    lump = cloud(N, 220, 3, 22, 1.1)
    d1, t1 = _pebbles(24, 222, 0.8, .55)
    d2, t2 = _pebbles(12, 226, 0.45, .5)
    h = lump * 0.004 + d1 * 0.008 + d2 * 0.014
    t = 0.38 + 0.08 * lump + 0.28 * d1 + 0.22 * d2 + 0.12 * (t1 - .5)
    c = ramp(t, [(0, rgb(92, 56, 36)), (0.5, rgb(134, 88, 56)), (1, rgb(172, 120, 80))])
    return dict(colour=c, height=h, rough=0.92 * np.ones((N, N)), size=2.4, deep=0.02)


def grass():
    """Short soft lawn painted in broad dabs of three greens. 3 m."""
    r = rng(240)
    c = rgb(116, 172, 62) * np.ones((N, N, 3))
    h = np.zeros((N, N))
    greens = [rgb(104, 164, 56), rgb(126, 184, 68), rgb(144, 198, 80), rgb(112, 174, 64)]
    for layer in range(3):
        for _ in range(3400):
            k = greens[int(r.random() * 4)] * (0.90 + 0.05 * layer + r.random() * 0.06)
            _blade(c, h, k, r.random() * N, r.random() * N, 16 + r.random() * 20, 3.0 + r.random() * 2.5, np.pi / 2 + (r.random() - .5) * 1.5, 0.004 * (layer + 1))
    c = np.stack([blur(c[..., k], 0.9) for k in range(3)], -1)
    low = np.stack([blur(c[..., k], 60) for k in range(3)], -1)        # evens out the slow changes, or they would show as a grid from afar
    c = c * (low.mean((0, 1)) / low) ** .85
    return dict(colour=c, height=blur(h, 1.4), rough=0.90 * np.ones((N, N)), size=3.0, deep=0.02)


def _blade(c, h, k, x, y, ln, w, a, top):
    """One short brush stroke, wide at the foot and pointed at the tip."""
    r = int(ln) + 3
    yy, xx = np.mgrid[-r:r + 1, -r:r + 1]
    t = (xx * np.cos(a) - yy * np.sin(a)) / ln + .5
    s = np.abs(xx * np.sin(a) + yy * np.cos(a))
    m = smooth(1.0, -0.6, s - w * np.clip(1 - t, 0, 1) ** .6) * (t > 0) * (t < 1)
    iy, ix = (yy + int(y)) % N, (xx + int(x)) % N
    c[iy, ix] = mix(c[iy, ix], k * (0.92 + 0.14 * np.clip(t, 0, 1))[..., None], m)
    h[iy, ix] = mix(h[iy, ix], top * (0.5 + 0.5 * np.clip(t, 0, 1)), m)


def cloth(n=512):
    """Thick soft cotton with a big plain weave. Tinted. 0.25 m."""
    y, x = np.mgrid[0:n, 0:n].astype(float)
    k = 20
    a, b = np.abs(np.sin(x / n * np.pi * k)), np.abs(np.sin(y / n * np.pi * k))
    over = (np.floor(x / n * k) + np.floor(y / n * k)) % 2
    h = blur(np.where(over > 0, a ** .6, b ** .6), 1.5)
    c = grey(0.78 + 0.07 * h + 0.012 * cloud(n, 265, 1, 6, 1))
    return dict(colour=c, height=h * 0.0007, rough=0.92 * np.ones((n, n)), size=0.25, deep=0.003)


def metal(n=512):
    """Clean satin steel with a soft sheen. Tinted. 0.4 m."""
    s1, smudge = cloud(n, 280, 8, 90, 0.8, (18, 1)), cloud(n, 283, 1, 6, 1.2)
    return dict(colour=grey(0.82 + 0.008 * s1 + 0.012 * smudge), height=s1 * 0.000006, rough=0.30 + 0.02 * s1 + 0.03 * smudge, metal=0.70 + 0 * s1, size=0.4, deep=0.001)


def iron(n=512):
    """Thick smooth paint on metal. Tinted. 0.8 m."""
    soft = cloud(n, 303, 1, 10, 1.2)
    return dict(colour=grey(0.84 + 0.012 * soft), height=soft * 0.00015, rough=0.40 + 0.02 * soft, metal=0.0 * soft, size=0.8, deep=0.004)


def glaze(n=512):
    """Shiny enamel and pottery, very slightly uneven. Tinted. 0.3 m."""
    wave = cloud(n, 321, 2, 8, 1.3)
    return dict(colour=grey(0.86 + 0.008 * wave) * (1, .996, .985), height=wave * 0.00010, rough=0.15 + 0.015 * wave, size=0.3, deep=0.003)


def weave():
    """Fat over-and-under basket strips. 0.4 m."""
    n, k = 512, 8
    y, x = np.mgrid[0:n, 0:n].astype(float)
    u, v = x / n * k, y / n * k
    iu, iv = np.floor(u).astype(int) % k, np.floor(v).astype(int) % k
    au, av = np.sin((u % 1) * np.pi), np.sin((v % 1) * np.pi)
    over = (iu + iv) % 2 == 0
    h = np.where(over, av ** 0.5 * (0.45 + 0.55 * au), au ** 0.5 * (0.45 + 0.55 * av))
    r = rng(342)
    tone = np.where(over, r.random(k)[iv], r.random(k)[iu])
    c = ramp(0.3 + 0.5 * tone, [(0, rgb(190, 136, 78)), (0.5, rgb(216, 164, 100)), (1, rgb(236, 192, 128))])
    c = c * (0.55 + 0.45 * smooth(0.1, 0.7, h))[..., None]
    return dict(colour=c, height=h * 0.006, rough=0.66 * np.ones((n, n)), size=0.4, deep=0.006)


def bark():
    """Broad rounded ridges along V. Tinted per tree. 1 m around and up."""
    n = 512
    warp = (cloud(n, 360, 1, 6, 1.3, (1, 0.5)) * 0.16, cloud(n, 361, 1, 6, 1.3) * 0.15)
    f1, f2, who = cells(n, 5, 362, 0.8, warp, 2.6)
    ridge = smooth(0.02, 0.75, f2 - f1)
    c = ramp(0.2 + 0.7 * ridge, [(0, rgb(116, 98, 84)), (0.4, rgb(166, 148, 130)), (1, rgb(200, 182, 162))])
    return dict(colour=c, height=np.sqrt(ridge) * 0.022, rough=0.90 * np.ones((n, n)), size=1.0, deep=0.02)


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
