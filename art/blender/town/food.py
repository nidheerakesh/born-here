"""Raw food, its cut pieces, dry goods and ready food. Sizes follow piece_g in data/items.json."""
import math
import numpy as np
from atlases import FOOD
from decor import crate as slat_crate
from furniture import DARK, jar as jar_shape
from kit import Model, cell, tint, turn

C = {k: cell(i, inset=.02) for i, k in enumerate(FOOD)}
FLESH = C["flesh"]


def lump(seed, k=.05):
    """Gentle unevenness for round things."""
    r = np.random.default_rng(seed).random(6) * 6.28
    return lambda t, h: 1 + k * (.5 * math.sin(2 * t + r[0] + h * 2) + .3 * math.sin(3 * t + r[1] - h * 3) + .4 * math.sin(h * 3 + r[2]) * math.sin(t + r[3]))


def body(p, c, r, skin, shape, nu=20, nv=14, rot=None):
    p.ball(c, r, "food", None, nu, nv, cell=C[skin], shape=shape, rot=rot)


def disc(p, c, r, name, up=1, colour=None, n=20, rot=None, squash=(1, 1)):
    """A cut face."""
    R = np.eye(3) if rot is None else rot
    t = np.linspace(0, 2 * math.pi, n + 1)[:-1]
    pts = [R @ np.array([math.cos(a) * r * squash[0], 0, math.sin(a) * r * squash[1]]) + c for a in t]
    uv = [C[name](.5 + .47 * math.cos(a), .5 + .47 * math.sin(a)) for a in t]
    p.add([np.asarray(c, float)] + pts, [R @ (0, up, 0)] * (n + 1), [C[name](.5, .5)] + uv, [[0, i + 1, (i + 1) % n + 1] for i in range(n)], "food", tint("plain", colour) if colour else None)


def block(p, c, s, faces, yaw=0, pitch=0, soft=.12, seed=0, colour=None):
    """A cut chunk: a slightly uneven box. faces = names for (sides, top)."""
    r = np.random.default_rng(seed)
    h, R = np.asarray(s, float) / 2, turn(yaw, pitch)
    v = {(x, y, z): np.array([x, y, z]) * h * (1 + (r.random(3) - .5) * soft * 2) for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)}
    cc = tint("plain", colour) if colour else None
    for ax in range(3):
        a, b = [q for q in range(3) if q != ax]
        for sg in (-1, 1):
            q = []
            for sa, sb in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                k = [0, 0, 0]; k[ax], k[a], k[b] = sg, sa, sb
                q.append(v[tuple(k)])
            n = np.cross(q[1] - q[0], q[3] - q[0]); n = n / np.linalg.norm(n) * (1 if n[ax] * sg > 0 else -1)
            # a narrow softened rim keeps the cut from looking like a toy brick
            m_ = sum(q) / 4
            inner = [m_ + (w - m_) * .86 + n * min(h) * .05 for w in q]
            f = C[faces[1] if ax == 1 and sg > 0 else faces[0]]
            o = r.random(2) * .4
            uv = [f(o[0] + .55 * i, o[1] + .55 * j) for i, j in ((.07, .07), (.93, .07), (.93, .93), (.07, .93))] + [f(o[0] + .55 * i, o[1] + .55 * j) for i, j in ((0, 0), (1, 0), (1, 1), (0, 1))]
            pts = [R @ w + c for w in inner + q]
            nn = [R @ n] * 4 + [R @ (n + (w / h) * .8) for w in q]
            p.add(pts, nn, uv, [[0, 1, 2, 3]] + [[4 + i, 4 + (i + 1) % 4, (i + 1) % 4, i] for i in range(4)], "food", cc)


def half(p, c, r, skin, cut, shape, rot=None, nu=20, nv=8):
    """The lower half of a round thing, cut face up."""
    R = np.eye(3) if rot is None else rot
    r = np.ones(3) * np.asarray(r, float)

    def fn(u, v):
        t, h = u * 2 * math.pi, -math.cos(v * math.pi / 2)
        w = math.sqrt(max(0, 1 - h * h))
        return R @ (np.array([w * math.cos(t), h, w * math.sin(t)]) * r * shape(t, h)) + c
    p.grid(fn, nu, nv, "food", None, uv=lambda u, v: C[skin](u, v * .5), flip=True)
    N = p.n[-1].reshape(nv + 1, nu + 1, 3)
    N[:, 0] = N[:, -1] = (N[:, 0] + N[:, -1]) / 2; N[0] = R @ (0, -1, 0)
    ring = [R @ (np.array([math.cos(t), 0, math.sin(t)]) * r * shape(t, 0)) + c for t in np.linspace(0, 2 * math.pi, nu + 1)[:-1]]
    uv = [C[cut](.5 + .47 * math.cos(t), .5 + .47 * math.sin(t)) for t in np.linspace(0, 2 * math.pi, nu + 1)[:-1]]
    p.add([np.asarray(c, float)] + ring, [R @ (0, 1, 0)] * (nu + 1), [C[cut](.5, .5)] + uv, [[0, i + 1, (i + 1) % nu + 1] for i in range(nu)], "food")


