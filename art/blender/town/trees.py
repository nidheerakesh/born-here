"""Trees, bushes and small plants: round, plump masses of leaves on sturdy trunks, like toys you could squeeze.
Every one is grown from a seed, so it comes out the same each time."""
import math
import numpy as np
from kit import Model, _soft, cell, tint, turn

BROAD, ROUND, NEEDLE, NARROW = 0, 1, 2, 3        # cells of the leaf sheet
GREEN = (1.0, 1.0, 1.0)


def shine(colour, y):
    """Leaf colour for a height 0-1 in the crown: deep and cool below, warm and sunny on top."""
    low, high = np.array([.50, .62, .62]), np.array([1.10, 1.06, .84])
    y = min(max(y, 0), 1)
    return np.clip(np.array(colour) * (low + (high - low) * y), 0, 1)


class Crown:
    """Leaf masses. Each is a lumpy ball; leaf cards stand on it so that its outline is soft."""

    def __init__(self, near, cards, far, colour, seed, sheet=BROAD, base=0.0, top=1.0):
        self.near, self.cards, self.far, self.colour, self.sheet = near, cards, far, colour, cell(sheet, 2)
        self.base, self.top, self.q, self.balls = base, top, np.random.default_rng(seed), []

    def height(self, y):
        return (y - self.base) / (self.top - self.base)

    def ball(self, c, r, nu=14, nv=8, leaves=40, size=.55, lump=.10, fnu=6, fnv=4, tone=1.0):
        c, r, q = np.asarray(c, float), np.ones(3) * np.asarray(r, float), self.q
        ph, col = q.random(4) * 6.28, np.array(self.colour) * tone * (.95 + .10 * q.random())
        lob = lambda a, h: 1 + lump * (math.sin(3 * a + ph[0] + 2 * h) * .6 + math.sin(4.0 * h + ph[1] + 2 * math.sin(a + ph[2])) * .5 + .4 * math.sin(5 * a + ph[3] - 3 * h)) * math.sqrt(max(1 - h * h, 0))
        self.balls.append((c, r))
        for part, a, b in ((self.near, nu, nv), (self.far, fnu, fnv)):
            if part is None:
                continue
            at = len(part.p)
            turn0 = q.random()
            part.ball(c, r * (1 if part is self.near else 1.08), "foliage", None, a, b, shape=lob, uv_turn=turn0)
            P = part.p[at]
            part.c[at] = np.array([shine(col, self.height(y)) for y in P[:, 1]])
        for i in range(leaves):
            h = 1 - 1.85 * (i + .5) / leaves
            a, w = i * 2.39996 + ph[0], math.sqrt(max(1 - h * h, 0))
            o = np.array([w * math.cos(a), h, w * math.sin(a)])
            p = c + o * r * lob(a, h) * .93
            if any(np.sum(((p - c2) / r2) ** 2) < .80 for c2, r2 in self.others):
                continue
            n = o / r / np.linalg.norm(o / r)
            d = n * .75 + (q.random(3) - .5) * 1.5 + (0, .15, 0)
            s = size * (.75 + .5 * q.random())
            u = np.cross(d, q.random(3) - .5)
            self.cards.card(p - d / np.linalg.norm(d) * s * .30, d, s, s, "leaves", self.sheet, n + (0, .15, 0), col=shine(col * (.97 + .12 * q.random()), self.height(p[1])), up=u / max(np.linalg.norm(u), 1e-3))

    def grow(self, spots, **k):
        """All the balls at once, so that cards inside a neighbour can be left out."""
        spots = [(np.asarray(c, float), np.ones(3) * np.asarray(r, float)) for c, r in spots]
        for i, (c, r) in enumerate(spots):
            self.others = [s for j, s in enumerate(spots) if j != i]
            self.ball(c, r, **k)
        return self


def cloud(q, mid, half, n, r, core=.72):
    """Places n balls of radius about r over an egg-shaped crown, and one big one inside."""
    mid, half = np.array(mid, float), np.array(half, float)
    out = [(mid, half * core)]
    for i in range(n):
        h = 1 - 1.72 * (i + .5) / n
        a, w = i * 2.39996 + q.random() * .5, math.sqrt(max(1 - h * h, 0))
        s = r * (.80 + .42 * q.random())
        out.append((mid + np.array([w * math.cos(a), h, w * math.sin(a)]) * np.maximum(half - s * .72, .05), (s, s * .88, s)))
    return out


