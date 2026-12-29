"""Trees, bushes and small plants. Every tree is grown from a seed, so it comes out the same each time."""
import math
import numpy as np
from kit import Model, _soft, cell, tint, turn

BROAD, ROUND, NEEDLE, NARROW = 0, 1, 2, 3        # cells of the leaf sheet


class Tree:
    def __init__(self, name, seed, **k):
        self.m, self.q = Model(name), np.random.default_rng(seed)
        self.wood, self.leaf = self.m.part("trunk"), self.m.part("leaves", shade=False)
        self.tips, self.k = [], k

    def limb(self, a, d, length, r, level, bend=0.0):
        """Grows one branch and its children; remembers where the leaves go."""
        k, q = self.k, self.q
        steps = max(3, int(length / k.get("step", .7))) if level < 2 else 2
        pts, rad, at, d = [np.array(a, float)], [r], np.array(a, float), np.array(d, float) / np.linalg.norm(d)
        end = r * (k.get("taper", .35) if level else k.get("top", .3))
        for i in range(steps):
            d = d + (q.random(3) - .5) * k.get("wild", .35) * (1 if level else .45) + np.array([0, bend, 0])
            d /= np.linalg.norm(d)
            at = at + d * length / steps
            pts.append(at); rad.append(r + (end - r) * (i + 1) / steps)
        if level == 0:
            rad[0] *= 1.45
            pts.insert(1, pts[0] + (pts[1] - pts[0]) * .22); rad.insert(1, r * 1.05)
            pts[0] = pts[0] - (0, .15, 0)
        if r > .012:
            self.wood.tube(pts, rad, "bark", k["bark"], n=(10, 6, 4, 3)[min(level, 3)], ends=False)
        pts = np.array(pts)
        where = lambda t: np.array([np.interp(t * (len(pts) - 1), np.arange(len(pts)), pts[:, j]) for j in range(3)])
        way = lambda t: where(min(t + .06, 1)) - where(max(t - .06, 0))
        if level >= k["levels"]:
            self.tips.append((where(.2), where(1.0)))
            return
        n = k["kids"][level]
        lo, turn0 = k["from"][level], q.random() * 6.28
        for i in range(n):
            t = lo + (1 - lo) * (i + .5 + .5 * (q.random() - .5)) / n
            w = way(t) / np.linalg.norm(way(t))
            ang = turn0 + i * 2.4 + q.random() * .5
            side = np.cross(w, (math.sin(ang), .13, math.cos(ang))); side /= np.linalg.norm(side)
            open_ = math.radians(k["open"][level] * (.8 + .4 * q.random()))
            dd = w * math.cos(open_) + side * math.sin(open_)
            L = k["len"][level + 1] * k["shape"](t, level) * (.8 + .4 * q.random())
            self.limb(where(t), dd, L, max(r * k.get("thin", .5) * (1.15 - .6 * t), .006), level + 1, k["droop"][level])
        self.tips.append((where(.8), where(1.0)))

    def grow(self):
        lean = self.k.get("lean", .04)
        self.limb((0, 0, 0), (lean, 1, lean * .5), self.k["len"][0], self.k["girth"], 0)
        return self

    def dress(self, index, size, per, colour, n=4, spread=.55, hang=0.0, wide=.9):
        """Leaf cards round every twig. Their light comes from the crown as a whole, so it shades as one mass."""
        q = self.q
        T = np.array([b for _, b in self.tips])
        mid = (T.min(0) + T.max(0)) / 2
        half = np.maximum((T.max(0) - T.min(0)) / 2, .3)
        self.mid, self.half = mid, half
        c = cell(index, n)
        for a, b in self.tips:
            for i in range(per):
                p = a + (b - a) * q.random() + (q.random(3) - .5) * size * spread
                d = (b - a) / np.linalg.norm(b - a) + (q.random(3) - .5) * 1.5 + np.array([0, -hang, 0])
                out = (p - mid) / half
                far = min(np.linalg.norm(out), 1.2)
                nn = out / max(np.linalg.norm(out), .1) + np.array([0, .55, 0]) + (q.random(3) - .5) * .35
                k = (.46 + .50 * far ** 1.5) * (.86 + .20 * (out[1] * .5 + .5)) * (.88 + .24 * q.random())
                s = size * (.8 + .5 * q.random())
                u = np.cross(d, q.random(3) - .5)
                self.leaf.card(p, d, s * wide, s, "leaves" if n == 2 else "plants", c, nn, col=np.clip(np.array(colour) * k * (1, 1 + .05 * q.random(), 1), 0, 1), up=u / max(np.linalg.norm(u), 1e-3))
        return self

    def finish(self, index, colour, n=4, cards=70, size=1.6, solid=.24, far=30.0, layers=None):
        """The far version: a thin trunk and big cards over the crown's surface. Then the notes for the importer."""
        f, q, mid, half = self.m.part(self.m.name + "_far", shade=False), self.q, self.mid, self.half
        base = self.k["girth"]
        f.tube([(0, -.1, 0), mid * (1, .8, 1), mid + (0, half[1] * .6, 0)], [base * 1.2, base * .8, base * .2], "bark", self.k["bark"], n=5, ends=False)
        c = cell(index, n)
        order = q.permutation(len(self.tips))[:cards]
        for i in order:
            p = self.tips[i][1]
            out = (p - mid) / half
            r = max(np.linalg.norm(out), .15)
            nn = out / r + (0, .55, 0)
            for t in range(2):
                a = q.random() * 6.28
                d = np.array([math.cos(a) * .8, .55, math.sin(a) * .8]) if not layers else np.array([out[0], layers, out[2]])
                s = size * (.85 + .4 * q.random())
                k = (.40 + .40 * min(r, 1.1) ** 1.5) * (.86 + .20 * out[1])
                f.card(p - d * s * .45, d, s, s, "leaves" if n == 2 else "plants", c, nn, col=np.clip(np.array(colour) * k, 0, 1), up=(-math.sin(a), 0, math.cos(a)))
        top = float(max(b[1] for _, b in self.tips))
        self.m.solid((0, 1.2, 0), (solid * 2, 2.5, solid * 2), tag="Trunk")
        self.m.note(far_from=far, meta={"height": round(top, 1), "spread": round(float(max(half[0], half[2]) * 2), 1)}, no_shadow=[self.m.name + "_far"])
        return self.m


