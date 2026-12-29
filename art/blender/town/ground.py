"""Open ground: mown lawns with wear, and the town's roads, paths, kerbs and puddles."""
import math
import numpy as np
from kit import SIZE, _soft


def patchy(x, z):
    """0 to 1: where feet have worn the grass thin."""
    return min(max(.5 + .8 * _soft((x * .55 + 4, 0, z * .60)) + .35 * _soft((x * 1.7, 2, z * 1.5)), 0), 1)


def turf(p, x0, x1, z0, z1, quiet=False, y=-.012, step=1.0):
    """Short grass; stripes from mowing, and bare soil in front of the goals unless `quiet`."""
    nx, nz = round((x1 - x0) / step), round((z1 - z0) / step)

    def col(u, v):
        x, z = x0 + (x1 - x0) * u, z0 + (z1 - z0) * v
        k = 1.02 + .05 * math.sin(z * 2.1) - .10 * patchy(x, z)
        c = np.array([1.0, 1.02, .92]) * k
        if not quiet:
            w = max(math.exp(-(((abs(x) - 8.6) / 1.3) ** 2 + ((z - 2.2) / 1.5) ** 2)), .6 * math.exp(-((x / 1.6) ** 2 + ((z - 2.2) / 1.4) ** 2)), .5 * math.exp(-((x / .9) ** 2 + ((z + 8.8) / 1.8) ** 2)))
            c = c * (1 - w) + np.array([.80, .62, .52]) * w
        return np.clip(c, 0, 1)
    edge = lambda u, v: min(u, 1 - u, v, 1 - v) < 1e-6
    p.grid(lambda u, v: (x0 + (x1 - x0) * u, y - (.02 if edge(u, v) else 0), z0 + (z1 - z0) * v), nx, nz, "grass", None, uv=lambda u, v: ((x0 + (x1 - x0) * u) / SIZE["grass"], (z0 + (z1 - z0) * v) / SIZE["grass"]), flip=True, col=col)


# --- the whole town's ground -----------------------------------------------------------------
NAMES = ["ground"]
HALF_X, HALF_Z, STEP = 124, 84, 4
GRASS, ROAD, PATH = -.030, -.006, -.010
ROAD_X, ROAD_Z = (-47.0, 47.0), 2.3
# x, end z, width, what it is made of
SPURS = {"home": (-36, -8.85, 1.3, "flags"), "house_1": (-16, -8.6, 1.3, "gravel"), "house_2": (4, -8.6, 1.3, "brick"), "clinic": (26, -8.5, 2.0, "concrete"), "house_3": (-32, 9.0, 1.3, "gravel"),
         "house_4": (-12, 8.8, 1.3, "flags"), "market": (14, 12.9, 9.0, "gravel"), "tea_stall": (36, 9.0, 1.8, "brick"), "green": (-22, 22.2, 1.6, "soil"), "cemetery": (44, -19.2, 1.5, "gravel")}

# other ways: points, width, material, colour, height above the grass paths' level
TRACKS = [([(-52.2, 0), (-46.8, 0)], 2.6, "gravel", (240, 212, 156), .012), ([(46.8, 0), (49.3, 0)], 2.6, "soil", (214, 164, 112), .012),
          ([(-46, 3.6), (-40, 6), (-37.5, 12), (-38, 20), (-34, 24)], .7, "soil", (214, 170, 116), .008),       # a short cut people have worn
          ([(-1.6, 2.85), (-2.8, 6.4)], 1.5, "gravel", (240, 212, 156), .012)]


def tone(x, z):
    """Slow changes of green over the fields, so the grass never repeats to the eye."""
    a, b = _soft((x * .043, 0, z * .051)), _soft((x * .13 + 7, 1, z * .15))
    k = min(max(.55 + .75 * a + .45 * b, 0), 1)                 # deep green hollows, sunlit yellow-green rises
    return np.array([.66, .84, .74]) * (1 - k) + np.array([1.0, 1.0, .84]) * k