def trunk(m, name, height, r, colour, boughs=(), lean=(0, 0), flare=1.7, pale=None):
    """A sturdy trunk that spreads at the foot and bends a little, with a few thick boughs into the crown."""
    p, f = m.part("trunk"), m.part(name + "_far", shade=False)
    bend = lambda t: np.array([lean[0] * t * t + .05 * height * math.sin(t * 3) * .4, t * height, lean[1] * t * t])
    ts = (-.03, .04, .12, .3, .5, .75, 1.0)
    rad = [r * flare, r * (flare * .55 + .5), r * 1.12, r, r * .88, r * .74, r * .55]
    p.tube([bend(t) for t in ts], rad, "bark", colour, n=11, ends=False)
    for k in range(5):          # roots
        a = k * 1.257 + r * 9
        o = np.array([math.cos(a), 0, math.sin(a)])
        p.tube([o * r * .7 + (0, r * 1.3, 0), o * r * 1.5 + (0, r * .30, 0), o * r * 2.5 + (0, -r * .35, 0)], [r * .55, r * .42, r * .16], "bark", colour, n=6, ends=False)
    for t, to, rr in boughs:
        a, b = bend(t), np.array(to, float)
        p.tube([a, a * .45 + b * .55 + (0, -.12 * np.linalg.norm(b - a), 0), b], [r * rr, r * rr * .8, r * rr * .45], "bark", colour, n=7, ends=False)
    f.tube([bend(t) for t in (-.02, .3, 1)], [r * 1.35, r * 1.05, r * .6], "bark", colour, n=5, ends=False)
    return bend(1.0)


def tree(name, seed, bark, girth, tall, mid, half, balls, r, colour=GREEN, sheet=BROAD, boughs=(), lean=(0, 0), leaves=44, size=.6, solid=.24, more=(), after=None):
    m, q = Model(name), np.random.default_rng(seed)
    trunk(m, name, tall, girth, bark, boughs, lean)
    low, top = mid[1] - half[1], mid[1] + half[1]
    c = Crown(m.part("leaves", shade=False), m.part("leaves", shade=False), m.part(name + "_far", shade=False), colour, seed, sheet, low, top)
    c.grow(cloud(q, mid, half, balls, r) + list(more), leaves=leaves, size=size)
    if after:
        after(m, c, q)
    m.solid((0, 1.2, 0), (solid * 2, 2.5, solid * 2), tag="Trunk")
    m.note(far_from=30.0, meta={"height": round(float(top), 1), "spread": round(float(max(half[0], half[2]) * 2), 1)}, no_shadow=[name + "_far"])
    return m


def tree_oak():
    """A broad old shade tree."""
    return tree("tree_oak", 5, (150, 104, 74), .34, 3.4, (0, 4.75, 0), (3.1, 2.15, 3.0), 13, 1.35, (.84, .90, .84), leaves=78, size=.50, solid=.32,
                boughs=((.62, (1.7, 3.9, .5), .55), (.70, (-1.6, 4.1, .6), .5), (.78, (.2, 4.4, -1.6), .5), (.72, (-.2, 4.0, 1.7), .45)))


def tree_birch():
    """Slim, pale bark, sunny leaves."""
    return tree("tree_birch", 4, (244, 236, 220), .15, 4.2, (0, 4.5, 0), (1.5, 2.45, 1.45), 9, .86, (1.02, .98, .74), ROUND, leaves=80, size=.36, solid=.14, lean=(.18, .05),
                boughs=((.55, (.8, 3.3, .2), .5), (.66, (-.7, 3.6, .3), .5), (.76, (.1, 4.0, -.8), .45)))


