"""Street furniture, fence pieces and headstones."""
import math
import numpy as np
from decor import *
from furniture import *
from kit import Model, _soft, turn
from places import OLD, bench, rail_fence, well
from shell import board

NAMES = ["bench", "lamp", "bin", "washing_line", "fence_picket", "fence_rail", "public_well", "letter_box", "planter", "headstone_1", "headstone_2", "headstone_3", "grave_mound"]
DARK = (58, 68, 64)


def lamp(m):
    """A cast post with a small lantern; the lit glass is its own part."""
    p = m.part("post")
    p.lathe([(.13, -.1), (.13, .10), (.10, .14), (.095, .50), (.075, .56), (.052, .62), (.044, 2.0), (.060, 2.03), (.060, 2.08), (.040, 2.12), (.032, 3.05), (.070, 3.09), (.075, 3.14)], "iron", DARK, n=12, crease=35)
    for k in range(4):
        a = math.radians(45 + 90 * k)
        p.tube([(.085 * math.cos(a), 3.12, .085 * math.sin(a)), (.135 * math.cos(a), 3.50, .135 * math.sin(a))], .009, "iron", DARK, n=5)
    p.lathe([(.20, 3.50), (.19, 3.53), (.08, 3.66), (.03, 3.70), (.028, 3.76), (0, 3.79)], "iron", DARK, n=4, crease=20, rot=turn(45)); p.lathe([(0, 3.505), (.20, 3.50)], "iron", (200, 196, 184), n=4, crease=20, rot=turn(45))
    g = m.part("lamp_light", (0, 3.3, 0), shade=False)
    g.lathe([(0, 3.15), (.030, 3.16), (.050, 3.24), (.050, 3.34), (.030, 3.42), (0, 3.43)], "glow", None, n=10)
    h = m.part("lamp_glass", (0, 3.3, 0), shade=False)
    for k in range(4):
        a, b = math.radians(45 + 90 * k), math.radians(135 + 90 * k)
        q = [(.09 * math.cos(a), 3.14, .09 * math.sin(a)), (.09 * math.cos(b), 3.14, .09 * math.sin(b)), (.137 * math.cos(b), 3.50, .137 * math.sin(b)), (.137 * math.cos(a), 3.50, .137 * math.sin(a))]
        c = (a + b) / 2
        h.add(q, [(math.cos(c), -.1, math.sin(c))] * 4, [(0, 0)] * 4, [[3, 2, 1, 0]], "glass")
    m.solid((0, 1.7, 0), (.22, 3.4, .22), tag="Post")
    m.info["lights"] = [{"name": "lamp_omni", "at": [0, 3.05, 0], "range": 11.0, "energy": 2.6}]


def bin(m):
    """Slatted bin with a lift-off lid."""
    p = m.part("bin_body")
    p.lathe([(0, .05), (.20, .05), (.20, .74), (.185, .74), (.185, .07), (0, .07)], "iron", (78, 84, 82), n=18)
    for k in range(16):
        a = k / 16 * 6.2832
        p.box((.222 * math.cos(a), .41, .222 * math.sin(a)), (.072, .68, .020), "wood", (142, 112, 80), .004, yaw=90 - math.degrees(a), vary=.12)
    for y in (.16, .66):
        p.lathe([(.236, y - .015), (.240, y - .015), (.240, y + .015), (.236, y + .015)], "iron", DARK, n=24)
    for k in range(3):
        a = k * 2.094
        p.cyl((.15 * math.cos(a), 0, .15 * math.sin(a)), (.15 * math.cos(a), .06, .15 * math.sin(a)), .02, "iron", DARK, n=6)
    l = m.part("bin_lid", (0, .75, -.20), "bin_body")
    l.lathe([(.245, .75), (.245, .775), (.13, .83), (.115, .83), (.115, .815), (.235, .76), (.235, .75)], "iron", DARK, n=24)
    m.solid((0, .41, 0), (.44, .82, .44), tag="Bin")