def slice_(p, y, r, thick, skin, cut, shape=lambda t: 1.0, n=20):
    pts = lambda k: [(math.cos(t) * r * shape(t), y + k * thick, math.sin(t) * r * shape(t)) for t in np.linspace(0, 2 * math.pi, n + 1)[:-1]]
    for k, s in ((0, -1), (1, 1)):
        q = pts(k)
        p.add([(0, y + k * thick, 0)] + q, [(0, s, 0)] * (n + 1), [C[cut](.5, .5)] + [C[cut](.5 + .47 * math.cos(t), .5 + .47 * math.sin(t)) for t in np.linspace(0, 2 * math.pi, n + 1)[:-1]], [[0, i + 1, (i + 1) % n + 1] for i in range(n)], "food")
    p.grid(lambda u, v: (math.cos(u * 6.28318) * r * shape(u * 6.28318), y + v * thick, math.sin(u * 6.28318) * r * shape(u * 6.28318)), n, 1, "food", None, uv=lambda u, v: C[skin](u, .4 + v * .1), flip=True)


def leafy(p, at, n, cell_index, s, spread=.7, up=.8, seed=1, bend=.2):
    r, c = np.random.default_rng(seed), cell(cell_index)
    for k in range(n):
        a = k * 2.4 + r.random()
        d = (math.cos(a) * spread, up, math.sin(a) * spread)
        q = s * (.75 + .5 * r.random())
        p.card(at, d, q, q, "plants", c, (d[0], 1, d[2]), rows=2, bend=bend, up=(-math.sin(a), .1, math.cos(a)))


# --- vegetables ------------------------------------------------------------------------------

def _onion(t, h):
    return (1 - .10 * max(0, abs(h) - .75) * 2) * (1 + .5 * max(0, h - .88) ** 1.2 * 3)


def onion(p, m):
    body(p, (0, .0235, 0), (.0270, .0240, .0270), "onion", lambda t, h: _onion(t, h) * lump(3, .03)(t, h), 22, 16)
    for k in range(3):
        p.tube([(0, .046, 0), (.002 * k - .002, .056, .001 * k), (.004 * k - .005, .064, .003 - .002 * k)], [.0035, .0018, .0006], "food", None, n=5, cell=C["onion"])
    for k in range(7):
        a = k * .9
        p.tube([(.003 * math.cos(a), .002, .003 * math.sin(a)), (.007 * math.cos(a), .0005, .007 * math.sin(a))], [.0006, .0002], "plain", (190, 170, 130), n=3)


def onion_half(p, m):
    half(p, (0, .0265, 0), .0268, "onion", "onion_cut", lambda t, h: 1 + .02 * math.sin(3 * t))


def onion_slice(p, m):
    slice_(p, 0, .0245, .005, "onion", "onion_cut", lambda t: 1 + .02 * math.sin(2 * t))


def onion_dice(p, m):
    # curved bits, as an onion falls apart into layers
    for k, (x, z) in enumerate(((-.007, -.004), (.006, -.006), (.001, .007))):
        block(p, (x, .0030 + .0008 * k, z), (.010, .0050, .008), ("flesh", "onion_cut"), yaw=40 * k, pitch=6 * k, seed=k, colour=(246, 238, 228))


def _tomato(t, h):
    return 1 + .035 * abs(math.cos(t * 2.5)) * (.4 + .6 * abs(h)) - .16 * max(0, h - .72) * 2.2 - .06 * max(0, -h - .85) * 3


def tomato(p, m):
    body(p, (0, .0245, 0), (.0285, .0255, .0285), "tomato", _tomato, 26, 16)
    for k in range(5):
        a = k * 1.257
        d = np.array([math.cos(a), 0, math.sin(a)])
        s = np.array([-math.sin(a), 0, math.cos(a)])
        q = [(0, .0450, 0), d * .008 + (0, .0468, 0), d * .015 + (0, .0452, 0), d * .020 + (0, .0470, 0)]
        w = [.0015, .0026, .0018, .0002]
        P = [np.asarray(o) + s * e * ww for o, ww in zip(q, w) for e in (-1, 1)]
        for sg in (1, -1):
            p.add([v + (0, .0002 * sg, 0) for v in P], [(0, sg, 0)] * 8, [C["greens"](.3 + .3 * (i % 2), i / 8) for i in range(8)], [[2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2] for i in range(3)], "food")
    p.tube([(0, .044, 0), (.001, .050, 0), (.003, .054, .001)], [.0018, .0014, .0017], "food", None, n=6, cell=C["greens"])


def tomato_half(p, m):
    half(p, (0, .0265, 0), .0280, "tomato", "tomato_cut", lambda t, h: 1 + .03 * abs(math.cos(t * 2.5)))


def tomato_slice(p, m):
    slice_(p, 0, .0262, .006, "tomato", "tomato_cut", lambda t: 1 + .03 * abs(math.cos(t * 2.5)), 24)