def ground(m):
    g = m.part("grass", shade=False)
    P, C, F = [], [], []
    nx, nz = 2 * HALF_X // STEP, 2 * HALF_Z // STEP
    for i in range(nx + 1):
        for j in range(nz + 1):
            x, z = -HALF_X + i * STEP, -HALF_Z + j * STEP
            P.append((x, GRASS, z)); C.append(tone(x, z))
    for i in range(nx):
        for j in range(nz):
            x, z = -HALF_X + (i + .5) * STEP, -HALF_Z + (j + .5) * STEP
            if abs(x + 64) < 12 and abs(z) < 12:        # the pond brings its own ground
                continue
            k = i * (nz + 1) + j
            F.append([k, k + 1, k + nz + 2, k + nz + 1])
    s = SIZE["grass"]
    g.add(P, [(0, 1, 0)] * len(P), [(p[0] / s, p[2] / s) for p in P], F, "grass", np.array(C))
    hills(m)
    road(m)
    for n, spur in SPURS.items():
        path(m.part("paths", shade=False), n, *spur)
    from places import path_patch
    for i, (pts, wide, mat, colour, lift) in enumerate(TRACKS):
        path_patch(m.part("paths"), pts, wide, mat, colour, PATH + lift, 5 + i)
    puddles(m)
    for x0, x1, z0, z1 in ((-HALF_X, -76, -HALF_Z, HALF_Z), (-52, HALF_X, -HALF_Z, HALF_Z), (-76, -52, -HALF_Z, -12), (-76, -52, 12, HALF_Z)):
        m.solid(((x0 + x1) / 2, -.5, (z0 + z1) / 2), (x1 - x0, 1, z1 - z0), tag="Land")        # level all over; the pond has its own bed
    m.note(ends={"kerb": 90.0}, hidden=["puddles"], no_shadow=["grass", "hills", "road", "paths"])


RINGS = [0, 14, 34, 60, 95, 140, 200]


def hill(a, r):
    """A point on the hills: angle, and how far out counted in rings (fractions allowed)."""
    c, s_ = math.cos(a), math.sin(a)
    out = float(np.interp(r, range(len(RINGS)), RINGS))
    d = min(HALF_X / max(abs(c), 1e-6), HALF_Z / max(abs(s_), 1e-6)) + out
    lift = (out / 200) ** 1.3 * 30 * (.65 + .55 * _soft((c * 3.1, 0, s_ * 3.1)) + .25 * _soft((c * 9, 2, s_ * 9)))
    return np.array([c * d, GRASS + (max(lift, .2) if r else 0), s_ * d])


def hills(m):
    """Low hills all round, so the town never ends in a straight line."""
    h = m.part("hills", shade=False)
    n = 96
    rings, spot = RINGS, lambda i, r: hill(i / n * 2 * math.pi, r)
    P, C, F = [], [], []
    for r in range(len(rings)):
        for i in range(n):
            p = spot(i, r)
            P.append(p)
            k = r / len(rings)
            C.append(tone(p[0], p[2]) * (1 - .25 * k) * (1 - .10 * k, 1, 1 + .08 * k))
    P = np.array(P)
    for r in range(len(rings) - 1):
        F += [[r * n + i, r * n + (i + 1) % n, (r + 1) * n + (i + 1) % n, (r + 1) * n + i] for i in range(n)]
    N = np.zeros_like(P)
    for a, b, c, d in F:
        w = np.cross(P[b] - P[a], P[d] - P[a])
        w = w if w[1] > 0 else -w
        for k in (a, b, c, d):
            N[k] += w / np.linalg.norm(w)
    N[:n] = (0, 1, 0)
    s = SIZE["grass"]
    h.add(P, N, [(p[0] / s, p[2] / s) for p in P], F, "grass", np.clip(np.array(C), 0, 1))