UP = (1.0, 1.0, 1.0)


def tree_oak():
    """A broad old shade tree."""
    t = Tree("tree_oak", 5, bark=(116, 100, 82), len=(3.6, 3.5, 2.1, 1.15), girth=.30, levels=3, kids=(8, 5, 3), open=(58, 48, 45), droop=(.05, .03, 0), shape=lambda t, l: 1.15 - .45 * t if l == 0 else 1.05 - .35 * t, wild=.42, top=.45, thin=.52, **{"from": (.55, .30, .25)}).grow()
    return t.dress(BROAD, .62, 13, UP, 2).finish(BROAD, UP, 2, 130, 1.45, .32)


def tree_birch():
    """Slim, pale bark, small light leaves."""
    t = Tree("tree_birch", 4, bark=(214, 208, 196), len=(6.6, 1.75, .95), girth=.115, levels=2, kids=(26, 5), open=(50, 42), droop=(-.03, -.09), shape=lambda t, l: .55 + 1.1 * math.sin(math.pi * min(t * .95 + .12, 1)) ** .8 if l == 0 else 1, wild=.30, top=.15, thin=.36, **{"from": (.26, .25)}).grow()
    return t.dress(ROUND, .46, 15, (1.05, 1.06, .82), 2).finish(ROUND, (1.05, 1.06, .82), 2, 95, 1.0, .14)


def tree_pine():
    """Straight trunk, whorls of flat branches, dark needles."""
    t = Tree("tree_pine", 3, bark=(128, 92, 70), len=(8.6, 2.5, .95), girth=.19, levels=2, kids=(31, 6), open=(82, 50), droop=(-.02, .06), shape=lambda t, l: max(1.12 - 1.02 * t, .12) if l == 0 else 1.05 - .4 * t, wild=.18, top=.10, thin=.28, step=1.0, lean=.01, **{"from": (.14, .28)}).grow()
    return t.dress(NEEDLE, .60, 9, (.80, .92, .84), 2, spread=.35).finish(NEEDLE, (.80, .92, .84), 2, 150, 1.25, .2, layers=-.15)


