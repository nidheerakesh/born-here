"""The market hall and the cafe: open timber roofs on brick feet, stalls, scales, a serving bar."""
import math
import numpy as np
from atlases import FOOD
from decor import *
from furniture import *
from goods import on_shelf, on_stall
from kit import Model, cell, tint, turn
from merge import indoors, join
from shell import Wall, board, far_shell, floor, gable_roof, weatherboards

NAMES = ["market", "tea_stall"]
POST, IRONRED, SLATE = (206, 144, 92), (226, 88, 56), (96, 108, 132)
CREAM = (255, 246, 228)
AWNINGS = ((232, 84, 47), (246, 184, 66), (40, 160, 154))


def awning(p, x0, x1, y, z, drop, out, colour, stripe=CREAM, wide=.44, flap=.17):
    """A striped cloth roof that slopes from (y, z) towards -Z, with a scalloped edge."""
    n = max(3, round((x1 - x0) / wide)) | 1
    w = (x1 - x0) / n

    def fn(u, v):                       # the cloth sags a little; its last quarter is the hanging edge
        s, k = min(v / .75, 1), max(v - .75, 0) * 4
        a = u * math.pi
        return (x0 + w * (i + u), y - drop * s ** .9 - .03 * math.sin(s * math.pi) - k * flap * (.55 + .45 * math.sin(a)), z - out * s - .03 * k)
    for i in range(n):
        p.grid(fn, 4, 4, "cloth", stripe if i % 2 else colour, two=True)
    for x in (x0 + .04, x1 - .04):
        p.tube([(x, y - .02, z), (x, y - drop - .03, z - out)], .016, "paint", CREAM, n=5)
    p.tube([(x0, y - drop - .02, z - out), (x1, y - drop - .02, z - out)], .016, "paint", CREAM, n=5)


def bunting(p, a, b, sag=.28, gap=.34):
    """Little flags on a string from a to b."""
    a, b = np.array(a, float), np.array(b, float)
    n = max(3, round(np.linalg.norm(b - a) / gap))
    at = lambda t: a + (b - a) * t - (0, 4 * sag * t * (1 - t), 0)
    p.tube([at(t) for t in np.linspace(0, 1, 9)], .006, "plain", CREAM, n=3, ends=False)
    side = np.cross((b - a) / np.linalg.norm(b - a), (0, 1, 0))
    for i in range(n):
        q, r = at((i + .12) / n), at((i + .88) / n)
        low = (q + r) / 2 - (0, .24, 0) + side * .03 * math.sin(i * 2.1)
        c = tint("plain", (AWNINGS + ((255, 246, 228), (112, 178, 236)))[i % 5])
        for s in (1, -1):
            p.add([q, r, low], [side * s] * 3, [(0, 0)] * 3, [[0, 1, 2][::s]], "plain", c)


def post(m, p, x, z, h, s=.20, colour=POST, foot=.34):
    p.box((x, foot / 2 - .05, z), (s + .14, foot + .1, s + .14), "stone", (240, 226, 200), .03)
    p.box((x, (h + foot) / 2, z), (s, h - foot, s), "wood" if colour is POST else "paint", colour, .012, vary=.08)
    m.solid((x, h / 2, z), (s + .10, h, s + .10), tag="Post")


def brace(p, a, b, s=.10, colour=POST):
    board(p, a, b, s * 1.15, s, "wood", colour, .016, skip=("+x", "-x"))


def truss(p, x, z0, z1, eave, pitch, colour=POST):
    """Tie beam, two rafters, a king post and struts, across the hall at x."""
    mid, half = (z0 + z1) / 2, (z1 - z0) / 2
    top = eave + half * math.tan(math.radians(pitch))
    p.box((x, eave - .02, mid), (.14, .20, z1 - z0 - .5), "wood", colour, .010, vary=.05)
    for s in (-1, 1):
        brace(p, (x, eave + .02, mid + s * (half - .1)), (x, top - .16, mid), .15, colour)
        brace(p, (x, eave + .12, mid + s * .10), (x, eave + (top - eave) * .55, mid + s * half * .44), .09, colour)
    p.box((x, (eave + top) / 2, mid), (.13, top - eave - .1, .13), "wood", colour, .008)


def sign(p, at, name, w=.70, colour=(255, 248, 232), frame=IRONRED, yaw=0.0):
    """A hanging board with a painted picture, so anyone can read it."""
    p.push(at, yaw=yaw)
    p.box((0, 0, 0), (w, w * .72, .022), "plain", colour, 0)
    for s in (-1, 1):
        p.box((0, s * w * .37, 0), (w + .05, .035, .034), "paint", frame, .005)
        p.box((s * (w / 2 + .008), 0, 0), (.035, w * .74, .034), "paint", frame, .005)
        p.cyl((s * w * .36, w * .38, 0), (s * w * .36, w * .38 + .16, 0), .004, "iron", BLACK, n=5)
    for sg in (1, -1):
        p.push((0, 0, sg * .013), yaw=0 if sg > 0 else 180)
        PICTURE[name](p)
        p.pop()
    p.pop()