def tree_pine():
    """Four or five fat skirts of dark needles on a straight trunk."""
    m, q, name = Model("tree_pine"), np.random.default_rng(3), "tree_pine"
    trunk(m, name, 2.6, .22, (152, 100, 72), flare=1.5)
    near, far = m.part("leaves", shade=False), m.part(name + "_far", shade=False)
    col, c = np.array([.36, .70, .98]), cell(NEEDLE, 2)
    tiers = [(1.05, 2.00, 2.25), (2.35, 1.72, 2.10), (3.65, 1.40, 1.95), (4.90, 1.08, 1.80), (6.05, .74, 1.75)]
    for i, (y, r, h) in enumerate(tiers):
        ph, lean = q.random() * 6.28, (q.random(2) - .5) * .12
        for part, nu, prof in ((near, 22, ((.02, .10), (.55, .00), (.93, -.04), (1.0, .07), (.86, .24), (.56, .52), (.26, .82), (.0, 1.0))), (far, 9, ((.10, .05), (1.0, 0), (.60, .46), (0, 1.0)))):
            nv = len(prof) - 1
            pr = np.array(prof)

            def fn(u, v):
                a, k = u * 2 * math.pi, v * nv
                w, t = (np.interp(k, range(nv + 1), pr[:, j]) for j in (0, 1))
                wave = (.09 * math.sin(7 * a + ph) + .05 * math.sin(4 * a + ph * 2)) * w
                return ((w + wave) * r * math.cos(a) + lean[0] * t, y + t * h - .16 * r * w * abs(math.sin(3.5 * a + ph / 2)), (w + wave) * r * math.sin(a) + lean[1] * t)
            at = len(part.p)
            part.grid(fn, nu, nv, "foliage", None, uv=lambda u, v: (u * max(2, round(3.2 * r)), v * h * .55), flip=True)
            N = part.n[at].reshape(nv + 1, nu + 1, 3)
            N[:, 0] = N[:, -1] = (N[:, 0] + N[:, -1]) / 2
            P = part.p[at]
            k = np.repeat([.30 if e < 2 else .55 + .55 * min(1, pr[e, 1] * 1.1) for e in range(nv + 1)], nu + 1)
            part.c[at] = np.array([shine(col, .55 * kk + .45 * p[1] / 7.8) for p, kk in zip(P, k)])
        for j in range(int(60 * r)):
            a = j * 2.4 + ph
            o = np.array([math.cos(a), 0, math.sin(a)])
            t = q.random() ** 1.6 * .75
            w = float(np.interp(t, [0, .07, .24, .52, .82], [.95, 1.0, .86, .56, .26]))
            at = o * r * w * .92 + (0, y + t * h - .06, 0)
            s = (.38 + .16 * q.random()) * (.7 + .3 * r / 2)
            near.card(at - o * s * .25, o + (0, -.30 + .5 * t, 0), s * .85, s, "leaves", c, o * .8 + (0, .6, 0), col=shine(np.array([.78, .92, .92]) * (.95 + .1 * q.random()), .40 + .5 * t + .2 * y / 7), up=(-math.sin(a), 0, math.cos(a)))
    m.solid((0, 1.2, 0), (.4, 2.5, .4), tag="Trunk")
    m.note(far_from=30.0, meta={"height": 7.8, "spread": 4.0}, no_shadow=[name + "_far"])
    return m


def tree_willow():
    """A soft dome with long drooping locks, for the water's edge."""
    name, q = "tree_willow", np.random.default_rng(12)
    m = Model(name)
    trunk(m, name, 3.0, .32, (150, 112, 78), ((.65, (1.4, 4.0, .4), .5), (.72, (-1.4, 4.0, -.3), .5), (.8, (.1, 4.2, 1.4), .45)), lean=(.25, .1))
    p, f = m.part("leaves", shade=False), m.part(name + "_far", shade=False)
    c = Crown(p, p, f, (.98, 1.06, .78), 12, NARROW, .8, 5.6)
    c.grow(cloud(q, (0, 4.25, 0), (2.5, 1.25, 2.5), 9, 1.15, .8), leaves=44, size=.55)
    for i in range(17):         # locks, each a long drop
        a = i * 2 * math.pi / 17 + q.random() * .2
        w, L, r = 2.05 + .55 * (i % 3 == 0) + .3 * q.random(), 2.3 + .9 * q.random(), .40 + .12 * q.random()
        top = np.array([w * math.cos(a), 4.55, w * math.sin(a)])
        way = np.array([math.cos(a), 0, math.sin(a)])
        ph = q.random() * 6
        for part, nu, nv in ((p, 9, 7), (f, 4, 2)):
            def fn(u, v):
                t = 1 - v
                k = math.sin(math.pi * min(t * .82 + .10, 1)) ** .8 * (1 + .10 * math.sin(6 * t * 3 + ph + 6.28 * u)) if 0 < v < 1 else 0
                b = u * 2 * math.pi
                return top + way * (.55 * math.sin(t * 1.7) - .1 + .06 * math.sin(t * 7 + ph)) + (r * k * math.cos(b), -t * L, r * k * math.sin(b))
            at = len(part.p)
            part.grid(fn, nu, nv, "foliage", None, uv=lambda u, v: (u * 2, v * L / 1.2), flip=True)
            N = part.n[at].reshape(nv + 1, nu + 1, 3)
            N[:, 0] = N[:, -1] = (N[:, 0] + N[:, -1]) / 2
            N[0], N[-1] = (0, -1, 0), (0, 1, 0)
            part.c[at] = np.array([shine(np.array(c.colour) * (.95 + .1 * math.sin(ph)), .12 + c.height(y) * .9) for y in part.p[at][:, 1]])
        for j in range(16):
            t = (j + .5) / 16
            b = j * 2.4 + a
            o = np.array([math.cos(b), 0, math.sin(b)])
            at = top + way * (.55 * math.sin(t * 1.7) - .1) + o * r * .75 * math.sin(math.pi * min(t * .82 + .1, 1)) - (0, t * L, 0)
            p.card(at, o * .45 + (0, -1, 0), .36, .48, "leaves", cell(NARROW, 2), o + (0, .25, 0), col=shine(c.colour, .2 + c.height(at[1]) * .9), up=(-math.sin(b), 0, math.cos(b)))
    m.solid((0, 1.2, 0), (.56, 2.5, .56), tag="Trunk")
    m.note(far_from=30.0, meta={"height": 5.6, "spread": 6.2}, no_shadow=[name + "_far"])
    return m