def tomato_dice(p, m):
    for k, (x, z) in enumerate(((-.008, 0), (.007, -.005))):
        block(p, (x, .0055, z), (.013, .010, .011), ("tomato_cut", "tomato"), yaw=25 + 50 * k, seed=9 + k, soft=.2)


def potato(p, m):
    f = lump(11, .14)
    body(p, (0, .0215, 0), (.0365, .0225, .0245), "potato", f, 22, 14, rot=turn(0, 0, 4))


def potato_half(p, m):
    f = lump(11, .10)
    half(p, (0, .022, 0), (.036, .0225, .0245), "potato", "flesh", f)
    p.c[-1] = p.c[-1] * tint("plain", (244, 222, 150))


def potato_dice(p, m):
    block(p, (0, .0085, 0), (.018, .017, .017), ("flesh", "flesh"), yaw=20, seed=4, colour=(244, 224, 156))


def potato_slice(p, m):
    slice_(p, 0, .0215, .006, "potato", "flesh", lambda t: 1 + .12 * math.cos(2 * t))
    for i in (-3, -2):
        p.c[i] = p.c[i] * tint("plain", (244, 224, 156))


def _egg(t, h):
    return 1.0


def egg(p, m):
    r = turn(20, 0, 90)
    q = lambda t, h: 1 - .10 * h * (1 - h * h) ** .5 * 1.0
    p.ball((0, .0215, 0), (.0215, .0285, .0215), "food", None, 20, 14, cell=FLESH, shape=q, rot=r)
    p.c[-1] = p.c[-1] * tint("plain", (232, 190, 150))


def _shell(p, big):
    n, k = 22, 7
    rng = np.random.default_rng(5 + big)
    jag = rng.random(n) * .22
    jag = np.append(jag, jag[0])
    for s, rr in ((1, 1.0), (-1, .978)):
        def fn(u, v):
            t = u * 2 * math.pi
            top = .02 + jag[int(round(u * n)) % n]
            h = -1 + (1 + top) * v
            w = math.sqrt(max(0, 1 - h * h))
            hh = h if big else h * 1.22
            return np.array([w * math.cos(t) * .0215, hh * .0265, w * math.sin(t) * .0215]) * rr + (0, .0265 if big else .0323, 0)
        p.grid(fn, n, k, "food", (232, 190, 150) if s > 0 else (250, 246, 238), uv=lambda u, v: FLESH(u, v), flip=s > 0, col=None)
        p.c[-1] = np.ones_like(p.c[-1]) * tint("plain", (232, 190, 150) if s > 0 else (250, 246, 238))
        N = p.n[-1].reshape(k + 1, n + 1, 3); N[0] = (0, -s, 0)


def egg_shell_a(p, m):
    _shell(p, 1)


def egg_shell_b(p, m):
    _shell(p, 0)


def egg_yolk(p, m):
    p.ball((0, .0072, 0), (.0175, .0098, .0175), "gloss", (240, 160, 30), 20, 10, shape=lambda t, h: 1 if h > -.72 else .72 / max(-h, .72))


def egg_white(p, m):
    f = lump(21, .25)
    prof = lambda v: .0045 * (1 - v ** 4) ** .5 + .0002
    p.grid(lambda u, v: (math.cos(u * 6.28318) * .046 * v * f(u * 6.28318, 0), prof(v), math.sin(u * 6.28318) * .040 * v * f(u * 6.28318, 0)), 26, 6, "jar", (250, 244, 220), flip=True)
    p.n[-1][:27] = (0, 1, 0)


# --- fish and meat ---------------------------------------------------------------------------

def _fish_radius(x):
    """Half height and half thickness along the body, 0 nose to 1 tail root."""
    y = .033 * (math.sin(math.pi * min(1, x * .93 + .035) ** .72) ** .85) + .0065 * x
    return y, y * (.52 - .22 * x)


def fish(p, m):
    """A whole small fish, 24 cm, lying on its side."""
    L = .195
    nu, nv = 18, 22

    def fn(u, v):
        t = u * 2 * math.pi
        hh, ww = _fish_radius(v)
        k = 0 if v == 0 else 1
        return np.array([-L / 2 + v * L, .0165 + math.sin(t) * ww * k * (1 - .15 * (math.sin(t) < 0)), -math.cos(t) * hh * k])
    # belly to back follows the angle, so both sides carry the same picture
    p.grid(fn, nu, nv, "food", None, uv=lambda u, v: C["fish"](.02 + v * .96, .5 + .48 * math.cos(u * 2 * math.pi)), flip=False)
    N = p.n[-1].reshape(nv + 1, nu + 1, 3)
    N[:, 0] = N[:, -1] = (N[:, 0] + N[:, -1]) / 2; N[0] = (-1, 0, 0)
    fins = [([(L / 2 - .012, 0), (L / 2 + .040, .036), (L / 2 + .026, 0), (L / 2 + .040, -.034), (L / 2 - .012, -.004)], .55),
            ([(-.022, .030), (.012, .052), (.040, .040), (.048, .020)], .9), ([(.018, -.027), (.030, -.045), (.050, -.030), (.052, -.015)], .3), ([(-.040, -.029), (-.022, -.046), (-.008, -.031)], .3)]
    for pts, v in fins:
        for s in (1, -1):
            p.add([(x, .0165 + s * .0007, -z) for x, z in pts], [(0, s, 0)] * len(pts), [C["fish"](.5 + x * 3, v + z * 1.5) for x, z in pts], [[0, i, i + 1] for i in range(1, len(pts) - 1)], "food")
    p.add([(-.046, .0290, .004), (-.018, .0300, .012), (-.012, .0290, .003), (-.030, .0300, -.002)], [(0, 1, 0)] * 4, [C["fish"](.5, .3), C["fish"](.6, .3), C["fish"](.6, .4), C["fish"](.5, .4)], [[0, 1, 2, 3]], "food", (.75, .75, .75))