def washing_line(m):
    """Two posts, a sagging line, a family's clothes; each garment hangs on its own part so the wind can take it."""
    p = m.part("posts")
    for s in (-1, 1):
        p.box((s * 2.4, .95, 0), (.09, 2.1, .09), "wood", OLD, .008, roll=1.5 * s); p.box((s * 2.42, 1.90, 0), (.07, .07, .80), "wood", OLD, .006)
        m.solid((s * 2.4, .95, 0), (.12, 1.9, .12), tag="Post")
    low = lambda x: 1.93 - .13 * (1 - (x / 2.4) ** 2)
    for z in (-.34, .34):
        p.tube([(x, low(x), z) for x in np.linspace(-2.4, 2.4, 9)], .004, "plain", (214, 212, 202), n=4)
    items = ((-1.75, .34, .95, 1.15, (232, 230, 220), 0), (-.70, .34, .46, .60, (92, 132, 140), 1), (.05, .34, .50, .62, (190, 104, 78), 1), (.85, .34, .42, .80, (72, 84, 104), 2), (1.65, .34, .60, .42, (206, 176, 106), 0), (-1.2, -.34, 1.25, .95, (170, 186, 164), 0), (.45, -.34, .36, .46, (226, 206, 200), 1), (1.35, -.34, .55, .75, (150, 164, 180), 0))
    for i, (x, z, w, h, c, kind) in enumerate(items, 1):
        g = m.part(f"cloth_{i}", (x, low(x), z))
        cloth(g, x, low(x) + .01, z, w, h, c, kind, i)
        for s in (-1, 1):
            g.box((x + s * w * .40, low(x) + .005, z), (.010, .055, .022), "wood", (206, 172, 122), 0)
    m.note(ends={"cloth": 60.0})


def cloth(p, x, y, z, w, h, colour, kind, seed):
    """0 a flat sheet or towel, 1 a shirt hung by its hem, 2 trousers."""
    wave = lambda u, v: (.018 + .035 * v) * math.sin(u * (5 + seed % 3) + seed) * (.4 + v) + .01 * _soft((u * 6 + seed, v * 5, 0))
    if kind == 2:
        for s in (-1, 1):
            p.grid(lambda u, v: (x + s * w * (.25 + (.02 + .02 * v)) + (u - .5) * w * (.49 - .10 * v), y - h * v, z + wave(u + s, v)), 5, 7, "cloth", colour, two=True)
        return
    p.grid(lambda u, v: (x + (u - .5) * w * (1 - .03 * v), y - h * v - .02 * math.sin(u * math.pi) * (1 - v), z + wave(u, v)), 8, 7, "cloth", colour, two=True)
    if kind == 1:
        for s in (-1, 1):
            a, b = np.array([x + s * w * .42, y - h * .84, z + .012]), np.array([x + s * w * .60, y - h * 1.32, z + .03 * s])
            p.grid(lambda u, v: tuple(a + (b - a) * v + np.array([(u - .5) * w * .27 * (1 - .25 * v), (u - .5) * s * .10, wave(u + 2, v) * .8])), 4, 6, "cloth", np.array(colour) * .94, two=True)


def fence_picket(m):
    """Two metres of painted pickets; pieces join end to end."""
    p = m.part("picket")
    q = p.rng
    c = np.array((214, 212, 200))
    for x in (-1.0,):
        p.box((x + .045, .47, -.05), (.085, 1.08, .085), "paint", c * .96, .008, skip=("-y",))
    for y in (.27, .70):
        p.box((0, y, -.035), (2.0, .07, .035), "paint", c * .92, 0)
    for i in range(15):
        x = -1 + (i + .5) * 2 / 15
        h = .90 + (q.random() - .5) * .025
        p.push((x, 0, 0), roll=(q.random() - .5) * 2.4)
        p.box((0, h / 2 + .03, 0), (.078, h - .06, .018), "paint", c * (.90 + .14 * q.random()), 0, skip=("+y",))
        t = [(-.039, h, .009), (.039, h, .009), (0, h + .055, .009), (-.039, h, -.009), (.039, h, -.009), (0, h + .055, -.009)]
        cc = tint("paint", c)
        p.add(t, [(0, .2, 1)] * 3 + [(0, .2, -1)] * 3, [(0, 0), (.04, 0), (.02, .03)] * 2, [[0, 1, 2], [5, 4, 3]], "paint", cc)
        p.add([t[1], t[4], t[5], t[2], t[3], t[0], t[2], t[5]], [(.8, .6, 0)] * 4 + [(-.8, .6, 0)] * 4, [(0, 0)] * 8, [[0, 1, 2, 3], [4, 5, 6, 7]], "paint", cc)
        p.pop()
    m.solid((0, .5, -.02), (2.0, 1.0, .10), tag="Fence")