def tree_apple():
    """A low orchard tree with big bright fruit."""
    def fruit(m, c, q):
        for i in range(110):
            o, r = c.balls[1 + i % (len(c.balls) - 1)]
            a, h = i * 2.4, -.65 + 1.0 * q.random()
            w = math.sqrt(1 - h * h)
            p = o + np.array([w * math.cos(a), h, w * math.sin(a)]) * r * 1.03
            if any(np.sum(((p - c2) / r2) ** 2) < .97 for c2, r2 in c.balls if c2 is not o):
                continue
            m.part("leaves").ball(p, (.105, .097, .105), "gloss", ((232, 52, 40), (240, 84, 44), (246, 176, 52))[i % 3], 9, 6)
    return tree("tree_apple", 21, (150, 108, 80), .17, 1.9, (0, 2.75, 0), (1.65, 1.15, 1.6), 9, .80, (.92, 1.02, .86), leaves=70, size=.32, solid=.16, after=fruit,
                boughs=((.6, (.9, 2.3, .3), .6), (.7, (-.9, 2.4, .1), .55), (.8, (.1, 2.5, -.8), .5)))


def tree_poplar():
    """Tall and narrow like a feather; good behind roofs."""
    q = np.random.default_rng(31)
    more = [((.12 * math.sin(i * 2.4), 1.9 + i * .98, .12 * math.cos(i * 2.4)), (r, r * 1.05, r)) for i, r in enumerate((.78, 1.0, 1.06, 1.02, .92, .78, .60, .38))]
    return tree("tree_poplar", 31, (156, 128, 98), .20, 3.0, (0, 5.2, 0), (.7, 3.6, .7), 0, .7, (.86, .94, .84), ROUND, leaves=84, size=.38, solid=.2, more=more)


def tree_maple():
    """Rust red all year round, a rare spot of warmth among the greens."""
    return tree("tree_maple", 9, (140, 100, 76), .26, 2.9, (0, 4.1, 0), (2.35, 1.95, 2.3), 11, 1.10, (.92, .92, .92), leaves=70, size=.44, solid=.26,
                boughs=((.60, (1.3, 3.5, .4), .55), (.70, (-1.2, 3.6, .5), .5), (.78, (.2, 3.9, -1.2), .5)))


def tree_aspen():
    """A slim golden tree."""
    return tree("tree_aspen", 14, (240, 230, 210), .14, 3.8, (0, 4.2, 0), (1.35, 2.2, 1.3), 8, .82, (.96, .96, .90), ROUND, leaves=70, size=.36, solid=.14, lean=(-.15, .08),
                boughs=((.55, (-.7, 3.1, .2), .5), (.70, (.6, 3.5, .3), .5)))


HUES = {"tree_oak": -.22, "tree_birch": .10, "tree_pine": -.70, "tree_willow": -.45, "tree_poplar": -.40, "tree_maple": .95, "tree_aspen": .52,
        "wood_oak": -.30, "wood_birch": .08, "wood_pine": -.75, "wood_gold": .60, "bush_round": -.30, "bush_tall": -.45, "hedge": -.22}