def tree_willow():
    """Long hanging branches, for the water's edge."""
    t = Tree("tree_willow", 12, bark=(126, 112, 90), len=(3.0, 3.4, 2.5), girth=.27, levels=2, kids=(9, 11), open=(40, 60), droop=(.0, -.75), shape=lambda t, l: 1.0 if l == 0 else .75 + .55 * t, wild=.35, top=.5, thin=.42, **{"from": (.60, .06)}).grow()
    return t.dress(NARROW, .74, 14, (.84, .96, .72), 2, spread=.42, hang=2.4, wide=.75).finish(NARROW, (.84, .96, .72), 2, 130, 1.5, .28, layers=-1.6)


def tree_apple():
    """A low orchard tree with fruit."""
    t = Tree("tree_apple", 21, bark=(120, 106, 92), len=(1.75, 2.0, 1.15, .6), girth=.13, levels=3, kids=(7, 5, 3), open=(56, 48, 45), droop=(.04, -.02, 0), shape=lambda t, l: 1.05 - .3 * t, wild=.5, top=.55, thin=.55, **{"from": (.62, .3, .3)}).grow()
    t.dress(BROAD, .36, 9, (.98, 1.03, .92), 2)
    for i in range(46):
        a, b = t.tips[(i * 7) % len(t.tips)]
        p = b - (0, .10, 0)
        t.leaf.ball(p, .038, "plain", ((186, 60, 44), (204, 150, 60), (170, 178, 74))[i % 3], 7, 5)
    return t.finish(BROAD, (.98, 1.03, .92), 2, 100, .85, .16)


def tree_poplar():
    """Tall and narrow; good behind roofs."""
    t = Tree("tree_poplar", 31, bark=(138, 128, 112), len=(10.5, 2.1, .9), girth=.17, levels=2, kids=(40, 4), open=(24, 30), droop=(.10, .06), shape=lambda t, l: max(1.0 - .72 * t, .2) if l == 0 else 1, wild=.22, top=.1, thin=.28, step=1.1, lean=.01, **{"from": (.08, .3)}).grow()
    return t.dress(ROUND, .54, 10, (.88, .98, .76), 2, spread=.5).finish(ROUND, (.88, .98, .76), 2, 120, 1.15, .2)


def bush(name, index, colour, r, h, cards, size, seed, sheet=2, blossom=None, solid=True):
    """Leaves over a dark core, a little lopsided."""
    m, q = Model(name), np.random.default_rng(seed)
    p = m.part(name + "_mesh", shade=False)
    f = m.part(name + "_far", shade=False)
    lob = lambda a, b: 1 + .13 * math.sin(2 * a + seed) + .09 * math.sin(3 * a + b * 3 + seed)
    p.ball((0, h * .44, 0), (r * .74, h * .48, r * .74), "plain", (38, 50, 26), 12, 7, shape=lob)
    f.ball((0, h * .46, 0), (r * .86, h * .50, r * .86), "plain", (58, 76, 38), 8, 5, shape=lob)
    c = cell(index, sheet)
    for part, n, s in ((p, cards, size), (f, 26, size * 2.0)):
        for i in range(n):
            y = 1 - 1.75 * (i + .5) / n
            a = i * 2.39996
            w = math.sqrt(max(1 - y * y, 0))
            o = np.array([w * math.cos(a), y, w * math.sin(a)])
            at = np.array([0, h * .46, 0]) + o * (r * .76, h * .46, r * .76) * lob(a, y)
            d = o + (q.random(3) - .5) * 1.1 + (0, .45, 0)
            u = np.cross(d, q.random(3) - .5)
            k = (.56 + .42 * (y * .5 + .5)) * (.85 + .28 * q.random())
            z = s * (.8 + .45 * q.random())
            part.card(at - d * z * .25, d, z, z, "leaves" if sheet == 2 else "plants", c, o + (0, .5, 0), col=np.clip(np.array(colour) * k, 0, 1), up=u / max(np.linalg.norm(u), 1e-3))
            if blossom and i % 3 == 0:
                part.card(at - d * z * .1, d, z * .8, z * .8, "plants", cell(blossom[0]), o + (0, .5, 0), col=np.array(blossom[1]) * (.85 + .15 * q.random()), up=u / max(np.linalg.norm(u), 1e-3))
    if solid:
        m.solid((0, h * .42, 0), (r * 1.25, h * .84, r * 1.25), tag="Bush")
    m.note(far_from=24.0, no_shadow=[name + "_far"])
    return m