def road(m):
    r = m.part("road", shade=False)
    (x0, x1), w = ROAD_X, ROAD_Z
    q = np.random.default_rng(6)
    patches = [(x0 + 5 + (x1 - x0 - 10) * q.random(), (q.random() - .5) * 2.6, .7 + 1.1 * q.random(), .4 + .5 * q.random()) for _ in range(9)]

    def col(u, v):
        x, z = x0 + (x1 - x0) * u, -w + 2 * w * v
        k = .92 + .10 * _soft((x * .35, 0, z * .8)) - .20 * (abs(z) / w) ** 6 - .10 * math.exp(-((abs(z) - .85) / .30) ** 2)
        return np.clip(np.array([1.0, .985, .955]) * k, 0, 1)
    s = SIZE["asphalt"]
    r.grid(lambda u, v: (x0 + (x1 - x0) * u, ROAD + .004 * (1 - (2 * v - 1) ** 2), -w + 2 * w * v), 188, 12, "asphalt", None, uv=lambda u, v: ((x0 + (x1 - x0) * u) / s, (-w + 2 * w * v) / s), flip=True, col=col)
    for x, z, a, b in patches:              # mended places, newer and darker
        n = 9
        ring = [(x + a * (.9 + .2 * q.random()) * np.sign(math.cos(t)) * abs(math.cos(t)) ** .5, ROAD + .008, z + b * (.9 + .2 * q.random()) * np.sign(math.sin(t)) * abs(math.sin(t)) ** .5) for t in np.arange(n) / n * 2 * math.pi]
        pts = [(x, ROAD + .009, z)] + ring
        r.add(pts, [(0, 1, 0)] * (n + 1), [(p[0] / s + .3, p[2] / s + .4) for p in pts], [[0, 1 + (i + 1) % n, 1 + i] for i in range(n)], "asphalt", np.array([[.70, .70, .70]] * (n + 1)))
    k = m.part("kerb")
    gaps = {1: [], -1: []}
    for x, z, wide, kind in SPURS.values():
        gaps[1 if z > 0 else -1].append((x - wide / 2 - .2, x + wide / 2 + .2))
    for side in (1, -1):
        L = .92
        for i in range(int((x1 - x0) / L)):
            x = x0 + (i + .5) * L
            drop = any(a < x < b for a, b in gaps[side])
            h = .012 if drop else .050 + .008 * q.random()
            k.box((x, h - .06, side * (w + .07 + .008 * q.random())), (L - .012, .12, .14), "stone", np.array((250, 238, 214)) * (.90 + .12 * q.random()), .022 if not drop else 0, yaw=(q.random() - .5) * .8, skip=("-y",))
    f = m.part("footway", shade=False)              # flagged footway along the houses' side
    for i in range(int((x1 - x0) / 1.0)):
        x = x0 + (i + .5) * 1.0
        for j in range(2):
            c = np.array((255, 220, 170)) * (.88 + .14 * q.random())
            y = .004 + .006 * q.random()
            f.box((x + (.5 if j else 0), y - .03, -w - .14 - .33 - .64 * j), (.988, .06, .632), "concrete", c, 0, skip=("-y",))
    f.panel((x0, -.012, -w - 1.42), (x1 - x0, 0, 0), (0, 0, 1.30), (0, 1, 0), "concrete", (206, 176, 132), step=4)
    for x, side in ((-26, 1), (-7, -1), (10, -1), (31, 1), (-43, -1)):          # drains
        k.box((x, ROAD + .004, side * (w - .16)), (.44, .012, .30), "iron", (66, 64, 82), 0)
        for e in range(7):
            k.box((x - .18 + e * .06, ROAD + .012, side * (w - .16)), (.022, .006, .24), "plain", (38, 42, 46), 0, vary=0)