def fish_piece(p, m):
    """A steak cut across the fish, 100 g."""
    f = lambda t: 1 + .22 * math.cos(2 * t) - .05 * math.sin(t)
    slice_(p, 0, .040, .022, "fish", "fish_flesh", f, 24)
    p.tube([(0, .0215, -.004), (0, .0228, -.004)], .0045, "plain", (236, 224, 212), n=8)


def fish_dice(p, m):
    block(p, (0, .010, 0), (.026, .020, .022), ("fish_flesh", "fish_flesh"), yaw=15, seed=2, soft=.2)


def chicken(p, m):
    """A drumstick with thigh, skin on."""
    n = 14
    ts = np.linspace(0, 1, n)
    r = [.012 + .028 * math.sin(math.pi * min(1, (1 - t) * .82 + .10)) ** 1.4 for t in ts]
    r[0] = .017
    p.tube([(-.055 + .125 * t, .030 - .012 * t + .006 * math.sin(t * 3), .010 * math.sin(t * 2.6)) for t in ts], r, "food", None, n=18, cell=C["chicken"])
    p.ball((-.054, .029, 0), (.016, .022, .024), "food", None, 14, 8, cell=C["chicken"])
    p.tube([(.066, .0185, .005), (.086, .016, .003), (.094, .0155, .003)], [.0085, .0062, .0078], "plain", (236, 222, 200), n=10)
    for s in (-1, 1):
        p.ball((.098, .0155 , .003 + s * .0055), .0072, "plain", (240, 230, 212), 10, 6)


def chicken_piece(p, m):
    """Breast meat, 100 g."""
    f = lump(33, .16)
    p.ball((0, .015, 0), (.058, .0155, .036), "food", None, 22, 12, cell=C["chicken"], shape=lambda t, h: f(t, h) * (1 - .22 * math.cos(t)))


def chicken_dice(p, m):
    block(p, (0, .0105, 0), (.024, .021, .022), ("chicken", "chicken"), yaw=30, seed=6, soft=.28)


# --- fruit, roots and leaves -----------------------------------------------------------------

def _banana_path(n=14, L=1.0, a0=-1.0, a1=1.0):
    return [(math.sin(q) * .105, .0165 , math.cos(q) * .105 - .085) for q in np.linspace(a0, a1, n)]


def banana(p, m):
    n = 16
    pts = _banana_path(n)
    r = [.0045, .0060] + [.0165 * math.sin(math.pi * (.12 + .80 * i / (n - 4))) ** .55 for i in range(n - 3)] + [.0040]
    p.tube(pts, r, "food", None, n=10, cell=lambda u, v: C["banana"](u, 1 - v), twist=0)
    q, d = np.array(pts[0]), np.array(pts[0]) - pts[1]
    p.tube([q, q + d * .8, q + d * 1.5], [.0045, .0042, .0055], "food", (190, 190, 110), n=8, cell=lambda u, v: C["banana"](u, .97))


def banana_slice(p, m):
    slice_(p, 0, .0145, .008, "flesh", "flesh", lambda t: 1 + .02 * math.cos(5 * t), 16)
    for i in (-3, -2, -1):
        p.c[i] = p.c[i] * tint("plain", (246, 230, 170))
    for k in range(3):
        a = k * 2.094
        p.ball((math.cos(a) * .004, .0082, math.sin(a) * .004), (.0008, .0003, .0016), "plain", (70, 52, 38), 6, 4)


def garlic(p, m):
    n = 9
    body(p, (0, .0185, 0), (.0235, .0185, .0235), "garlic", lambda t, h: (1 + .07 * abs(math.sin(t * n / 2)) - .05) * (1 + .9 * max(0, h - .80) ** 1.1 * 2.2) * (1 - .1 * max(0, -h - .8) * 3), 36, 14)
    p.tube([(0, .038, 0), (.001, .048, 0), (.003, .058, .001)], [.0045, .0030, .0035], "food", None, n=8, cell=C["garlic"])


def garlic_clove(p, m):
    body(p, (0, .0062, 0), (.0068, .0145, .0062), "garlic", lambda t, h: 1 - .28 * max(0, h) + .12 * math.cos(t) * (1 - abs(h)), 12, 10, rot=turn(30, 0, 88))