def _oval(p, x, y, a, b, colour, n=16, tilt=0.0):
    t = np.linspace(0, 2 * math.pi, n + 1)[:-1]
    c, s = math.cos(tilt), math.sin(tilt)
    p.add([(x, y, 0)] + [(x + c * a * math.cos(q) - s * b * math.sin(q), y + s * a * math.cos(q) + c * b * math.sin(q), 0) for q in t], [(0, 0, 1)] * (n + 1), [(0, 0)] * (n + 1), [[0, i + 1, (i + 1) % n + 1] for i in range(n)], "plain", tint("plain", colour))


def _shape(p, pts, colour, z=.0008):
    p.add([(x, y, z) for x, y in pts], [(0, 0, 1)] * len(pts), [(0, 0)] * len(pts), [list(range(len(pts)))], "plain", tint("plain", colour))


def _fish(p):
    _oval(p, -.03, 0, .15, .062, (63, 138, 173), 20)
    _shape(p, [(.10, 0), (.21, .075), (.18, 0), (.21, -.075)], (63, 138, 173), 0)
    p.push((0, 0, .001)); _oval(p, -.13, .012, .011, .011, (255, 247, 232), 10); p.pop()
    p.push((0, 0, .001)); _oval(p, -.02, -.01, .012, .05, (105, 172, 194), 12, .2); p.pop()


def _root(p):
    _oval(p, -.09, -.03, .062, .070, (217, 64, 30))
    _shape(p, [(-.02, .06), (.03, .07), (.10, -.14), (.06, -.13)], (234, 130, 33))
    for q in (-.03, 0, .03):
        _shape(p, [(.0, .06), (.012, .06), (.012 + q, .15), (q, .15)], (102, 168, 63))
        _shape(p, [(-.096, .035), (-.084, .035), (-.08 + q, .085), (-.09 + q, .085)], (102, 168, 63))
    _oval(p, .15, -.05, .05, .062, (184, 121, 58), 14, .5)


def _pot(p):
    _shape(p, [(-.13, .04), (.13, .04), (.10, -.12), (-.10, -.12)], (120, 142, 150))
    _shape(p, [(-.15, .055), (.15, .055), (.15, .035), (-.15, .035)], (88, 110, 118), .0014)
    for x in (-.06, .02, .09):
        _shape(p, [(x, .075), (x + .014, .075), (x + .034, .11), (x + .012, .16), (x + .002, .16), (x + .018, .11)], (211, 199, 175))


def _cup(p):
    _shape(p, [(-.12, .03), (.07, .03), (.045, -.12), (-.095, -.12)], (203, 67, 28))
    _oval(p, .085, -.03, .045, .045, (203, 67, 28)); p.push((0, 0, .001)); _oval(p, .085, -.03, .026, .026, (217, 199, 157)); p.pop()
    for x in (-.07, -.02):
        _shape(p, [(x, .05), (x + .012, .05), (x + .030, .09), (x + .010, .14), (x, .14), (x + .016, .09)], (184, 167, 141))


PICTURE = {"fish": _fish, "roots": _root, "pot": _pot, "cup": _cup}


def scales(m, name, at, yaw=0.0):
    """A counter scale: iron foot, brass beam that tips, two hanging pans."""
    p = m.part(name, at)
    p.push(at, yaw=yaw)
    p.lathe([(0, 0), (.085, 0), (.085, .012), (.030, .030), (.014, .06), (.011, .30), (.020, .31), (.010, .335), (0, .345)], "iron", (96, 139, 116), n=12)
    p.pop()
    brass = (223, 174, 65)
    b = m.part(name + "_beam", (at[0], at[1] + .30, at[2]), name)
    b.push((at[0], at[1] + .30, at[2]), yaw=yaw)
    b.tube([(-.19, .012, 0), (-.09, .0, 0), (0, .012, 0), (.09, 0, 0), (.19, .012, 0)], [.005, .008, .011, .008, .005], "metal", brass, n=8)
    for s in (-1, 1):
        for k in range(3):
            a = k * 2.094 + .5
            b.tube([(s * .19, .010, 0), (s * .19 + .088 * math.cos(a), -.205, .088 * math.sin(a))], .0016, "metal", brass, n=4, ends=False)
        b.lathe([(0, -.236), (.05, -.231), (.085, -.214), (.092, -.203), (.088, -.203), (.05, -.227), (0, -.232)], "metal", brass, at=(s * .19, 0, 0), n=12)
    b.pop()
    p.push(at, yaw=yaw)
    for k, (r, h) in enumerate(((.022, .045), (.018, .036), (.014, .028))):
        p.lathe([(0, 0), (r, 0), (r, h * .8), (r * .5, h * .9), (r * .6, h * 1.2), (0, h * 1.25)], "metal", brass, at=(-.05 + k * .05, 0, .13), n=8)
    p.pop()