def fence_rail(m):
    rail_fence(m, m.part("rails"), [(-1.2, 0), (1.2, 0)], 2.4)


def letter_box(m):
    p = m.part("letter_box")
    p.box((0, .50, 0), (.08, 1.1, .08), "wood", OLD, .006)
    p.push((0, 1.12, 0))
    c = (84, 116, 128)
    p.box((0, .06, 0), (.20, .12, .36), "iron", c, .006)
    p.grid(lambda u, v: (.10 * math.cos(math.pi * u), .12 + .10 * math.sin(math.pi * u), (v - .5) * .36), 10, 1, "iron", c, flip=True)
    for s in (-1, 1):
        a = np.linspace(0, math.pi, 11)
        p.add([(0, .12, s * .18)] + [(.10 * math.cos(k), .12 + .10 * math.sin(k), s * .18) for k in a], [(0, 0, s)] * 12, [(0, 0)] * 12, [[0, k + 1, k + 2][::s] for k in range(10)], "iron", tint("iron", c))
    p.box((0, .15, .186), (.05, .012, .012), "metal", STEEL, .002); p.box((.108, .16, .05), (.006, .10, .018), "iron", (190, 74, 56), 0)
    p.pop()
    m.solid((0, .65, 0), (.20, 1.3, .36), tag="Box")


def planter(m):
    """Half a barrel full of flowers."""
    p = m.part("planter")
    p.lathe([(0, 0), (.27, 0), (.33, .38), (.30, .38), (.29, .32), (0, .32)], "wood", (140, 108, 76), n=20)
    for y, r in ((.08, .286), (.30, .322)):
        p.lathe([(r, y - .02), (r + .006, y - .02), (r + .010, y + .02), (r + .004, y + .02)], "iron", (92, 86, 80), n=20)
    p.lathe([(.29, .33), (0, .35)], "soil", (110, 94, 72), n=16)
    f = m.part("planter_plants", (0, .33, 0), shade=False)
    q = np.random.default_rng(8)
    for i in range(26):
        a, r = i * 2.4, .25 * math.sqrt((i + .5) / 26)
        d = (math.cos(a) * r * 2.2, 1, math.sin(a) * r * 2.2)
        k = (2, 4, 3, 5, 11, 11)[i % 6]
        f.card((r * math.cos(a), .32, r * math.sin(a)), d, .26, .28 + .12 * q.random(), "plants", cell(k), (0, 1, .1), up=(-math.sin(a), 0, math.cos(a)), col=np.ones(3) * (.8 + .2 * q.random()))
    m.solid((0, .2, 0), (.60, .40, .60), tag="Planter")


def stone(m, outline, d, colour, lean=0.0, mark=None):
    """A headstone from a half outline [(x, y)], a little sunken and leaning, on its base. No symbol, no words."""
    p = m.part("stone")
    p.push((0, 0, 0), pitch=lean, roll=lean * .6)
    pts = [(-x, y) for x, y in outline] + [(x, y) for x, y in outline[::-1]]
    if abs(pts[len(outline)][0]) < 1e-6:
        pts.pop(len(outline))
    pts = pts[::-1]                                   # counter-clockwise seen from the front
    c = tint("concrete", colour)
    n = len(pts)
    ctr = np.mean(pts, 0)
    b = .018
    ins = [tuple(np.array(q) + (ctr - q) / np.linalg.norm(ctr - q) * b) for q in pts]
    grime = lambda y: np.clip(.62 + .5 * y, 0, 1)
    for s in (1, -1):
        P = [(ctr[0], ctr[1], s * d / 2)] + [(x, y, s * d / 2) for x, y in ins]
        F = [[0, 1 + i, 1 + (i + 1) % n][::s] for i in range(n)]
        p.add(P, [(0, 0, s)] * (n + 1), [(q[0] / 1.6, q[1] / 1.6) for q in P], F, "concrete", np.array([c * grime(q[1]) for q in P]))
        ring = [(x, y, s * d / 2) for x, y in ins] + [(x, y, s * (d / 2 - b)) for x, y in pts]
        out = [np.array([x - ctr[0], y - ctr[1], 0]) / math.hypot(x - ctr[0], y - ctr[1]) for x, y in pts]
        p.add(ring, [o * .7 + (0, 0, s) for o in out] * 2, [(q[0] / 1.6, q[1] / 1.6) for q in ring], [[i, n + i, n + (i + 1) % n, (i + 1) % n][::s] for i in range(n)], "concrete", np.array([c * grime(q[1]) for q in ring]))
    side = [(x, y, z) for z in (d / 2 - b, -d / 2 + b) for x, y in pts]
    p.add(side, [o for o in out] * 2, [(k / n * 2, q[2] / 1.6) for k, q in enumerate(side)], [[i, n + i, n + (i + 1) % n, (i + 1) % n] for i in range(n)], "concrete", np.array([c * grime(q[1]) for q in side]))
    if mark:
        mark(p, d / 2)
    p.pop()
    w = max(x for x, y in outline)
    h = max(y for x, y in outline)
    p.box((0, .03, 0), (w * 2 + .16, .12, d + .14), "concrete", np.array(colour) * .92, .012)
    q = p.rng
    g = m.part("grass", shade=False)
    for i in range(9):
        x = (i / 8 - .5) * (w * 2 + .2)
        g.card((x, -.03, d / 2 + .10 + .03 * q.random()), (.2 * (q.random() - .5), 1, .35), .18, .13, "plants", cell(0), (0, 1, .3), col=np.array([.86, .94, .70]) * (.8 + .3 * q.random()), up=(0, 0, 1))
    m.solid((0, h / 2, 0), (w * 2 + .1, h, d + .08), tag="Stone")