def garlic_bit(p, m):
    for k in range(4):
        block(p, (.006 * math.cos(k * 1.7), .0014, .006 * math.sin(k * 1.7)), (.005, .0025, .004), ("flesh", "flesh"), yaw=50 * k, seed=k, colour=(246, 238, 206))


def ginger(p, m):
    for a, b, c, r, s in ((-.040, 0, 0, .0145, 1), (.0, .002, .004, .0165, 2), (.032, .0, -.002, .0130, 3)):
        body(p, (a, .0145 + b, c), (.026, r * .95, r), "ginger", lump(40 + s, .16), 16, 10, rot=turn(12 * s, 0, 5))
    body(p, (.004, .017, .024), (.0110, .0100, .0190), "ginger", lump(45, .16), 12, 8)
    body(p, (-.030, .018, -.019), (.0100, .0090, .0150), "ginger", lump(46, .16), 12, 8, rot=turn(-30))


def ginger_slice(p, m):
    slice_(p, 0, .0135, .0035, "ginger", "flesh", lambda t: 1 + .12 * math.cos(2 * t + 1), 14)
    for i in (-3, -2):
        p.c[i] = p.c[i] * tint("plain", (236, 212, 136))


def green_chilli(p, m):
    pts = [(-.040 + .085 * t, .0052, .012 * math.sin(t * 2.4)) for t in np.linspace(0, 1, 11)]
    r = [.0046, .0052, .0054, .0053, .0051, .0048, .0044, .0038, .0030, .0019, .0004]
    p.tube(pts, r, "food", None, n=9, cell=lambda u, v: C["chilli"](u, .85 - v * .8))
    p.tube([(-.040, .0052, 0), (-.045, .0056, -.001), (-.056, .0082, -.004)], [.0050, .0016, .0013], "food", (120, 150, 80), n=6, cell=C["greens"])


def chilli_ring(p, m):
    for s, r in ((1, .0050), (-1, .0036)):
        p.lathe([(r, 0), (r, .003)] if s > 0 else [(r, .003), (r, 0)], "food", None, n=12, cell=lambda u, v: C["chilli"](u, .5))
    p.lathe([(.0050, .003), (.0036, .003)], "food", None, n=12, cell=lambda u, v: FLESH(u, .5))
    p.c[-1] = p.c[-1] * tint("plain", (176, 200, 120))


def coconut(p, m):
    body(p, (0, .054, 0), (.052, .055, .052), "coconut", lump(50, .05), 26, 18)
    for k in range(3):
        a = k * 2.094
        p.ball((math.cos(a) * .012, .1055, math.sin(a) * .012), (.0050, .0016, .0050), "plain", (44, 30, 22), 8, 4)
    r = np.random.default_rng(4)
    for k in range(26):
        t, h = r.random() * 6.28, r.random() * 1.6 - .8
        w = math.sqrt(1 - h * h)
        q = np.array([w * math.cos(t) * .053, .054 + h * .055, w * math.sin(t) * .053])
        p.tube([q, q * (1.04, 1.0, 1.04) + (0, .006, 0), q * (1.08, 1, 1.08) + (.004 * math.sin(k), .010, 0)], [.0006, .0005, .0002], "plain", (150, 112, 72), n=3)


def coconut_half(p, m):
    f = lump(50, .04)
    half(p, (0, .054, 0), .0520, "coconut", "coconut", f, nu=26)
    p.f = p.f[:-26]; p.m = p.m[:-26]           # open it again: rim, white meat, hollow
    for (r0, y0, r1, y1, col, nm) in ((.0520, 0, .0475, 0, (92, 62, 42), "flesh"), (.0475, 0, .0385, 0, (250, 248, 240), "flesh")):
        p.lathe([(r0, .054 + y0), (r1, .054 + y1)], "food", None, n=26, cell=lambda u, v: C[nm](u, .5))
        p.c[-1] = p.c[-1] * tint("plain", col)
    p.lathe([(.0385, .054), (.034, .036), (.022, .022), (0, .0165)], "food", None, n=26, cell=FLESH)
    p.c[-1] = p.c[-1] * tint("plain", (250, 248, 240))


def coconut_piece(p, m):
    block(p, (0, .006, 0), (.030, .010, .020), ("flesh", "flesh"), yaw=10, seed=8, soft=.3, colour=(250, 248, 240))
    block(p, (0, .0014, 0), (.030, .0028, .020), ("coconut", "coconut"), yaw=10, seed=8, soft=.1)


def coriander(p, m):
    for k in range(9):
        a = k * .7
        p.tube([(-.085, .005 + .004 * math.sin(a), .008 * math.cos(a)), (0, .009 + .004 * math.sin(a), .012 * math.cos(a))], .0011, "plain", (120, 156, 78), n=4)
    r = np.random.default_rng(7)
    for k in range(11):
        a = k * 2.4
        p.card((-.02, .008, .008 * math.cos(a)), (1, .10 + .10 * math.sin(a), .55 * math.cos(a)), .085, .105, "plants", cell(11), (0, 1, .1), rows=2, bend=.05, up=(0, math.cos(a), math.sin(a) + .3))