def stall(m, n, at, colour, stripe, yaw=0.0):
    """Table with a cloth skirt and a tilted display of nine empty bays towards the buyer (-Z)."""
    k = m.mark()
    name = f"stall_{n}"
    p = m.part(name, at)
    p.push(at)
    w, d = 3.1, 1.0
    for i in range(4):
        p.box((0, .845, -d / 2 + d * (i + .5) / 4), (w, .035, d / 4 - .003), "wood", (195, 132, 68), .003, vary=.08)
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.box((sx * (w / 2 - .10), .41, sz * (d / 2 - .08)), (.08, .83, .08), "wood", (176, 115, 61), .006)
        p.box((sx * (w / 2 - .10), .22, 0), (.05, .09, d - .2), "wood", (176, 115, 61), .004)
    p.box((0, .20, .30), (w - .2, .025, .34), "wood", (184, 124, 65), .004)
    # cloth skirt in broad stripes along the front and the ends
    def skirt(u, v):
        a = (u - .5) * (w + .10)
        return (a, .86 - v * .52 + .012 * math.sin(a * 7) * v, -d / 2 - .012 - .022 * v * (1 + math.sin(a * 23)))
    c0, c1 = tint("cloth", colour), tint("cloth", stripe)
    nn = 60
    for i in range(12):
        p.grid(lambda u, v, i=i: skirt((i + u) / 12, v), nn // 12, 3, "cloth", colour if i % 2 else stripe, flip=False, two=False)
    p.box((0, .872, -d / 2 + .02), (w + .10, .012, .07), "cloth", colour, .003)
    # display
    p.push((0, .865, -.10), pitch=-14)
    for x in np.linspace(-1.05, 1.05, 4):
        p.box((x, .055, 0), (.018, .11, .72), "wood", (204, 145, 80), .003)
    p.box((0, .008, 0), (2.1, .016, .72), "wood", (184, 127, 68), 0, skip=("-y",))
    for z in (-.36, -.12, .12, .36):
        p.box((0, .050, z), (2.12, .10, .016), "wood", (204, 145, 80), .003, vary=.08)
    p.pop()
    for sx in (-1, 1):
        p.box((sx * .9, .92, .22), (.04, .13, .04), "wood", (176, 115, 61), .003)
    p.pop()
    r = turn(0, -14)
    pts = m.info.setdefault("points", {})
    for i in range(9):
        q = r @ np.array([(i % 3 - 1) * .70, .018, (i // 3 - 1) * .24]) + (at[0], .865, at[2] - .10)
        pts[f"{name}_slot_{i + 1}"] = [round(float(v), 4) for v in q]
    pts[f"{name}_seller"], pts[f"{name}_buyer"] = [at[0], 0, at[2] + 1.0], [at[0], 0, at[2] - 1.0]
    m.solid((at[0], .43, at[2]), (w, .87, d), tag=name)
    m.solid((at[0], .93, at[2] - .08), (2.12, .20, .72), tag=name)
    if yaw:
        m.spin(k, at, yaw)


def sack(p, at, colour, s=(.42, .52, .30), fill=(234, 211, 160), yaw=0.0):
    w, h, d = s
    first = len(p.m)
    p.push(at, yaw=yaw)
    sg = lambda a, e=.6: math.copysign(abs(a) ** e, a)
    fn = lambda u, v: (sg(math.cos(u * 6.2832)) * w / 2 * (.88 + .16 * math.sin(v * 2.8)), v * h + .012 * math.sin(u * 19) * v, sg(math.sin(u * 6.2832)) * d / 2 * (.88 + .16 * math.sin(v * 2.8)))
    p.grid(fn, 14, 4, "cloth", colour, flip=True)
    p.tube([fn(u, 1.0) for u in np.linspace(0, 1, 15)], .022, "cloth", colour, n=5, ends=False)
    p.pillow((0, h - .03, 0), (w * .92, .10, d * .92), "soil" if fill is None else "gravel", fill, power=4, nu=12, nv=4)
    p.shut(first)
    p.pop()


def hall(m, p):
    x0, x1, z0, z1, eave = -11.8, 11.8, -3.2, 6.9, 2.95
    slopes = gable_roof(m, p, x0, x1, z0, z1, eave, 18, "roof", (52, 158, 150), CREAM, gutters=(CREAM, .023, .977, .42, .42), thick=.08)
    xs = (-10.9, -7.3, -3.6, 0.0, 3.6, 7.3, 10.9)
    for i, x in enumerate(xs):
        truss(p, x, z0, z1, eave, 18)
        for z in (z0 + .5, z1 - .5):
            if x == 0.0 and z < 0:          # the way in stays wide open
                continue
            post(m, p, x, z, eave)
            for s in (-1, 1):
                if x0 + .5 < x + s * .75 < x1 - .5:
                    brace(p, (x + s * .06, eave - .78, z), (x + s * .72, eave - .10, z), .09)
    for z in (z0 + .5, z1 - .5):
        p.box((0, eave - .02, z), (x1 - x0 - .3, .20, .14), "wood", POST, .010)
    mid, half = (z0 + z1) / 2, (z1 - z0) / 2
    for s in (-1, 1):
        for f in (.33, .66):
            y = eave + half * (1 - f) * math.tan(math.radians(18)) - .05
            p.box((0, y, mid + s * half * f), (x1 - x0 - .2, .10, .08), "wood", (176, 122, 71), .005)
    return slopes


def market(m):
    p, g = m.part("shell"), m.part("in_back")
    slopes = hall(m, p)
    floor(p, -11.6, 11.6, -3.0, 6.7, "stone", (240, 220, 186), .002, step=1.2)
    for a, b, c, d in ((-11.6, 11.6, -3.12, -3.0), (-11.6, 11.6, 6.7, 6.82)):
        p.box((0, -.05, (c + d) / 2), (b - a + .24, .14, d - c), "stone", (184, 174, 154), .012)
    # low brick wall and boards along the back, with a gap to walk through at one end
    zb = 6.40
    for a, b in ((-10.9, -.6), (.9, 10.9)):
        p.box(((a + b) / 2, .40, zb), (b - a, 1.0, .22), "brick", None, .010)
        p.box(((a + b) / 2, .92, zb), (b - a + .04, .06, .28), "stone", (198, 189, 167), .010)
        m.solid(((a + b) / 2, .47, zb), (b - a, .95, .24), tag="Wall")
        for i in range(int((b - a) / .16)):
            x = a + .10 + i * .16
            if not (-7.0 < x < -4.0 or 4.0 < x < 7.0):
                p.box((x, 1.78, zb), (.150, 1.62, .022), "wood", (176, 135, 94), 0, vary=.22, skip=("-y", "+y"))
    stalls = [((-7, 0, 2), (232, 84, 47), CREAM), ((0, 0, 2), (246, 184, 66), CREAM), ((7, 0, 2), (40, 160, 154), CREAM)]
    for n, (at, c, s) in enumerate(stalls, 1):
        stall(m, n, at, c, s)
        on_stall(m, n)
        x, z = at[0], at[2]
        scales(m, f"scales_{n}", (x + 1.30, .865, z + .12), 90 if n == 2 else 78)
        sign(g, (x, 2.50, z - .66), ("roots", "pot", "fish")[n - 1], .66, frame=c)
        for s in (-1, 1):
            g.cyl((x + s * .24, 2.86, z - .66), (x + s * .24, 2.98, z - .66), .004, "iron", BLACK, n=5)
        g.box((x, 2.98, z - .66), (3.4 if n != 2 else 3.2, .07, .07), "wood", POST, .005)
        pendant(m, f"lamp_{n}", (x - .9, 2.95, z + .25), .70, .19, AWNINGS[n - 1])
        g.pillow((x - 1.32, .885, z + .25), (.30, .05, .22), "plain", (223, 185, 127), power=6)       # paper bags
        stool(g, (x + 1.0, 0, z + 1.25), .46, .17, WOOD)
        m.solid((x + 1.0, .23, z + 1.25), (.3, .46, .3), tag="stool")
    dress(m, g, zb)
    for i, x in enumerate((-10.9, -7.3, 3.6, 7.3)):              # shade over the street side, the way in left open
        awning(p, x + .06, x + 3.55, 2.80, -3.02, .46, 1.0, AWNINGS[(0, 1, 2, 0)[i]])
    for x0, x1 in ((-10.9, -3.6), (-3.6, 3.6), (3.6, 10.9)):
        bunting(g, (x0, 2.86, .75), (x1, 2.86, .75))
    bunting(p, (-3.6, 2.82, -2.72), (3.6, 2.82, -2.72), .12)
    m.wobble(["shell"], .015, .02)
    cloths = [(w, "wood", (176, 135, 94)) for w in ()]
    far = far_shell(m, cloths, slopes)
    for x in (-10.9, -7.3, -3.6, 3.6, 7.3, 10.9):
        for z in (-2.7, 6.4):
            far.box((x, 1.45, z), (.2, 2.95, .2), "wood", POST, 0, skip=("+y", "-y"))
    for a, b in ((-10.9, -.6), (.9, 10.9)):
        far.box(((a + b) / 2, 1.2, zb), (b - a, 2.4, .1), "wood", (226, 176, 120), 0)
    for i, x in enumerate((-10.9, -7.3, 3.6, 7.3)):
        for s in (1, -1):
            far.add([(x, 2.80, -3.02), (x + 3.6, 2.80, -3.02), (x + 3.6, 2.26, -4.05), (x, 2.26, -4.05)], [(0, s, -.4 * s)] * 4, [(0, 0), (9, 0), (9, 3), (0, 3)], [[0, 1, 2, 3][::s]], "cloth", tint("cloth", AWNINGS[(0, 1, 2, 0)[i]]))
    for at, c, _ in stalls:
        far.box((at[0], .45, 2), (3.1, .9, 1.0), "cloth", c, 0)
    join(m, "in_back", "lamp")
    m.note(far_from=75.0, ends={"in_": 45.0, "stall": 48.0, "scales": 25.0, "lamp": 30.0, "goods": 40.0}, no_shadow=["in_*", "lamp*", "scales*", "goods*"], probe={"at": [0, 2.3, 1.85], "size": [23.4, 4.6, 9.9], "energy": 1.0, "colour": [1.0, .95, .86]})


def dress(m, g, zb):
    """Stock and habits of three sellers, behind the stalls."""
    r = np.random.default_rng(8)
    # 1: vegetables - sacks, crates, garlic strings
    for i, (x, z, c, f) in enumerate(((-9.6, 5.7, (210, 176, 118), (184, 114, 51)), (-9.05, 5.8, (203, 162, 103), (217, 117, 30)), (-9.3, 5.15, (212, 185, 137), (223, 200, 141)))):
        sack(g, (x, 0, z), c, fill=f, yaw=12 * i - 8)
    m.solid((-9.3, .28, 5.55), (1.0, .56, 1.0), tag="sacks")
    for i, (x, y, z, yaw) in enumerate(((-7.9, 0, 5.75, 3), (-7.9, .28, 5.74, -4), (-7.3, 0, 5.72, -2), (-4.9, 0, 5.75, 5), (-4.88, .28, 5.76, -3), (-4.3, 0, 5.7, 1))):
        crate(g, (x, y, z), (.52, .27, .36), (204, 145, 80), yaw)
    m.solid((-7.6, .28, 5.74), (1.15, .56, .42), tag="crates"); m.solid((-4.6, .28, 5.74), (1.15, .56, .42), tag="crates")
    skin = cell(FOOD.index("garlic"), inset=.02)
    on = cell(FOOD.index("onion"), inset=.02)
    for x, sk, rr in ((-8.35, skin, .028), (-8.15, on, .034), (-5.75, skin, .028)):
        g.tube([(x, 2.88, 1.45), (x, 2.10, 1.45)], .005, "weave", (219, 190, 116), n=4)
        for k in range(8):
            a = k * 2.2
            g.ball((x + .032 * math.cos(a), 2.13 + k * .072, 1.45 + .032 * math.sin(a)), (rr * 1.2, rr * 1.1, rr * 1.2), "food", None, 6, 4, cell=sk)
    # 2: household goods and dry food - shelves with jars, baskets, brooms
    for y in (.45, .95, 1.45):
        g.box((-2.05, y, 6.0), (2.3, .03, .36), "wood", WOOD, .004)
    for x in (-3.15, -.95):
        g.box((x, .8, 6.0), (.05, 1.6, .36), "wood", DARK, .005)
    m.solid((-2.05, .8, 6.0), (2.3, 1.6, .38), tag="shelves")
    cols = [(255, 247, 232), (223, 141, 33), (184, 69, 26), (151, 85, 36), (237, 194, 73), (118, 151, 70), (218, 87, 31)]
    for j, y in enumerate((.965, 1.465)):
        for i in range(6):
            jar(g, (-2.92 + i * .335 + .02 * r.random(), y, 5.98 + .05 * r.random()), .062 + .01 * (i % 3 == 0), .15 + .03 * ((i + j) % 3), cols[(i * 3 + j) % 7], ((184, 117, 51), (160, 52, 34), (114, 151, 133))[i % 3], .5 + .35 * r.random())
    for i in range(3):
        basket(g, (-2.75 + i * .55, .465, 6.0), .17, .20, 20 * i)
    for i, (x, tall) in enumerate(((1.5, 0), (1.75, .1), (2.0, .04))):
        basket(g, (2.6 + i * .42, 0, 5.95), .19, .22 + tall, 30 * i, handle=i == 1)
        g.tube([(x, .32, 6.12), (x + .02, 1.55, 6.24)], .012, "wood", (204, 148, 83), n=7)
        for q in range(9):
            a = q * 2.4
            g.tube([(x, .36, 6.12), (x + .055 * math.cos(a), .02, 6.10 + .045 * math.sin(a))], [.016, .009], "weave", (223, 179, 86), n=4, ends=False)
    m.solid((2.45, .3, 6.0), (2.0, .6, .45), tag="baskets")
    # 3: fish and eggs - ice box, tray, bucket, apron on a hook
    g.box((7.2, .36, 5.75), (1.25, .66, .62), "paint", (255, 247, 232), .03)
    g.box((7.2, .72, 5.75), (1.29, .07, .66), "paint", (84, 142, 173), .02)
    for s in (-1, 1):
        g.box((7.2 + s * .42, .69, 5.43), (.06, .12, .02), "metal", STEEL, .003)
    m.solid((7.2, .38, 5.75), (1.29, .76, .66), tag="ice box")
    g.push((8.35, 0, 5.8))
    g.lathe([(0, .012), (.11, .012), (.145, .27), (.150, .275), (.14, .275), (.105, .02), (0, .02)], "metal", (200, 196, 188), n=20)
    g.lathe([(0, .19), (.13, .19)][::-1], "water", None, n=20)
    g.pop()
    m.solid((8.35, .14, 5.8), (.3, .28, .3), tag="bucket")
    for i in range(3):
        crate(g, (9.4, .28 * i, 5.75), (.52, .27, .36), (165, 193, 200) if i == 1 else (204, 145, 80), 4 * i - 4)
    m.solid((9.4, .42, 5.75), (.56, .84, .42), tag="crates")
    hooks(g, (6.0 + 2.1, 1.75, zb - .12), 180)
    coat(g, (8.1, 1.78, zb - .17), (102, 150, 168), .8, .40, yaw=180)
    towel(g, (8.32, 1.74, zb - .17), .20, .46, None, pattern="stripes")
    # a notice board and a clock near the way in
    g.box((-3.6, 1.55, -2.7 - .11), (.74, .56, .02), "wood", (198, 126, 60), .004)
    for x, y, w, h, n, q in ((-3.78, 1.62, .20, .26, "notice", 3), (-3.52, 1.66, .24, .18, "bird", -4), (-3.50, 1.43, .20, .20, "sun", 2), (-3.78, 1.36, .16, .16, "fruit", -2)):
        poster(g, (x, y, -2.7 - .124), w, h, n, 180, q)
    clock(g, (3.6, 2.15, -2.7 - .10), .17, 180)
    # a bench each side for tired feet
    for x in (-1.9 - 3.6 + .0, 5.5):
        for k in range(3):
            g.box((x, .45, -2.55 + k * .12), (1.6, .035, .105), "wood", (184, 117, 61), .005, vary=.08)
        for s in (-1, 1):
            g.box((x + s * .62, .215, -2.43), (.07, .43, .32), "wood", (166, 103, 54), .006)
        m.solid((x, .23, -2.43), (1.6, .46, .36), tag="bench")


def big_cup(p, at):
    """The cafe's mark on the roof: a cup you can see from the far end of the street."""
    x, y, z = at
    red = (238, 92, 60)
    p.box((x, y - .02, z), (.60, .10, .34), "wood", POST, .02)
    p.lathe([(0, .04), (.30, .04), (.40, .09), (.42, .12), (.38, .13), (.20, .10)], "paint", CREAM, at=at, n=20)
    p.lathe([(.17, .10), (.22, .13), (.29, .28), (.31, .50), (.33, .53), (.30, .55), (.27, .53), (.25, .46), (0, .46)], "paint", red, at=at, n=20)
    p.lathe([(.265, .47), (0, .475)], "gloss", (124, 66, 40), at=at, n=14)
    p.tube([(x + .27 + .17 * math.sin(t), y + .33 + .13 * math.cos(t), z) for t in np.linspace(.2, 2.9, 8)], .045, "paint", red, n=7)
    for s in (-1, 1):
        p.tube([(x + s * .09 + .05 * math.sin(t * 2.6 + s), y + .56 + .34 * t, z) for t in np.linspace(0, 1, 7)], [.012, .030, .036, .036, .034, .026, .008], "paint", CREAM, n=6)


def cafe(m):
    """A timber cafe, open to the street: bar and stools in front, kitchen in the middle, stores behind."""
    out, inn = m.part("shell"), m.part("in_walls")
    x0, x1, zf, zb, H = -3.25, 3.25, -1.75, 2.75, 2.55
    PLUM, WALL = (150, 74, 116), (250, 164, 98)
    slopes = gable_roof(m, out, -3.5, 3.5, -2.55, 3.0, H, 17, "roof", (142, 68, 108), CREAM, gutters=(CREAM, .035, .965, .20, .70), thick=.05)
    pitch = math.tan(math.radians(17))
    mz = .225
    gab = lambda a: H - .02 + (2.775 - abs(a)) * pitch
    zc = (.25 + zb) / 2
    sg = lambda s: lambda a: H + .09 + (2.775 - abs(zc - s * a - mz)) * pitch
    back = Wall(m, "+z", (0, 0, zb), x1 - x0, H, .14)
    left = Wall(m, "-x", (x0, 0, zc), zb - .25, H, .14, sg(-1))
    right = Wall(m, "+x", (x1, 0, zc), zb - .25, H, .14, sg(1))
    glass = m.part("glass", shade=False)
    right.window(out, glass, -.1, .9, 1.05, 1.95, CREAM, (2, 2), trim=PLUM, inn=inn, drapes=((217, 145, 50), .1))
    walls = (back, left, right)
    for w in walls:
        w.build(out, inn, "paint", WALL, colour_in=(255, 232, 196), base=("brick", None, .40, .02), wear=.10)
        w.solids()
    for w in walls:
        weatherboards(out, w, .56, 3.2, WALL)
    for x in (x0 + .07, x1 - .07):       # corner boards close the open ends of the side walls
        out.box((x, (H + .30) / 2, .27), (.17, H + .30, .08), "paint", PLUM, .008)
    # front posts, beam, braces
    for x in (x0 + .07, x1 - .07):
        post(m, out, x, zf - .55, H, .13, PLUM, .22)
        brace(out, (x, H - .55, zf - .52), (x - math.copysign(.50, x), H - .06, zf - .52), .08, PLUM)
    out.box((0, H - .04, zf - .55), (x1 - x0, .16, .12), "paint", PLUM, .008)
    out.box((0, H - .03, .25), (x1 - x0, .15, .12), "wood", POST, .008)
    for x in (-2.3, -1.15, 0, 1.15, 2.3):
        out.box((x, H + .0, .1), (.08, .11, 5.0), "wood", POST, .005)
    floor(out, x0 - .05, x1 + .05, -2.6, zb - .1, "tile", (244, 206, 160), .004, step=.9)
    out.box((0, -.05, -2.66), (x1 - x0 + .3, .12, .12), "stone", (190, 177, 157), .012)
    # bar in two halves, wide way in between
    bars = m.part("bar", (0, 0, -1.45))
    for a, b in ((-3.16, -1.08), (1.42, 3.16)):
        w = b - a
        bars.box(((a + b) / 2, 1.03, -1.50), (w, .05, .46), "wood", (184, 108, 48), .010)
        bars.box(((a + b) / 2, .51, -1.42), (w - .06, .98, .06), "paint", PLUM, .004)
        for i in range(int(w / .19)):
            bars.box((a + .13 + i * .19, .53, -1.456), (.165, .84, .014), "paint", (CREAM, (255, 200, 128))[i % 2], .010, vary=.03, skip=("+z", "+y", "-y"))
        bars.box(((a + b) / 2, .05, -1.47), (w - .04, .10, .05), "paint", (112, 54, 92), .004)
        bars.cyl((a + .06, .20, -1.60), (b - .06, .20, -1.60), .016, "metal", (212, 167, 77), n=8)
        m.solid(((a + b) / 2, .52, -1.47), (w, 1.05, .40), tag="bar")
    for i, x in enumerate((-2.72, -2.10, -1.48, 1.86, 2.62), 1):
        s = m.part(f"stool_{i}", (x, 0, -2.10))
        stool(s, (x, 0, -2.10), .70, .165, (200, 118, 52), 13 * i)
        s.lathe([(0, .70), (.15, .70), (.165, .72), (.15, .745), (0, .75)], "cloth", (203, 62, 28) if i % 2 else (223, 153, 45), at=(x, 0, -2.10), n=16)
        m.solid((x, .37, -2.10), (.28, .74, .28), tag="stool")
        m.info.setdefault("points", {})[f"stool_{i}_sit"] = [x, .75, -2.10]
    kitchen(m, inn, (64, 168, 160))
    pantry(m, inn, x0, zb)
    for i, x in enumerate((-2.1, 2.3), 1):
        pendant(m, f"lamp_{i}", (x, H - .06, -1.35), .55, .15, (240, 96, 60))
    pendant(m, "lamp_3", (.4, H - .06, .75), .45, .16, (56, 164, 158))
    # outside: a hanging cup sign, a picture menu, plants
    sign(out, (0, H - .42, -2.36), "cup", .60, CREAM, PLUM)
    for i, (a, b) in enumerate(((-3.42, -.92), (.92, 3.42))):       # one striped awning over each half of the bar
        awning(out, a, b, 2.44, -2.44, .20, .52, (150, 74, 116), (255, 236, 206), .30, .14)
    big_cup(out, (0, H + .22, -1.75))
    for x in (-3.02, 3.02):
        pot_plant(out, (x, 0, -2.80), .12, .22, 10 if x < 0 else 4, .44, (176, 166, 150), n=11)
        m.solid((x, .15, -2.80), (.26, .32, .26), tag="pot")
    m.wobble(["shell", "glass"], .015, .02)
    out.box((-2.3, .60, zb + .20), (.62, .9, .36), "metal", (176, 176, 166), .01)
    m.solid((-2.3, .5, zb + .16), (.62, 1.0, .36), tag="box")
    far = far_shell(m, [(w, "paint", WALL) for w in walls], slopes)
    for a, b in ((-3.16, -1.08), (1.42, 3.16)):
        far.box(((a + b) / 2, .52, -1.47), (b - a, 1.05, .4), "paint", PLUM, 0)
    far.box((.5, .5, 1.1), (4.6, 1.0, .6), "paint", (200, 130, 90), 0)
    for a, b in ((-3.42, -.92), (.92, 3.42)):
        far.add([(a, 2.44, -2.44), (b, 2.44, -2.44), (b, 2.12, -2.98), (a, 2.12, -2.98)], [(0, 1, -.5)] * 4, [(0, 0), (6, 0), (6, 2), (0, 2)], [[0, 1, 2, 3]], "cloth", tint("cloth", (190, 130, 150)))
    for x in (x0 + .07, x1 - .07):
        far.box((x, 1.3, -2.3), (.13, 2.6, .13), "paint", PLUM, 0)
    indoors(m, 60.0, "bar", "stool")
    m.info["probe"] = {"at": [0, 1.5, .1], "size": [6.4, 3.1, 5.2], "energy": .8, "colour": [.93, .91, .86]}


def kitchen(m, inn, teal):
    """Stove, counter and sink in one line at z = 1, all facing the street."""
    k, z = m.mark(), 1.10
    c, g = m.part("counter", (-.5, 0, z)), m.part("in_kitchen")
    # built facing +Z about x = 0, then turned round, so left and right swap
    stove(m, 1.5, z, colour=(255, 247, 232))
    cupboard(c, .16, 1.18, z, teal, 2, 1)
    cupboard(c, -1.10, .16, z, teal, 3, 0)
    cupboard(g, -2.88, -2.02, z, teal, 2, 0)
    cupboard(g, -2.02, -1.10, z, teal, 1, 3)
    worktop(c, -2.05, 1.185, z - .32, z + .33, "stone", (230, 217, 197))
    worktop(c, -2.90, -2.05, z - .32, z + .33, "stone", (230, 217, 197), hole=(-2.86, -2.14, z - .17, z + .23))
    sink(m, -2.5, z + .01, w=.72, d=.36)
    for x0, x1 in ((-2.90, 1.19), (1.19, 1.83)):
        g.box(((x0 + x1) / 2, .55, z - .335), (x1 - x0, 1.02, .03), "wood", (184, 121, 65), .004)
    g.box((-.53, 1.09, z - .30), (4.72, .03, .18), "wood", (191, 123, 62), .006)
    m.solid((-.86, .45, z), (4.08, .92, .64), tag="counter")
    # things in use on the work surface
    g.lathe([(0, 0), (.13, 0), (.15, .02), (.15, .05), (.145, .05), (.14, .025), (0, .012)], "metal", (235, 226, 212), at=(-.55, .90, z + .05), n=22)
    for i, c0 in enumerate(((210, 103, 45), (223, 215, 191), (100, 142, 170), (223, 215, 191), (210, 103, 45))):
        a = i * 1.257
        g.lathe([(0, .072), (.032, .072), (.036, .068), (.037, .03), (.033, 0), (.029, 0), (.03, .01), (0, .012)][::-1], "glaze", c0, at=(-.55 + .085 * math.cos(a), .915, z + .05 + .085 * math.sin(a)), n=9)
    gc = m.part("goods_counter")
    jar(gc, (.95, .90, z - .20), .055, .17, (160, 77, 23), level=.8)
    jar(gc, (.80, .90, z - .20), .055, .17, (234, 188, 89), level=.6)
    jar(gc, (.65, .90, z - .20), .055, .17, (223, 121, 31), level=.7)
    for i, (x, col) in enumerate(((-.2, (237, 157, 44)), (.15, (203, 103, 28)))):      # covered cakes on the ledge
        gc.lathe([(0, 0), (.055, 0), (.02, .02), (.02, .06), (.115, .07), (.12, .078), (0, .076)], "glaze", (255, 247, 232), at=(x, 1.105, z - .30), n=20)
        gc.lathe([(0, .0), (.075, 0), (.082, .02), (.07, .045), (0, .052)], "food", col, at=(x, 1.183, z - .30), n=16, cell=cell(FOOD.index("bread"), inset=.03))
        gc.lathe([(.105, 0), (.105, .06), (.08, .105), (.012, .125), (.012, .14), (0, .142)], "jar", None, at=(x, 1.183, z - .30), n=18)
    towel(g, (1.5, .665, z + .355), .30, .40, None, pattern="stripes")
    m.spin(k, (0, 0, z), 180)
    pts = m.info["points"]
    pts["counter_top"] = [.5, .90, 1.0]
    for i in range(6):
        pts[f"goods_slot_{i + 1}"] = [-.45 + i * .30, .90, .95]


def pantry(m, p, x0, zb):
    """Shelves along the back wall; the free-standing one at the left end holds the stock."""
    z = zb - .14
    s = m.part("shelf", (-2.8, 0, 2.2))
    for y in (.35, .80, 1.25, 1.70):
        s.box((-2.78, y, 2.34), (.62, .026, .50), "wood", WOOD, .004)
    for sx in (-1, 1):
        for sz in (-1, 1):
            s.box((-2.78 + sx * .30, .88, 2.34 + sz * .23), (.035, 1.76, .035), "wood", DARK, .004)
    m.solid((-2.78, .88, 2.34), (.64, 1.76, .52), tag="shelf")
    for i in range(6):
        m.info["points"][f"shelf_slot_{i + 1}"] = [-2.93 + .30 * (i % 2), (.37, .82, 1.27)[i // 2], 2.30]
    on_shelf(m, [f"shelf_slot_{i}" for i in (1, 2, 3, 4, 5, 6)], ("pot", "bottles", "bread", "jars", "jars", "bread"))
    q = np.random.default_rng(12)
    for w, x, y in ((2.2, -1.0, 1.35), (2.2, -1.0, 1.75), (1.7, 1.9, 1.35), (1.7, 1.9, 1.75)):
        p.push((0, 0, z), yaw=180)
        shelf(p, (-x, y, 0), w, .22, WOOD)
        for i in range(int(w / .23)):
            a = -x - w / 2 + .14 + i * .23
            t = q.random()
            col = ((210, 103, 45), (223, 215, 191), (100, 142, 170), (132, 173, 145))[q.integers(0, 4)]
            if y < 1.5 and t < .6:
                p.lathe([(.028, 0), (.036, .01), (.040, .08), (.037, .08), (.034, .012), (0, .01)], "glaze", col, at=(a, y, .10), n=10)
            elif t < .85:
                jar(p, (a, y, .11), .045, .13 + .05 * q.random(), ((160, 77, 23), (234, 188, 89), (255, 247, 232), (118, 151, 70))[q.integers(0, 4)], level=.4 + .5 * q.random())
            else:
                bottle(p, (a, y, .11), .032, .23, (92, 139, 96), "gloss")
        p.pop()
    picture(p, (.45, 1.62, z - .01), .34, .34, "fruit", 180, WOOD)
    clock(p, (.45, 2.12, z - .012), .13, 180)
    crate(p, (-1.5, 0, 2.38), (.52, .27, .36), (204, 145, 80), 3)
    crate(p, (-1.5, .28, 2.38), (.52, .27, .36), (204, 145, 80), -4)
    m.solid((-1.5, .28, 2.38), (.54, .56, .38), tag="crates")
    sack(p, (-.75, 0, 2.38), (212, 179, 122), (.36, .46, .28), (153, 83, 35), 8)
    m.solid((-.75, .24, 2.38), (.38, .5, .32), tag="sack")
    p.box((1.9, .80, 2.36), (1.7, .04, .46), "wood", (184, 114, 55), .006)
    for sx in (-1, 1):
        p.box((1.9 + sx * .78, .39, 2.36), (.05, .78, .40), "wood", DARK, .005)
    for i in range(3):
        p.ball((1.35 + i * .17, .875, 2.36), (.075, .058, .15), "food", None, 14, 8, cell=cell(FOOD.index("bread"), inset=.03), rot=turn(8 - 7 * i))
    radio(p, (2.45, .82, 2.40), 190, (109, 153, 160))
    m.solid((1.9, .41, 2.36), (1.7, .82, .46), tag="table")


def build(name):
    m = Model(name)
    (market if name == "market" else cafe)(m)
    if name == "market":
        m.light = dict(near=.8, far=5, rays=32, strength=.8, room=.2, ground=True)
    return m