def path(p, name, x, end, wide, kind):
    """One path from the road to a door."""
    from places import path_patch
    side = 1 if end > 0 else -1
    z0 = side * (ROAD_Z + (.45 if side > 0 else 1.40))
    seed = abs(x) * .7
    q = np.random.default_rng(int(abs(x) * 10))
    if kind in ("gravel", "soil"):
        pts = [(x, z0), (x + .12, z0 + (end - z0) * .35), (x - .10, z0 + (end - z0) * .7), (x, end)]
        path_patch(p, pts, wide * 1.08, kind, (240, 212, 156) if kind == "gravel" else (214, 170, 116), PATH + .012, seed)
        return
    p.panel((x - wide / 2 - .06, PATH - .006, min(z0, end)), (wide + .12, 0, 0), (0, 0, abs(end - z0)), (0, 1, 0), "soil", (176, 149, 105), step=1.2)
    if kind == "concrete":
        n = round(abs(end - z0) / 1.5)
        for i in range(n):
            p.box((x, PATH - .02, z0 + (end - z0) * (i + .5) / n), (wide, .05, abs(end - z0) / n - .014), "concrete", np.array((244, 238, 224)) * (.92 + .14 * q.random()), 0, skip=("-y",))
    elif kind == "flags":
        z = 0
        while z < abs(end - z0) - .04:
            d = min(.44 + .22 * q.random(), abs(end - z0) - z)
            cut = (.38 + .26 * q.random()) * wide
            for a, b in ((0, cut), (cut, wide)):
                p.box((x - wide / 2 + (a + b) / 2, PATH - .022 + .006 * q.random(), z0 + side * (z + d / 2)), (b - a - .025, .05, d - .025), "stone", np.array((255, 222, 172)) * (.86 + .16 * q.random()), 0, yaw=(q.random() - .5) * 2, skip=("-y",))
            z += d
    else:
        L, n = abs(end - z0), int(abs(end - z0) / .24)
        for i in range(n):
            for j in range(int(wide / .45) + 1):
                a = max(-wide / 2, -wide / 2 + (j - .5 * (i % 2)) * .45); b = min(wide / 2, -wide / 2 + (j + 1 - .5 * (i % 2)) * .45)
                if b - a > .06:
                    p.box((x + (a + b) / 2, PATH - .022 + .005 * q.random(), z0 + side * L * (i + .5) / n), (b - a - .012, .05, L / n - .012), "brick", np.array((238, 140, 98)) * (.82 + .24 * q.random()), 0, skip=("-y", "+x", "-x"), vary=.1)


def puddles(m):
    """Standing water at the low edges; the game shows this part when it rains."""
    w = m.part("puddles", shade=False)
    q = np.random.default_rng(77)
    spots = [(-41, 1.75, 1.6, .42), (-28, -1.8, 1.9, .38), (-19.5, 1.7, 1.2, .45), (-9, -1.75, 2.1, .42), (1, 1.8, 1.5, .36), (11, 1.5, 1.1, .6), (19, -1.75, 1.7, .4), (29, 1.75, 1.4, .42), (39, -1.6, 1.8, .5), (-49.5, .4, 1.0, .6), (47.8, -.5, .9, .5), (12.6, 5.2, .9, .6), (-22.2, 12.5, .5, 1.0), (43.9, -8, .5, .9), (-15.8, -5.6, .42, .7)]
    for x, z, a, b in spots:
        n = 32
        ph = q.random() * 6
        y = PATH + .013 if abs(x) > 47.2 or abs(z) > 3 else ROAD + .007
        ring = [(x + a * math.cos(t) * (1 + .18 * math.sin(2 * t + ph) + .05 * math.sin(3 * t + ph)), y, z + b * math.sin(t) * (1 + .15 * math.sin(3 * t + ph) + .05 * math.sin(4 * t))) for t in np.arange(n) / n * 2 * math.pi]
        pts = [(x, y, z)] + ring
        w.add(pts, [(0, 1, 0)] * (n + 1), [(p[0] / 3, p[2] / 3) for p in pts], [[0, 1 + (i + 1) % n, 1 + i] for i in range(n)], "water", np.full((n + 1, 3), .45))


def build(name):
    from kit import Model
    m = Model(name)
    ground(m)
    m.light = dict(near=.3, far=1.0, rays=16, strength=.6, room=0, ground=True)
    return m