def curry_leaves(p, m):
    c = cell(10)
    for k in range(3):
        p.card((-.055, .003 + .003 * k, (k - 1) * .012), (1, .05, (k - 1) * .25), .10, .13, "plants", c, (0, 1, 0), rows=2, bend=.03, up=(0, .15 * (k - 1), 1), col=(.7, .8, .6))


def choc(p, m):
    for i in range(5):
        for j in range(3):
            p.box((-.052 + i * .026, .0065, -.022 + j * .022), (.0245, .007, .0205), "gloss", (74, 44, 30), .0028, vary=.02)
    p.box((0, .0025, 0), (.130, .005, .066), "gloss", (74, 44, 30), .001)
    p.box((.034, .0052, 0), (.076, .0112, .073), "plain", (150, 62, 52), .002)
    p.box((.034, .0052, 0), (.030, .0118, .0735), "plain", (222, 196, 140), .001)


def choc_piece(p, m):
    p.box((0, .005, 0), (.0245, .010, .0205), "gloss", (74, 44, 30), .003)


# --- dry goods, oil and milk -----------------------------------------------------------------

def sack(p, m, fill, band, s=(.13, .17, .085)):
    """A cloth bag rolled open at the top so the contents show."""
    w, h, d = s

    def fn(u, v):
        t = u * 2 * math.pi
        e = .55
        sg = lambda a: math.copysign(abs(a) ** e, a)
        k = (1 + .07 * math.sin(v * 3.1)) * (.90 + .10 * min(1, v * 6)) * (1 + .015 * math.sin(t * 5 + v * 7))
        return (sg(math.cos(t)) * w / 2 * k, v * h * .80, sg(math.sin(t)) * d / 2 * k)
    p.grid(fn, 22, 6, "cloth", (206, 190, 158), flip=True)
    p.tube([fn(u, 1.0) for u in np.linspace(0, 1, 23)], .0068, "cloth", (206, 190, 158), n=7, ends=False)
    ring = [np.array(fn(u, .93)) for u in np.linspace(0, 1, 23)[:-1]]
    mid = np.array([0, h * .80, 0])
    p.add([mid] + ring, [(0, 1, 0)] + [(q[0] * 3, 1, q[2] * 4) for q in ring], [FLESH(.5, .5)] + [FLESH(.5 + q[0] * 3, .5 + q[2] * 3) for q in ring], [[0, i + 1, (i + 1) % 22 + 1] for i in range(22)], "food", tint("plain", fill))
    p.grid(lambda u, v: np.array(fn(.02 + u * .46, .28 + v * .30)) * (1.012, 1, 1.03), 10, 1, "cloth", band, flip=True)
    p.shut(0)


def grains(p, r, y, colour, size, n, seed=1, spread=(1, 1)):
    q = np.random.default_rng(seed)
    for _ in range(n):
        a, d = q.random() * 6.28, math.sqrt(q.random()) * r
        p.ball((math.cos(a) * d * spread[0], y, math.sin(a) * d * spread[1]), np.array(size) * (.8 + .4 * q.random()), "plain", np.clip(np.array(colour) * (.9 + .15 * q.random()), 0, 255), 5, 3, rot=turn(q.random() * 360, q.random() * 30))


def rice(p, m):
    sack(p, m, (244, 240, 226), (92, 128, 112))
    grains(p, .040, .1365, (246, 242, 230), (.0010, .0010, .0034), 46, spread=(1, .7))


def lentils(p, m):
    sack(p, m, (222, 158, 70), (176, 92, 60), (.12, .15, .08))
    grains(p, .036, .1205, (224, 150, 62), (.0026, .0012, .0026), 40, spread=(1, .7))


def flour(p, m):
    sack(p, m, (246, 242, 232), (196, 162, 92), (.13, .18, .09))


def sugar(p, m):
    jar_shape(p, (0, 0, 0), .042, .125, (250, 250, 248), (86, 116, 140), .72)


def salt(p, m):
    jar_shape(p, (0, 0, 0), .032, .080, (248, 248, 248), (150, 150, 146), .7)


def spice(colour, lid):
    def make(p, m):
        jar_shape(p, (0, 0, 0), .025, .075, colour, lid, .68)
    return make


def tea(p, m):
    p.lathe([(0, 0), (.036, 0), (.0375, .002), (.0375, .098), (.036, .100)], "iron", (78, 98, 84), n=22)
    p.lathe([(.0385, .078), (.0390, .080), (.0390, .102), (.036, .105), (0, .1055)], "metal", (196, 170, 112), n=22)
    p.lathe([(.0379, .030), (.0379, .062)], "plain", (226, 214, 184), n=22)
    grains(p, .0, .0, (50, 36, 26), (.001, .001, .001), 0)


def oil(p, m):
    p.lathe([(0, .004), (.030, .0), (.0345, .004), (.035, .155), (.027, .185), (.0135, .205), (.0130, .235), (.0155, .236), (.0155, .243), (.012, .244)], "jar", (225, 200, 90), n=22, crease=50)
    p.lathe([(0, .005), (.031, .005), (.0325, .152), (.025, .182), (.0125, .202), (0, .203)], "gloss", (214, 170, 40), n=18)
    p.lathe([(.0165, .226), (.0165, .251), (0, .252)], "plain", (190, 160, 60), n=14)