def rosette(name, index, colour, n, w, h, open_, seed, y=0.0):
    """Leaves that all spring from the root and arch outwards: ferns, lavender."""
    m, q = Model(name), np.random.default_rng(seed)
    p, f = m.part(name + "_mesh", shade=False), m.part(name + "_far", shade=False)
    for part, num, big in ((p, n, 1), (f, max(8, n // 4), 1.5)):
        for i in range(num):
            t, a = ((i + .5) / num) ** .8, i * 2.39996
            r = np.array([math.cos(a), 0, math.sin(a)])
            o = open_ * t * (.85 + .3 * q.random())
            k = (.62 + .38 * (1 - t)) * (.85 + .25 * q.random())
            s = .8 + .35 * q.random()
            part.card(r * .10 * t * h + (0, -.02 + y, 0), r * math.sin(o) + (0, math.cos(o), 0), w * s * big, h * s, "plants", cell(index), r * .5 + (0, .8, 0), col=np.clip(np.array(colour) * k, 0, 1), bend=-.45 * h if part is p else -.2 * h, rows=3 if part is p else 1, up=(-math.sin(a), 0, math.cos(a)))
    m.note(far_from=20.0, no_shadow=[name + "_far"])
    return m


def hedge():
    """A clipped hedge, two metres long; pieces join end to end."""
    m, q = Model("hedge"), np.random.default_rng(4)
    w, h, d = 2.0, 1.05, .56
    p, f = m.part("hedge_mesh", shade=False), m.part("hedge_far", shade=False)
    for part, g in ((p, .10), (f, .02)):
        for face, o, u, v, n, lu, lv in (("f", (-w / 2, 0, d / 2 - g), (1, 0, 0), (0, 1, 0), (0, 0, 1), w, h - g), ("b", (-w / 2, 0, -d / 2 + g), (1, 0, 0), (0, 1, 0), (0, 0, -1), w, h - g), ("t", (-w / 2, h - g, -d / 2 + g), (1, 0, 0), (0, 0, 1), (0, 1, 0), w, d - 2 * g), ("l", (-w / 2, 0, -d / 2 + g), (0, 0, 1), (0, 1, 0), (-1, 0, 0), d - 2 * g, h - g), ("r", (w / 2, 0, -d / 2 + g), (0, 0, 1), (0, 1, 0), (1, 0, 0), d - 2 * g, h - g)):
            o, u, v = np.array(o), np.array(u), np.array(v)
            part.add([o, o + u * lu, o + u * lu + v * lv, o + v * lv], [n] * 4, [(0, 0)] * 4, [[0, 1, 2, 3]], "plain", tint("plain", (40, 54, 28) if g > .05 else (62, 82, 42)) * np.array([[.55], [.55], [1], [1]] if face != "t" else [[1]] * 4))
        num, s = (520, .19) if g > .05 else (54, .52)
        for i in range(num):
            face = q.random()
            if face < .40:
                at, n = ((q.random() - .5) * w, q.random() * h, d / 2 - .06), (0, .1, 1)
            elif face < .70:
                at, n = ((q.random() - .5) * w, q.random() * h, -d / 2 + .06), (0, .1, -1)
            elif face < .94:
                at, n = ((q.random() - .5) * w, h - .06, (q.random() - .5) * d), (0, 1, 0)
            else:
                e = 1 if face < .97 else -1
                at, n = (e * (w / 2 - .05), q.random() * h, (q.random() - .5) * d), (e, .1, 0)
            dd = np.array(n) * .55 + (q.random(3) - .5) * 1.2
            uu = np.cross(dd, q.random(3) - .5)
            k = (.55 + .45 * at[1] / h) * (.84 + .3 * q.random())
            part.card(np.array(at) - dd * s * .2, dd, s, s, "leaves", cell(ROUND, 2), np.array(n) + (0, .35, 0), col=np.array([.82, .94, .74]) * k, up=uu / max(np.linalg.norm(uu), 1e-3))
    m.solid((0, h / 2, 0), (w, h, d - .08), tag="Hedge")
    m.note(far_from=22.0, no_shadow=["hedge_far"])
    return m


def tuft(name, spec, seed):
    """One small mesh to be drawn many times. `spec` = (cell, how many, width, height, lean, colour)."""
    m, q = Model(name), np.random.default_rng(seed)
    p = m.part(name + "_mesh", shade=False)
    for index, n, w, h, lean, col in spec:
        for i in range(n):
            a = i * 2.4 + q.random()
            at = np.array([math.cos(a), 0, math.sin(a)]) * .10 * q.random() * (2 if n > 4 else 1)
            s = .8 + .4 * q.random()
            p.card(at - (0, .02, 0), (lean * math.cos(a), 1, lean * math.sin(a)), w * s, h * s, "plants", cell(index), (0, 1, .15), col=np.array(col) * (.85 + .2 * q.random()), up=(-math.sin(a), 0, math.cos(a)))
    m.note(instanced=True)
    return m


BUSHES = {
    "bush_round": lambda: bush("bush_round", ROUND, (.92, 1.0, .80), .62, .95, 330, .24, 1),
    "bush_flower": lambda: bush("bush_flower", BROAD, (.90, 1.0, .84), .72, 1.15, 210, .28, 2, blossom=(14, (1.0, .80, .86))),
    "bush_tall": lambda: bush("bush_tall", NARROW, (.95, 1.0, .86), .60, 1.9, 340, .34, 3),
    "bush_fern": lambda: rosette("bush_fern", 6, (.92, 1.0, .82), 30, .30, .78, 1.15, 5),
    "bush_lavender": lambda: rosette("bush_lavender", 15, (1.0, 1.0, 1.0), 46, .26, .58, .85, 6),
}
TUFTS = {
    "grass_short": ([(0, 4, .30, .17, .35, (.70, .82, .54))], 1),
    "grass_tall": ([(1, 4, .34, .46, .38, (.60, .74, .44)), (0, 3, .34, .24, .4, (.68, .80, .52))], 2),
    "flowers_white": ([(2, 2, .24, .26, .35, (1, 1, 1)), (0, 2, .28, .16, .4, (.70, .82, .54))], 3),
    "flowers_yellow": ([(4, 2, .24, .26, .35, (1, 1, 1)), (0, 2, .28, .16, .4, (.70, .82, .54))], 4),
    "flowers_blue": ([(5, 2, .24, .30, .35, (1, 1, 1)), (0, 2, .28, .18, .4, (.70, .82, .54))], 5),
    "flowers_pink": ([(3, 2, .24, .30, .35, (1, 1, 1)), (0, 2, .28, .18, .4, (.70, .82, .54))], 6),
}
def wood(name, make):
    """The far version of a tree as a model of its own, for the hills, drawn many at once."""
    src = make()
    m = Model(name)
    old = src.parts[src.name + "_far"]
    p = m.part(name + "_mesh", shade=False)
    for k in ("p", "n", "uv", "c", "f", "m", "count"):
        setattr(p, k, getattr(old, k))
    m.note(instanced=True)
    return m


WOODS = {"wood_oak": lambda: wood("wood_oak", tree_oak), "wood_pine": lambda: wood("wood_pine", tree_pine), "wood_birch": lambda: wood("wood_birch", tree_birch)}
TREES = {"tree_oak": tree_oak, "tree_birch": tree_birch, "tree_pine": tree_pine, "tree_willow": tree_willow, "tree_apple": tree_apple, "tree_poplar": tree_poplar}
NAMES = [*TREES, *WOODS, *BUSHES, "hedge", *TUFTS]


def build(name):
    m = {**TREES, **WOODS}[name]() if name in TREES or name in WOODS else BUSHES[name]() if name in BUSHES else hedge() if name == "hedge" else tuft(name, *TUFTS[name])
    m.folder = "green"
    m.light = dict(near=.6, far=2, rays=24, strength=.6, room=0, ground=True)
    return m