def headstone_1(m):
    a = np.linspace(0, math.pi / 2, 7)
    stone(m, [(.27, 0), *[(.27 * math.cos(t), .58 + .20 * math.sin(t)) for t in a]], .10, (172, 168, 156), -2.5, lambda p, z: p.box((0, .47, z + .004), (.34, .20, .012), "concrete", (150, 146, 136), .004))


def headstone_2(m):
    stone(m, [(.33, 0), (.33, .46), (.30, .52), (0, .60)], .14, (128, 130, 132), 1.5, lambda p, z: p.box((0, .33, z + .003), (.44, .24, .010), "plain", (96, 98, 100), .003))


def headstone_3(m):
    stone(m, [(.24, 0), (.26, .30), (.23, .60), (.17, .74), (.06, .80), (0, .79)], .17, (178, 160, 136), -4)


def grave_mound(m):
    """Freshly turned earth with a bunch of flowers left on it; lies in front (+Z) of a headstone at its origin."""
    p = m.part("mound")
    f = lambda x, z: .24 * max(0, 1 - (abs(x) / .46) ** 2.6) ** .7 * max(0, 1 - (abs(z - 1.15) / 1.0) ** 5) ** .6
    p.grid(lambda u, v: ((u - .5) * 1.04, f((u - .5) * .94, .15 + 2.0 * v) + .035 * _soft((u * 9, 0, v * 17)) * (1 if .05 < u < .95 and .03 < v < .97 else 0) - .02, .12 + 2.06 * v), 14, 26, "soil", (150, 128, 100), flip=True)
    q = np.random.default_rng(2)
    for i in range(22):
        a, r = q.random() * 6.28, 1 + .15 * q.random()
        x, z, k = .52 * r * math.cos(a), 1.15 + 1.06 * r * math.sin(a), .02 + .03 * q.random()
        p.ball((x, k * .3, z), (k * 1.2, k * .8, k), "soil", (140, 118, 92), 6, 4)
    g = m.part("flowers", (0, .22, 1.1), shade=False)
    for i in range(15):
        a = -.5 + i / 14
        d = np.array([.85, .25 + .02 * (i % 4), a * 1.0])
        g.card((-.20, .23, 1.15), d, .13, .38 + .05 * (i % 3), "plants", cell((2, 3, 4, 11)[i % 4]), (0, 1, .2), up=(0, 0, 1))
    g.lathe([(.022, -.03), (.030, 0), (.022, .03)], "cloth", (206, 196, 172), at=(-.08, .265, 1.15), n=9, rot=turn(0, 0, 80))
    m.solid((0, .09, 1.15), (.8, .18, 1.9), tag="Mound")


def build(name):
    m = Model(name)
    if name == "bench":
        bench(m, m.part("bench_mesh"), (0, 0, 0), 0, 1.7)
    elif name == "public_well":
        well(m, (0, 0, 0), hood=(104, 116, 110))
    else:
        globals()[name](m)
    m.folder = "street"
    m.light = dict(near=.4, far=2, rays=32, strength=.85, room=0, ground=True)
    return m
