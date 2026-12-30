"""Bigger loose furnishings used in several houses."""
import math
import numpy as np
from furniture import BLACK, DARK, STEEL, WOOD, picture
from atlases import DECOR
from kit import cell, tint, turn


def calendar(p, at, yaw=0.0, name="hills"):
    p.push(at, yaw=yaw)
    c = cell(DECOR.index(name))
    p.grid(lambda u, v: ((u - .5) * .24, v * .18, .002), 1, 1, "decor", uv=lambda u, v: c(u, v))
    p.box((0, -.12, .002), (.24, .22, .004), "plain", (255, 248, 232), 0)
    for i in range(12):
        p.box((-.084 + (i % 4) * .056, -.055 - (i // 4) * .060, .0045), (.040, .042, .002), "plain", (196, 192, 182) if i > 4 else (240, 110, 84), 0)
    p.pop()


def armchair(m, name, at, yaw, colour, cushion=(196, 140, 72), wide=.70):
    p = m.part(name, at)
    p.push(at, yaw=yaw)
    p.pillow((0, .27, 0), (wide, .22, .66), "cloth", colour, power=6, nu=14, nv=4)
    seats = 1 if wide < 1 else 2
    sw = (wide - .16) / seats
    for i in range(seats):
        x = (i - (seats - 1) / 2) * sw
        p.pillow((x, .43, .05), (sw, .17, .58), "cloth", np.minimum(np.array(colour) * 1.06, 255), power=4, sag=.03, nu=14, nv=5)
        p.pillow((x, .68, -.27), (sw + .06, .66, .20), "cloth", colour, power=4.5, nu=14, nv=6, pitch=-10)
    for s in (-1, 1):
        p.pillow((s * (wide / 2 - .01), .45, .0), (.15, .32, .68), "cloth", colour, power=4, nu=14)
        for z in (-.25, .27):
            p.cyl((s * (wide / 2 - .06), 0, z), (s * (wide / 2 - .07), .17, z), .017, "wood", DARK, n=8, r2=.024)
    p.pillow((wide * .1, .60, -.10), (.36, .34, .12), "cloth", cushion, power=2.6, yaw=8, pitch=-18)
    p.pop()
    m.solid((at[0], .3, at[2]), (wide + .08, .6, .72), yaw=yaw, tag="armchair")


def guitar(p, at, yaw=0.0, lean=-9, colour=(236, 160, 78)):
    """Stands on its end, leaning on whatever is behind it."""
    p.push(at, yaw=yaw, pitch=lean)

    def outline(t):
        y = -math.cos(t) * .245
        w = .185 * math.sin(t) ** .62 * (1 - .20 * math.exp(-((y - .035) / .075) ** 2)) * (1 - .14 * min(max(y, 0) / .1, 1))
        return w, y + .26
    n = 18
    half = [outline(math.pi * i / n) for i in range(n + 1)]
    pts = half + [(-w, y) for w, y in half[::-1][1:-1]]
    k = len(pts)
    faces = [[0, 1, k - 1]] + [[i, i + 1, k - 1 - i, k - i] for i in range(1, n - 1)] + [[n - 1, n, n + 1]]
    for z, s, c in ((.092, 1, colour), (.0, -1, (120, 70, 42))):
        p.add([(x, y, z) for x, y in pts], [(0, 0, s)] * k, [(y * 1.3, x * 1.3) for x, y in pts], faces, "wood", tint("wood", c))
    q, P, N, U, F = pts + pts[:1], [], [], [], []
    for i, (x, y) in enumerate(q):
        a, b = np.array(q[i - 1 if i else k - 1]), np.array(q[i + 1 if i < k else 1])
        t = b - a
        for z in (0, .092):
            P.append((x, y, z)); N.append((t[1], -t[0], 0)); U.append((i * .05, z * 3))
        if i:
            F.append([2 * i - 2, 2 * i, 2 * i + 1, 2 * i - 1])
    p.add(P, N, U, F, "wood", tint("wood", (112, 66, 40)))
    for z, s, r in ((.0925, .002, .056), (.0928, 0, .048)):
        p.lathe([(0, 0), (r, 0)][::-1], "plain", (24, 20, 18) if not s else (90, 56, 36), at=(0, .335, z), n=20, rot=turn(0, 90))
    p.box((0, .185, .098), (.15, .022, .010), "wood", (70, 44, 32), .003)
    p.box((0, .655, .088), (.052, .47, .020), "wood", (70, 44, 32), .005)
    for i in range(8):
        p.box((0, .46 + .42 * (1 - .5 ** ((8 - i) / 6)) / .61, .0985), (.050, .002, .002), "chrome", None, 0)
    p.box((0, .945, .080), (.070, .15, .015), "wood", (110, 70, 44), .005, pitch=-10)
    for i in range(6):
        x, sx = (i - 2.5) * .0075, -1 if i < 3 else 1
        p.cyl((x, .185, .104), (x, .88, .101), .0008, "chrome", n=4, ends=False)
        p.cyl((sx * .035, .905 + (i % 3) * .035, .078), (sx * .058, .905 + (i % 3) * .035, .078), .005, "chrome", n=6)
    p.pop()


def crate(p, at, s, colour, yaw=0.0, slats=2):
    """A slatted wooden box, open on top."""
    w, h, d = s
    p.push(at, yaw=yaw)
    for j in range(slats):
        for sz in (-1, 1):
            p.box((0, h * (j + .5) / slats, sz * (d / 2 - .007)), (w, h / slats - .020, .022), "wood", colour, 0, vary=.07)
            p.box((sz * (w / 2 - .007), h * (j + .5) / slats, 0), (.022, h / slats - .020, d - .03), "wood", colour, 0, vary=.07)
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.box((sx * (w / 2 - .024), h / 2, sz * (d / 2 - .024)), (.040, h + .006, .040), "wood", colour, 0)
    for i in range(4):
        p.box((0, .008, -d / 2 + d * (i + .5) / 4), (w - .03, .010, d / 4 - .012), "wood", colour, 0, vary=.12, skip=("-y", "-x", "+x"))
    p.pop()


def bookcase(m, p, at, s, yaw=0.0, colour=(186, 122, 76), rows=3, fill=("books", "books2"), solid=True):
    """`at` is the floor point at the middle of its back; it faces +Z before turning."""
    from furniture import books
    w, h, d = s
    p.push(at, yaw=yaw)
    for sx in (-1, 1):
        p.box((sx * (w / 2 - .011), h / 2, d / 2), (.040, h, d), "wood", colour, .011)
    p.box((0, h / 2, .006), (w - .03, h - .01, .012), "wood", np.array(colour) * .86, 0)
    gap = (h - .05) / rows
    for r in range(rows + 1):
        p.box((0, .04 + gap * r, d / 2), (w - .060, .036, d - .004), "wood", colour, .009)
    for r in range(1, rows):
        k = p.rng.random()
        bw = (w - .08) * (.45 + .3 * k)
        books(p, ((-1 if r % 2 else 1) * ((w - .06) / 2 - bw / 2), .058 + gap * r, d * .52), bw, min(gap * .82, .28), 0, fill[r % len(fill)], d * .6)
    p.pop()
    if solid:
        c = turn(yaw) @ np.array([0, h / 2, d / 2]) + np.asarray(at)
        m.solid(c, (w, h, d), yaw=yaw, tag="bookcase")


def vase(p, at, r=.07, h=.24, colour=(56, 160, 170), stems=None):
    p.lathe([(0, 0), (r * .66, 0), (r, h * .34), (r * .74, h * .70), (r * .42, h * .88), (r * .48, h), (r * .40, h), (r * .34, h * .88), (0, h * .8)], "glaze", colour, at=at, n=14)
    if stems is not None:
        c = cell(stems)
        for k in range(5):
            a = k * 2.4
            p.card((at[0], at[1] + h * .9, at[2]), (math.cos(a) * .35, 1, math.sin(a) * .35), h * 1.1, h * 1.3, "plants", c, (0, 1, .2), rows=2, bend=.15, up=(-math.sin(a), 0, math.cos(a)))


def nightstand(m, p, at, colour=(196, 130, 82), s=(.36, .52, .34)):
    w, h, d = s
    x, _, z = at
    for yy in (.02, h * .56, h - .02):
        p.box((x, yy + .002, z), (w + (.03 if yy > .1 else 0), .036, d + (.03 if yy > .1 else 0)), "wood", colour, .010)
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.box((x + sx * (w / 2 - .014), h / 2, z + sz * (d / 2 - .014)), (.044, h - .02, .044), "wood", colour, .012)
    m.solid((x, h / 2, z), (w, h, d), tag="nightstand")


def basket(p, at, r=.17, h=.19, yaw=0.0, handle=False, colour=None):
    p.push(at, yaw=yaw)
    p.lathe([(0, 0), (r * .74, 0), (r * .97, h * .52), (r, h - .008), (r * 1.03, h), (r * .95, h + .004), (r * .92, h - .01), (r * .89, h * .52), (r * .68, .014), (0, .014)], "weave", colour, n=12, crease=60)
    if handle:
        t = np.linspace(0, math.pi, 13)
        p.tube([(math.cos(q) * r * .96, h - .03 + math.sin(q) * r * 1.25, 0) for q in t], .009, "weave", colour, n=8)
    p.pop()


def logs(p, x0, y0, z0, across, up, L=.32, axis="z"):
    """A stack of split firewood, ends showing."""
    for j in range(up):
        for i in range(across - j % 2):
            r = .078 + .016 * p.rng.random()
            x, y = x0 + i * .172 + (j % 2) * .086, y0 + .084 + j * .150
            e = (p.rng.random() - .5) * .05
            a, b = np.array([x, y, z0 + e]), np.array([x + (p.rng.random() - .5) * .02, y, z0 + L + e])
            p.tube([a, b], r, "bark", (168, 120, 84), n=8, ends=False)
            for q, s in ((a, -1),):         # the other end is against the wall
                t = np.linspace(0, 2 * math.pi, 9)[:-1]
                p.add([(q[0] + r * math.cos(k), q[1] + r * math.sin(k), q[2]) for k in t], [(0, 0, s)] * 8, [(.3 + r * math.cos(k) + i, .3 + r * math.sin(k) + j) for k in t], [list(range(8))], "wood", tint("wood", (250, 206, 146)) * (.85 + .15 * p.rng.random()))


def barrel(m, p, at, r=.27, h=.82, colour=(190, 122, 72), water=True):
    p.push(at)
    p.lathe([(0, 0), (r * .88, 0), (r * 1.05, h * .3), (r * 1.08, h * .55), (r * .96, h), (r * .88, h), (r * .92, h * .9), (r * .92, h * .5)], "paint", colour, n=20)
    p.lathe([(r * .95, h * .88), (0, h * .88)], "water" if water else "soil", None, n=16)
    for yy in (.14, .82):
        q = r * (.985 if yy < .5 else 1.02)
        p.lathe([(q, 0), (q + .022, .004), (q + .022, .050), (q, .054)], "iron", BLACK, at=(0, yy * h, 0), n=20)
    p.pop()
    m.solid((at[0], at[1] + h / 2, at[2]), (r * 1.9, h, r * 1.9), tag="barrel")


def flowers_in_box(p, x0, x1, y, z, cells=(3, 4, 11, 2), n=16, tall=.28):
    """A planted strip facing +Z."""
    for i in range(n):
        c, a = cell(cells[i % len(cells)]), p.rng.random() * 6.28
        x = x0 + (x1 - x0) * (i + .5) / n
        p.card((x, y, z + .03 * math.sin(i * 2)), (.2 * math.cos(a), 1, .35), tall * .9, tall * (.9 + .3 * p.rng.random()), "plants", c, (0, .8, .6), rows=2, bend=.2, up=(.1 * math.sin(a), 0, 1))


def hooks(p, at, yaw, w=.6, n=3, colour=WOOD):
    p.push(at, yaw=yaw)
    p.box((0, 0, .012), (w, .12, .040), "wood", colour, .014)
    for i in range(n):
        x = (i - (n - 1) / 2) * w / n
        p.tube([(x, 0, .022), (x, -.01, .068), (x, .03, .078)], .010, "metal", (240, 190, 100), n=6)
    p.pop()


def glazed(p, at, colour, s=.15, yaw=0.0):
    """One real tile out of the tile texture, so a wall can have a pattern of colours."""
    p.push(at, yaw=yaw)
    i, j = p.rng.integers(0, 8), p.rng.integers(0, 8)
    h = s / 2
    p.add([(-h, -h, 0), (h, -h, 0), (h, h, 0), (-h, h, 0)], [(0, 0, 1)] * 4, [(i / 8, j / 8), ((i + 1) / 8, j / 8), ((i + 1) / 8, (j + 1) / 8), (i / 8, (j + 1) / 8)], [[0, 1, 2, 3]], "tile", tint("tile", colour) * (.94 + .06 * p.rng.random()))
    p.pop()