def bush(name, colour, spots, size, seed, sheet=ROUND, leaves=40, blossom=None, solid=None):
    """A few leaf balls sitting on the grass."""
    m, q = Model(name), np.random.default_rng(seed)
    p, f = m.part(name + "_mesh", shade=False), m.part(name + "_far", shade=False)
    top = max(c[1] + np.max(np.ones(3) * r) for c, r in spots)
    c = Crown(p, p, f, colour, seed, sheet, 0, top)
    c.grow(spots, nu=13, nv=8, leaves=leaves, size=size, lump=.08, fnu=7, fnv=4)
    if blossom:
        for i in range(blossom[1]):
            o, r = c.balls[i % len(c.balls)]
            a, h = i * 2.4 + seed, -.1 + 1.0 * q.random()
            w = math.sqrt(max(1 - h * h, 0))
            n = np.array([w * math.cos(a), h, w * math.sin(a)])
            at = o + n * r * 1.10
            if any(np.sum(((at - c2) / r2) ** 2) < 1.0 for c2, r2 in c.balls if c2 is not o):
                continue
            flower(p, at, n, blossom[2] * (.8 + .4 * q.random()), blossom[0][i % len(blossom[0])])
            if i % 3 == 0:
                f.ball(at, blossom[2] * .8, "plain", blossom[0][i % len(blossom[0])], 4, 3)
    r = max(abs(c[0]) + np.max(np.ones(3) * r) for c, r in spots) * .82
    m.solid((0, top * .45, 0), solid or (r * 1.6, top * .9, r * 1.6), tag="Bush")
    m.note(far_from=20.0, far_to=70.0, no_shadow=[name + "_far"])
    return m


def flower(p, at, n, r, colour, heart=(255, 214, 92), petals=5):
    """One fat flower: cupped petals round a yellow button. It faces along n."""
    n = np.asarray(n, float) / np.linalg.norm(n)
    x = np.cross(n, (0, 1, 0) if abs(n[1]) < .9 else (1, 0, 0)); x /= np.linalg.norm(x)
    y = np.cross(n, x)
    col = tint("plain", colour)
    for k in range(petals):
        a = 2 * math.pi * k / petals
        d, s = x * math.cos(a) + y * math.sin(a), -x * math.sin(a) + y * math.cos(a)
        w = r * 2.5 / petals
        pts = [d * r * .12, d * r * .62 - s * w * .62 + n * r * .22, d * r * 1.02 - s * w * .30 + n * r * .26, d * r * 1.02 + s * w * .30 + n * r * .26, d * r * .62 + s * w * .62 + n * r * .22]
        p.add([at + q for q in pts] , [n - d * .5, n - d * .3 - s * .3, n, n, n - d * .3 + s * .3], [(0, 0)] * 5, [[0, 1, 2, 3, 4]], "plain", np.array([col * .80, col, col, col, col]))
    ring = [at + (x * math.cos(a) + y * math.sin(a)) * r * .26 + n * r * .12 for a in np.arange(6) * math.pi / 3]
    p.add([at + n * r * .26] + ring, [n] + [q - at for q in ring], [(0, 0)] * 7, [[0, 1 + i, 1 + (i + 1) % 6] for i in range(6)], "plain", tint("plain", heart))