def milk(p, m):
    p.lathe([(0, 0), (.034, 0), (.038, .004), (.0385, .125), (.031, .165), (.0225, .185), (.0225, .208), (.0245, .211), (.0245, .218), (.0215, .219)], "jar", (250, 250, 250), n=24, crease=50)
    p.lathe([(0, .003), (.0350, .003), (.0355, .125), (.029, .158), (0, .160)], "gloss", (248, 246, 238), n=20)
    p.lathe([(.0255, .206), (.0262, .222), (0, .2235)], "metal", (208, 204, 190), n=18)


# --- ready food ------------------------------------------------------------------------------

def samosa(p, m):
    a, b, c, t = (np.array(q) for q in ((-.040, .002, .026), (.040, .002, .026), (0, .002, -.034), (0, .048, .004)))

    def side(q0, q1, q2):
        n = np.cross(q1 - q0, q2 - q0); n = n / np.linalg.norm(n)
        n = n if n @ ((q0 + q1 + q2) / 3 - (0, .015, 0)) > 0 else -n
        P, U, F, k = [], [], [], 7
        for i in range(k + 1):
            for j in range(k + 1 - i):
                u, v = i / k, j / k
                w = 1 - u - v
                q = q0 * w + q1 * u + q2 * v
                bulge = 27 * u * v * w
                P.append(q + n * (.0085 * bulge ** .6 + .0008 * math.sin(i * 3 + j * 2))); U.append(C["bread"](.1 + .8 * u, .1 + .8 * v))
        ix = lambda i, j: sum(k + 1 - q for q in range(i)) + j
        for i in range(k):
            for j in range(k - i):
                F.append([ix(i, j), ix(i + 1, j), ix(i, j + 1)])
                if i + j < k - 1:
                    F.append([ix(i + 1, j), ix(i + 1, j + 1), ix(i, j + 1)])
        P = np.array(P)
        N = [n + (q - (0, .018, 0)) * 14 for q in P]
        p.add(P, N, U, F, "food")
    for q in ((a, b, t), (b, c, t), (c, a, t), (a, b, c)):
        side(*q)


def bun(p, m):
    """A coiled cinnamon bun."""
    pts, r = [], []
    for i, t in enumerate(np.linspace(0, 1, 46)):
        a = t * 4.7 * math.pi
        d = .040 * (1 - t) ** .85
        pts.append((math.cos(a) * d, .016 + .010 * t, math.sin(a) * d)); r.append(.0098 + .0035 * t if 0 < i < 45 else .004)
    p.tube(pts, r, "food", None, n=9, cell=lambda u, v: C["bread"](u, (v * 4) % 1))
    p.ball((0, .013, 0), (.034, .012, .034), "food", (120, 74, 40), 16, 6, cell=C["bread"])
    q = np.random.default_rng(3)
    for k in range(18):
        i = q.integers(4, 44)
        p.box((pts[i][0], pts[i][1] + r[i] + .0004, pts[i][2]), (.0024, .0016, .0024), "plain", (250, 246, 236), 0, yaw=q.random() * 90)


def banana_chips(p, m):
    """An open paper bag of thin yellow rounds."""
    def fn(u, v):
        t = u * 2 * math.pi
        sg = lambda a: math.copysign(abs(a) ** .45, a)
        return (sg(math.cos(t)) * .042 * (1 + .04 * math.sin(t * 6) * v), v * (.095 + .004 * math.sin(t * 9)), sg(math.sin(t)) * .026 * (1 + .1 * v))
    p.grid(fn, 26, 4, "plain", (196, 160, 112), flip=True)
    p.grid(lambda u, v: np.array(fn(u, v)) * (.985, 1, .97), 26, 2, "plain", (170, 136, 94))
    q = np.random.default_rng(6)
    for k in range(22):
        R = turn(q.random() * 360, q.random() * 70 - 35, q.random() * 50 - 25)
        c = np.array([(q.random() - .5) * .064, .084 + q.random() * .012, (q.random() - .5) * .034])
        t = np.linspace(0, 6.28318, 11)[:-1]
        for s in (1, -1):
            p.add([c] + [R @ np.array([math.cos(a) * .0125, .0015 * math.cos(2 * a) + s * .0005, math.sin(a) * .0125]) + c for a in t], [R @ (0, s, 0)] * 11, [FLESH(.5, .5)] + [FLESH(.5 + .4 * math.cos(a), .5 + .4 * math.sin(a)) for a in t], [[0, i + 1, (i + 1) % 10 + 1] for i in range(10)], "food", tint("plain", (236, 192, 84)))