def rosette(name, index, colour, n, w, h, open_, seed, y=0.0):
    """Leaves that all spring from the root and arch outwards: ferns, lavender."""
    m, q = Model(name), np.random.default_rng(seed)
    p, f = m.part(name + "_mesh", shade=False), m.part(name + "_far", shade=False)
    for part, num, big in ((p, n, 1), (f, max(8, n // 4), 1.5)):
        for i in range(num):
            t, a = ((i + .5) / num) ** .8, i * 2.39996
            r = np.array([math.cos(a), 0, math.sin(a)])
            o = open_ * t * (.85 + .3 * q.random())
            k = (.78 + .24 * (1 - t)) * (.92 + .14 * q.random())
            s = .8 + .35 * q.random()
            part.card(r * .10 * t * h + (0, -.02 + y, 0), r * math.sin(o) + (0, math.cos(o), 0), w * s * big, h * s, "plants", cell(index), r * .5 + (0, .8, 0), col=np.clip(np.array(colour) * k, 0, 1), bend=-.45 * h if part is p else -.2 * h, rows=3 if part is p else 1, up=(-math.sin(a), 0, math.cos(a)))
    m.note(far_from=18.0, far_to=60.0, no_shadow=[name + "*"])
    return m


def hedge():
    """A clipped hedge with soft round shoulders, two metres long; pieces join end to end."""
    m, q = Model("hedge"), np.random.default_rng(4)
    w, h, d = 2.0, 1.05, .56
    p, f = m.part("hedge_mesh", shade=False), m.part("hedge_far", shade=False)
    turns = np.linspace(-.5, math.pi + .5, 13)
    sg = lambda a: math.copysign(abs(a) ** .55, a)

    def at(u, v):                       # u along, v over the top from front to back
        a = np.interp(v, np.linspace(0, 1, 13), turns)
        b = (math.cos(u * 2 * math.pi) * .5 + math.sin(u * 4 * math.pi + 3 * v) * .5) * .022      # the same at both ends
        y = .44 + (h - .46 + b) * sg(math.sin(a)) if math.sin(a) > 0 else .44 - .46 * abs(math.sin(a)) / math.sin(.5)
        return np.array([(u - .5) * w, y, (d / 2 - .03 + b) * sg(math.cos(a))])
    for part, nu, nv in ((p, 12, 16), (f, 2, 5)):
        k = len(part.p)
        part.grid(at, nu, nv, "foliage", None, uv=lambda u, v: (u * w / 2.0, v * 1.0), flip=True)
        part.c[k] = np.array([shine((.84, 1.0, .84), y / h) for y in part.p[k][:, 1]])
        for s in (-1, 1):
            ring = [at((s + 1) / 2, v) for v in np.linspace(0, 1, 13)]
            pts = [np.array([s * w / 2, .5, 0])] + ring
            k = len(part.p)
            part.add(pts, [(s, .1, 0)] * 14, [(q_[2] / 1.2, q_[1] / 1.2) for q_ in pts], [[0, i + 1, i + 2][::-s] for i in range(12)] + [[0, 13, 1][::-s]], "foliage")
            part.c[k] = np.array([shine((.84, 1.0, .84), y / h) for y in part.p[k][:, 1]])
    for i in range(210):
        u, v = q.random(), .04 + .92 * (i + .5) / 210
        o, e = at(u, v), .01
        n = -np.cross(at(min(u + e, 1), v) - at(max(u - e, 0), v), at(u, min(v + e, 1)) - at(u, max(v - e, 0)))
        n /= max(np.linalg.norm(n), 1e-9)
        n = n if n @ (o - (o[0], .4, 0)) > 0 else -n
        dd = n * .6 + (q.random(3) - .5) * 1.5
        uu = np.cross(dd, q.random(3) - .5)
        s = .20 + .08 * q.random()
        p.card(o - dd / np.linalg.norm(dd) * s * .4, dd, s, s, "leaves", cell(ROUND, 2), n + (0, .2, 0), col=shine(np.array((.84, 1.0, .84)) * (.95 + .15 * q.random()), o[1] / h), up=uu / max(np.linalg.norm(uu), 1e-3))
    m.solid((0, h / 2, 0), (w, h, d - .08), tag="Hedge")
    m.note(far_from=22.0, no_shadow=["hedge_far"])
    return m


def tuft(name, spec, seed, heads=None):
    """One small mesh to be drawn many times. `spec` = (cell, how many, width, height, lean, colour)."""
    m, q = Model(name), np.random.default_rng(seed)
    p = m.part(name + "_mesh", shade=False)
    for index, n, w, h, lean, col in spec:
        for i in range(n):
            a = i * 2.4 + q.random()
            at = np.array([math.cos(a), 0, math.sin(a)]) * .10 * q.random() * (2 if n > 4 else 1)
            s = .8 + .4 * q.random()
            p.card(at - (0, .02, 0), (lean * math.cos(a), 1, lean * math.sin(a)), w * s, h * s, "plants", cell(index), (0, 1, .15), col=np.array(col) * (.94 + .12 * q.random()), up=(-math.sin(a), 0, math.cos(a)))
    for i in range(heads[1] if heads else 0):       # open flowers that look up, so a patch shows its colour from any side
        a = i * 2.4 + q.random()
        head(p, (.17 * math.cos(a) * (.4 + .6 * q.random()), .20 + .10 * q.random(), .17 * math.sin(a)), (.5 * math.cos(a), 1, .5 * math.sin(a)), .062 + .016 * q.random(), heads[0])
    m.note(instanced=True)
    return m


def head(p, at, n, r, colour):
    """A flower made of very few triangles: five petals and a button."""
    n = np.asarray(n, float) / np.linalg.norm(n)
    x = np.cross(n, (0, 0, 1)); x /= np.linalg.norm(x)
    y, col = np.cross(n, x), tint("plain", colour)
    ray = lambda a, d: x * math.cos(a) * d + y * math.sin(a) * d
    for k in range(5):
        a = k * 1.2566
        p.add([at + q for q in (n * 0, ray(a - .52, r * .8) + n * r * .2, ray(a, r * 1.12) + n * r * .25, ray(a + .52, r * .8) + n * r * .2)], [n] * 4, [(0, 0)] * 4, [[0, 1, 2, 3]], "plain", np.array([col * .75, col, col, col]))
    p.add([at + ray(k * 1.571, r * .36) + n * r * .28 for k in range(4)], [n] * 4, [(0, 0)] * 4, [[0, 1, 2, 3]], "plain", tint("plain", (255, 206, 72) if colour != SUN else (240, 130, 50)))


PINK, WHITE_, SUN = (255, 120, 150), (255, 246, 236), (255, 208, 72)
BUSHES = {
    "bush_round": lambda: bush("bush_round", (1.0, 1.06, .80), [((0, .46, 0), (.60, .50, .58)), ((.32, .32, .22), (.34, .32, .34)), ((-.34, .30, .12), (.32, .30, .34))], .26, 1, solid=(.78, .8, .78)),
    "bush_flower": lambda: bush("bush_flower", (.80, .98, .84), [((0, .62, 0), (.62, .54, .60)), ((.36, .36, .20), (.40, .36, .40)), ((-.38, .38, -.06), (.38, .36, .40)), ((.02, .34, -.34), (.40, .34, .36))], .28, 2, BROAD, blossom=((PINK, PINK, WHITE_), 60, .105), solid=(.9, .97, .9)),
    "bush_tall": lambda: bush("bush_tall", (.86, 1.02, .82), [((0, .50, 0), (.50, .54, .50)), ((.04, 1.02, .02), (.44, .48, .44)), ((-.03, 1.50, 0), (.32, .42, .32))], .28, 3, NARROW, 46, solid=(.75, 1.6, .75)),
    "bush_fern": lambda: rosette("bush_fern", 6, (.92, 1.04, .80), 24, .36, .78, 1.15, 5),
    "bush_lavender": lambda: rosette("bush_lavender", 15, (1.0, 1.0, 1.0), 34, .34, .60, .85, 6),
}
LAWN = (.98, 1.04, .90)
TUFTS = {
    "grass_short": ([(0, 4, .34, .19, .35, LAWN)], 1),
    "grass_tall": ([(1, 4, .40, .48, .38, LAWN), (0, 3, .36, .26, .4, LAWN)], 2),
    "flowers_white": ([(0, 3, .34, .22, .4, LAWN)], 3, (WHITE_, 6)),
    "flowers_yellow": ([(4, 2, .36, .32, .35, (1, 1, 1)), (0, 2, .32, .18, .4, LAWN)], 4, (SUN, 4)),
    "flowers_blue": ([(5, 2, .36, .34, .35, (1, 1, 1)), (0, 2, .32, .20, .4, LAWN)], 5, ((112, 140, 246), 4)),
    "flowers_pink": ([(3, 2, .36, .34, .35, (1, 1, 1)), (0, 2, .32, .20, .4, LAWN)], 6, (PINK, 4)),
}


def lighten(m):
    """Fewer drawings for the same look. Loose leaves and flowers cast no shadow, only the round masses do; and far trunks use the leaf coat, so a far tree is one drawing."""
    for name in list(m.parts):
        p = m.parts[name]
        coat = next((c for c in ("leaves", "plants") if c in p.m), None)
        petals = sorted({i for f, mat in zip(p.f, p.m) if mat == "plain" for i in f})
        if coat and petals:         # petals join the leaves' material, see leaf.gdshader
            uv = np.concatenate(p.uv); uv[petals] = -1, 0; p.uv = [uv]
            p.m = [coat if mat == "plain" else mat for mat in p.m]
        if name.endswith("_far") or m.info.get("instanced"):
            k = np.array(tint("foliage", (128, 128, 128))) / tint("bark", (128, 128, 128))
            done = set()
            for i, (f, mat) in enumerate(zip(p.f, p.m)):
                if mat == "bark":
                    p.m[i] = "foliage"; done |= set(f)
            p.keep |= done
            if done:
                c = np.concatenate(p.c); c[sorted(done)] *= k; p.c = [np.clip(c, 0, 1)]
        elif {"leaves", "plants", "plain", "gloss"} & set(p.m) and "foliage" in p.m:
            q = m.part(name + "_loose", p.pivot, None, p.shade)
            q.p, q.n, q.uv, q.c, q.count = p.p, p.n, p.uv, [c.copy() for c in p.c], p.count
            q.f, q.m = ([v for v, mat in zip(x, p.m) if mat != "foliage"] for x in (p.f, p.m))
            p.f, p.m = ([v for v, mat in zip(x, p.m) if mat == "foliage"] for x in (p.f, p.m))
            for x in (p, q):
                trim(x)
            m.info["no_shadow"] = [*m.info.get("no_shadow", []), name + "_loose"]


def trim(p):
    """Drops the points that no face uses."""
    used = sorted({i for f in p.f for i in f})
    at = {i: k for k, i in enumerate(used)}
    p.p, p.n, p.uv, p.c = ([np.concatenate(x)[used]] for x in (p.p, p.n, p.uv, p.c))
    p.f, p.count = [[at[i] for i in f] for f in p.f], len(used)


def wood(name, colour, trunk_colour, seed, pines=False):
    """A clump of plain trees for the hills, seen only from afar and drawn many at once."""
    m, q = Model(name), np.random.default_rng(seed)
    p = m.part(name + "_mesh", shade=False)
    for i in range(5):
        a, d = i * 2.4 + q.random() * .6, 3.4 * math.sqrt(i + .15)
        x, z, s = d * math.cos(a), d * math.sin(a), .80 + .45 * q.random()
        p.tube([(x, -.8, z), (x, 2.6 * s, z)], .24 * s, "bark", trunk_colour, n=4, ends=False)
        if pines:
            for y, r, h in ((1.3, 2.1, 3.6), (3.6, 1.5, 4.2)):
                k = len(p.p)
                p.lathe([(r * s, y * s), (0, (y + h) * s)], "foliage", None, at=(x, 0, z), n=7)
                p.c[k] = np.array([shine(colour, (v - 1) / (7.5 * s)) for v in p.p[k][:, 1]])
            continue
        for dx, y, r in ((0, 4.5, 2.5), (1.2 * math.cos(a * 3), 3.7, 1.9)):
            k = len(p.p)
            p.ball((x + dx * s, y * s, z + (.9 if dx else 0) * s), (r * s, r * .86 * s, r * s), "foliage", None, 7, 4, uv_turn=q.random())
            p.c[k] = np.array([shine(colour, (v - 1.6 * s) / (5.2 * s)) for v in p.p[k][:, 1]])
    m.note(instanced=True)
    return m


WOODS = {"wood_oak": lambda: wood("wood_oak", (.80, .88, .84), (150, 104, 74), 2), "wood_pine": lambda: wood("wood_pine", (.62, .78, .86), (152, 100, 72), 3, True),
         "wood_birch": lambda: wood("wood_birch", (.98, .96, .76), (222, 206, 184), 4), "wood_gold": lambda: wood("wood_gold", (.92, .92, .90), (150, 104, 74), 5)}
TREES = {"tree_oak": tree_oak, "tree_birch": tree_birch, "tree_pine": tree_pine, "tree_willow": tree_willow, "tree_apple": tree_apple, "tree_poplar": tree_poplar, "tree_maple": tree_maple, "tree_aspen": tree_aspen}
NAMES = [*TREES, *WOODS, *BUSHES, "hedge", *TUFTS]


def build(name):
    m = {**TREES, **WOODS}[name]() if name in TREES or name in WOODS else BUSHES[name]() if name in BUSHES else hedge() if name == "hedge" else tuft(name, *TUFTS[name])
    lighten(m)
    m.hue = HUES.get(name, 0.0)
    m.folder = "green"
    m.light = dict(near=.6, far=2, rays=24, strength=.6, room=0, ground=True)
    return m