def sweet(p, m):
    """Layered nut pastry, cut as a diamond."""
    k = .026
    for i in range(6):
        y, f = .0035 + i * .0045, 1 - .015 * (i % 2)
        q = [np.array(v) * f for v in ((-k * 1.35, 0, 0), (0, 0, k * .85), (k * 1.35, 0, 0), (0, 0, -k * .85))]
        col = (150, 92, 48) if i == 2 else (226, 172, 96)
        for a, b in zip(q, q[1:] + q[:1]):
            n = np.cross((0, 1, 0), b - a)
            n = n if n @ (a + b) > 0 else -n
            p.add([a + (0, y - .0020, 0), b + (0, y - .0020, 0), b + (0, y + .0020, 0), a + (0, y + .0020, 0)], [n] * 4, [C["bread"](*w) for w in ((0, 0), (1, 0), (1, .15), (0, .15))], [[0, 1, 2, 3]], "food", tint("plain", (min(col[0] * 1.1, 255), col[1] * 1.1, col[2] * 1.1)))
        p.add([v + (0, y + .0020, 0) for v in q], [(0, 1, 0)] * 4, [C["bread"](*w) for w in ((0, .5), (.5, 1), (1, .5), (.5, 0))], [[0, 1, 2, 3]], "food")
        p.add([v + (0, y - .0020, 0) for v in q], [(0, -1, 0)] * 4, [(0, 0)] * 4, [[0, 1, 2, 3]], "plain", (.2, .1, .05))
    grains(p, .008, .0288, (128, 160, 70), (.0017, .0012, .0017), 16)


def tea_cup(p, m):
    from props import cup
    cup(m, p, (206, 200, 184))
    p.lathe([(0, .070), (.0370, .070)][::-1], "gloss", (150, 88, 44), n=24)


def fish_on_line(p, m):
    """Hangs head up from the end of a line at the origin."""
    p.push((0, -.36, 0), rot=np.array([[0, 0, -1], [-1, 0, 0], [0, 1, 0]], float))
    fish(p, m)
    p.pop()
    p.tube([(0, 0, 0), (.002, -.12, .001), (0, -.262, -.010)], .0004, "plain", (222, 222, 210), n=3, ends=False)
    p.tube([(0, -.255, -.012), (0, -.270, -.012), (.004, -.278, -.012), (.007, -.270, -.012)], .0009, "chrome", n=5)


POWDER = {"chilli": ((170, 24, 8), (120, 50, 40)), "turmeric": ((230, 140, 0), (190, 130, 50))}
LIST = {        # name: (function, grams, half size of its solid box or None to measure)
    "onion": (onion, 60), "onion_half": (onion_half, 30), "onion_slice": (onion_slice, 8), "onion_dice": (onion_dice, 1),
    "tomato": (tomato, 70), "tomato_half": (tomato_half, 35), "tomato_slice": (tomato_slice, 12), "tomato_dice": (tomato_dice, 3),
    "potato": (potato, 80), "potato_half": (potato_half, 40), "potato_dice": (potato_dice, 5), "potato_slice": (potato_slice, 8),
    "egg": (egg, 50), "egg_shell_a": (egg_shell_a, 3), "egg_shell_b": (egg_shell_b, 3), "egg_yolk": (egg_yolk, 17), "egg_white": (egg_white, 30),
    "fish": (fish, 100), "fish_piece": (fish_piece, 100), "fish_dice": (fish_dice, 12), "chicken": (chicken, 250), "chicken_piece": (chicken_piece, 100), "chicken_dice": (chicken_dice, 12),
    "banana": (banana, 100), "banana_slice": (banana_slice, 6), "garlic": (garlic, 30), "garlic_clove": (garlic_clove, 4), "garlic_bit": (garlic_bit, 1),
    "ginger": (ginger, 30), "ginger_slice": (ginger_slice, 3), "green_chilli": (green_chilli, 5), "chilli_ring": (chilli_ring, 1),
    "coconut": (coconut, 400), "coconut_half": (coconut_half, 200), "coconut_piece": (coconut_piece, 10), "coriander": (coriander, 20), "curry_leaves": (curry_leaves, 10),
    "choc": (choc, 100), "choc_piece": (choc_piece, 7), "rice": (rice, 1000), "lentils": (lentils, 800), "flour": (flour, 1000), "sugar": (sugar, 500), "salt": (salt, 250),
    "chilli": (spice(*POWDER["chilli"]), 60), "turmeric": (spice(*POWDER["turmeric"]), 60), "tea": (tea, 150), "oil": (oil, 500), "milk": (milk, 500),
    "samosa": (samosa, 60), "bun": (bun, 70), "banana_chips": (banana_chips, 100), "sweet": (sweet, 40), "tea_cup": (tea_cup, 400), "fish_on_line": (fish_on_line, 100)}
NAMES = list(LIST)


def build(name):
    make, grams = LIST[name]
    m = Model(name)
    m.folder = "food"
    p = m.part(name + "_mesh")
    make(p, m)
    if not m.boxes:
        q = np.concatenate(p.p)
        a, b = q.min(0), q.max(0)
        m.solid((a + b) / 2, np.maximum((b - a) * .9, .003), tag="Food")
    m.light = dict(near=.03, far=.06, rays=32, strength=.2 if name in ("coriander", "curry_leaves") else .6, room=0, ground=True)
    m.note(body="RigidBody3D", mass=max(grams / 1000, .002), meta={"kind": name})
    return m
