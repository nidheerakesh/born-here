"""The market hall and the cafe: open timber roofs on brick feet, stalls, scales, a serving bar."""
import math
import numpy as np
from atlases import FOOD
from decor import *
from furniture import *
from kit import Model, cell, tint, turn
from shell import Wall, board, far_shell, floor, gable_roof, weatherboards

NAMES = ["market", "tea_stall"]
POST, IRONRED, SLATE = (128, 96, 68), (150, 70, 54), (96, 108, 112)


def post(m, p, x, z, h, s=.18, colour=POST, foot=.34):
    p.box((x, foot / 2 - .05, z), (s + .14, foot + .1, s + .14), "stone", (164, 158, 146), .02)
    p.box((x, (h + foot) / 2, z), (s, h - foot, s), "wood" if colour is POST else "paint", colour, .012, vary=.08)
    m.solid((x, h / 2, z), (s + .10, h, s + .10), tag="Post")


def brace(p, a, b, s=.10, colour=POST):
    board(p, a, b, s, s * .8, "wood", colour, .006)


def truss(p, x, z0, z1, eave, pitch, colour=POST):
    """Tie beam, two rafters, a king post and struts, across the hall at x."""
    mid, half = (z0 + z1) / 2, (z1 - z0) / 2
    top = eave + half * math.tan(math.radians(pitch))
    p.box((x, eave - .02, mid), (.14, .20, z1 - z0 - .5), "wood", colour, .010, vary=.05)
    for s in (-1, 1):
        brace(p, (x, eave + .02, mid + s * (half - .1)), (x, top - .16, mid), .15, colour)
        brace(p, (x, eave + .12, mid + s * .10), (x, eave + (top - eave) * .55, mid + s * half * .44), .09, colour)
    p.box((x, (eave + top) / 2, mid), (.13, top - eave - .1, .13), "wood", colour, .008)


def sign(p, at, name, w=.62, colour=(196, 184, 156), frame=IRONRED, yaw=0.0):
    """A hanging board with a painted picture, so anyone can read it."""
    p.push(at, yaw=yaw)
    p.box((0, 0, 0), (w, w * .72, .022), "paint", colour, .004)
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
    _oval(p, -.03, 0, .15, .062, (72, 116, 136), 20)
    _shape(p, [(.10, 0), (.21, .075), (.18, 0), (.21, -.075)], (72, 116, 136), 0)
    p.push((0, 0, .001)); _oval(p, -.13, .012, .011, .011, (236, 232, 220), 10); p.pop()
    p.push((0, 0, .001)); _oval(p, -.02, -.01, .012, .05, (108, 150, 164), 12, .2); p.pop()


def _root(p):
    _oval(p, -.09, -.03, .062, .070, (196, 78, 52))
    _shape(p, [(-.02, .06), (.03, .07), (.10, -.14), (.06, -.13)], (222, 136, 56))
    for q in (-.03, 0, .03):
        _shape(p, [(.0, .06), (.012, .06), (.012 + q, .15), (q, .15)], (92, 130, 70))
        _shape(p, [(-.096, .035), (-.084, .035), (-.08 + q, .085), (-.09 + q, .085)], (92, 130, 70))
    _oval(p, .15, -.05, .05, .062, (150, 112, 74), 14, .5)


def _pot(p):
    _shape(p, [(-.13, .04), (.13, .04), (.10, -.12), (-.10, -.12)], (92, 104, 108))
    _shape(p, [(-.15, .055), (.15, .055), (.15, .035), (-.15, .035)], (60, 70, 74), .0014)
    for x in (-.06, .02, .09):
        _shape(p, [(x, .075), (x + .014, .075), (x + .034, .11), (x + .012, .16), (x + .002, .16), (x + .018, .11)], (188, 180, 164))


def _cup(p):
    _shape(p, [(-.12, .03), (.07, .03), (.045, -.12), (-.095, -.12)], (176, 86, 60))
    _oval(p, .085, -.03, .045, .045, (176, 86, 60)); p.push((0, 0, .001)); _oval(p, .085, -.03, .026, .026, (196, 184, 156)); p.pop()
    for x in (-.07, -.02):
        _shape(p, [(x, .05), (x + .012, .05), (x + .030, .09), (x + .010, .14), (x, .14), (x + .016, .09)], (150, 140, 124))


PICTURE = {"fish": _fish, "roots": _root, "pot": _pot, "cup": _cup}


def scales(m, name, at, yaw=0.0):
    """A counter scale: iron foot, brass beam that tips, two hanging pans."""
    p = m.part(name, at)
    p.push(at, yaw=yaw)
    p.lathe([(0, 0), (.085, 0), (.085, .012), (.030, .030), (.014, .06), (.011, .30), (.020, .31), (.010, .335), (0, .345)], "iron", (74, 96, 84), n=18)
    p.pop()
    brass = (206, 172, 98)
    b = m.part(name + "_beam", (at[0], at[1] + .30, at[2]), name)
    b.push((at[0], at[1] + .30, at[2]), yaw=yaw)
    b.tube([(-.19, .012, 0), (-.09, .0, 0), (0, .012, 0), (.09, 0, 0), (.19, .012, 0)], [.005, .008, .011, .008, .005], "metal", brass, n=8)
    for s in (-1, 1):
        for k in range(3):
            a = k * 2.094 + .5
            b.tube([(s * .19, .010, 0), (s * .19 + .088 * math.cos(a), -.205, .088 * math.sin(a))], .0016, "metal", brass, n=4, ends=False)
        b.lathe([(0, -.236), (.05, -.231), (.085, -.214), (.092, -.203), (.088, -.203), (.05, -.227), (0, -.232)], "metal", brass, at=(s * .19, 0, 0), n=20)
    b.pop()
    p.push(at, yaw=yaw)
    for k, (r, h) in enumerate(((.022, .045), (.018, .036), (.014, .028))):
        p.lathe([(0, 0), (r, 0), (r, h * .8), (r * .5, h * .9), (r * .6, h * 1.2), (0, h * 1.25)], "metal", brass, at=(-.05 + k * .05, 0, .13), n=12)
    p.pop()


def stall(m, n, at, colour, stripe, yaw=0.0):
    """Table with a cloth skirt and a tilted display of nine empty bays towards the buyer (-Z)."""
    k = m.mark()
    name = f"stall_{n}"
    p = m.part(name, at)
    p.push(at)
    w, d = 3.1, 1.0
    for i in range(6):
        p.box((0, .845, -d / 2 + d * (i + .5) / 6), (w, .035, d / 6 - .003), "wood", (166, 126, 86), .003, vary=.08)
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.box((sx * (w / 2 - .10), .41, sz * (d / 2 - .08)), (.08, .83, .08), "wood", (140, 104, 72), .006)
        p.box((sx * (w / 2 - .10), .22, 0), (.05, .09, d - .2), "wood", (140, 104, 72), .004)
    p.box((0, .20, .30), (w - .2, .025, .34), "wood", (150, 114, 78), .004)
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
        p.box((x, .055, 0), (.018, .11, .72), "wood", (178, 140, 98), .003)
    p.box((0, .008, 0), (2.1, .016, .72), "wood", (150, 116, 80), 0, skip=("-y",))
    for z in (-.36, -.12, .12, .36):
        p.box((0, .050, z), (2.12, .10, .016), "wood", (178, 140, 98), .003, vary=.08)
    p.pop()
    for sx in (-1, 1):
        p.box((sx * .9, .92, .22), (.04, .13, .04), "wood", (140, 104, 72), .003)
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


def sack(p, at, colour, s=(.42, .52, .30), fill=(222, 206, 170), yaw=0.0):
    w, h, d = s
    p.push(at, yaw=yaw)
    sg = lambda a, e=.6: math.copysign(abs(a) ** e, a)
    fn = lambda u, v: (sg(math.cos(u * 6.2832)) * w / 2 * (.88 + .16 * math.sin(v * 2.8)), v * h + .012 * math.sin(u * 19) * v, sg(math.sin(u * 6.2832)) * d / 2 * (.88 + .16 * math.sin(v * 2.8)))
    p.grid(fn, 18, 5, "cloth", colour, flip=True)
    p.tube([fn(u, 1.0) for u in np.linspace(0, 1, 19)], .022, "cloth", colour, n=6, ends=False)
    p.pillow((0, h - .03, 0), (w * .92, .10, d * .92), "soil" if fill is None else "gravel", fill, power=4, nu=12, nv=4)
    p.pop()


def hall(m, p):
    x0, x1, z0, z1, eave = -11.8, 11.8, -3.2, 6.9, 2.95
    slopes = gable_roof(m, p, x0, x1, z0, z1, eave, 18, "roof", (128, 96, 84), (92, 74, 60), gutters=((84, 90, 88), .023, .977, .42, .42), thick=.08)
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
            p.box((0, y, mid + s * half * f), (x1 - x0 - .2, .10, .08), "wood", (140, 108, 78), .005)
    return slopes


def market(m):
    p, g = m.part("shell"), m.part("in_goods")
    slopes = hall(m, p)
    floor(p, -11.6, 11.6, -3.0, 6.7, "stone", (164, 156, 142), .002, step=1.2)
    for a, b, c, d in ((-11.6, 11.6, -3.12, -3.0), (-11.6, 11.6, 6.7, 6.82)):
        p.box((0, -.05, (c + d) / 2), (b - a + .24, .14, d - c), "stone", (150, 144, 132), .012)
    # low brick wall and boards along the back, with a gap to walk through at one end
    zb = 6.40
    for a, b in ((-10.9, -.6), (.9, 10.9)):
        p.box(((a + b) / 2, .40, zb), (b - a, 1.0, .22), "brick", None, .010)
        p.box(((a + b) / 2, .92, zb), (b - a + .04, .06, .28), "stone", (170, 164, 150), .010)
        m.solid(((a + b) / 2, .47, zb), (b - a, .95, .24), tag="Wall")
        for i in range(int((b - a) / .16)):
            x = a + .10 + i * .16
            if not (-7.0 < x < -4.0 or 4.0 < x < 7.0):
                p.box((x, 1.78, zb), (.150, 1.62, .022), "wood", (140, 116, 92), 0, vary=.22, skip=("-y", "+y"))
    stalls = [((-7, 0, 2), (150, 62, 50), (226, 216, 194)), ((0, 0, 2), (74, 104, 82), (226, 216, 194)), ((7, 0, 2), (66, 96, 122), (226, 216, 194))]
    for n, (at, c, s) in enumerate(stalls, 1):
        stall(m, n, at, c, s)
        x, z = at[0], at[2]
        scales(m, f"scales_{n}", (x + 1.30, .865, z + .12), 90 if n == 2 else 78)
        sign(g, (x, 2.50, z - .66), ("roots", "pot", "fish")[n - 1], .66, frame=c)
        for s in (-1, 1):
            g.cyl((x + s * .24, 2.86, z - .66), (x + s * .24, 2.98, z - .66), .004, "iron", BLACK, n=5)
        g.box((x, 2.98, z - .66), (3.4 if n != 2 else 3.2, .07, .07), "wood", POST, .005)
        pendant(m, f"lamp_{n}", (x - .9, 2.95, z + .25), .70, .19, ((172, 78, 58), (72, 100, 86), (70, 96, 118))[n - 1])
        g.pillow((x - 1.32, .885, z + .25), (.30, .05, .22), "plain", (206, 180, 140), power=6)       # paper bags
        stool(g, (x + 1.0, 0, z + 1.25), .46, .17, WOOD)
        m.solid((x + 1.0, .23, z + 1.25), (.3, .46, .3), tag="stool")
    dress(m, g, zb)
    cloths = [(w, "wood", (140, 116, 92)) for w in ()]
    far = far_shell(m, cloths, slopes)
    for x in (-10.9, -7.3, -3.6, 3.6, 7.3, 10.9):
        for z in (-2.7, 6.4):
            far.box((x, 1.45, z), (.2, 2.95, .2), "wood", POST, 0, skip=("+y", "-y"))
    for a, b in ((-10.9, -.6), (.9, 10.9)):
        far.box(((a + b) / 2, 1.2, zb), (b - a, 2.4, .1), "wood", (140, 108, 84), 0)
    for at, c, _ in stalls:
        far.box((at[0], .45, 2), (3.1, .9, 1.0), "cloth", c, 0)
    m.note(far_from=75.0, ends={k: 48.0 for k in ("in_", "stall", "scales", "lamp")}, probe={"at": [0, 2.3, 1.85], "size": [23.4, 4.6, 9.9], "energy": .7, "colour": [.90, .90, .88]})


def dress(m, g, zb):
    """Stock and habits of three sellers, behind the stalls."""
    r = np.random.default_rng(8)
    # 1: vegetables - sacks, crates, garlic strings
    for i, (x, z, c, f) in enumerate(((-9.6, 5.7, (186, 164, 126), (150, 108, 70)), (-9.05, 5.8, (176, 150, 112), (196, 124, 62)), (-9.3, 5.15, (190, 172, 140), (206, 190, 150)))):
        sack(g, (x, 0, z), c, fill=f, yaw=12 * i - 8)
    m.solid((-9.3, .28, 5.55), (1.0, .56, 1.0), tag="sacks")
    for i, (x, y, z, yaw) in enumerate(((-7.9, 0, 5.75, 3), (-7.9, .28, 5.74, -4), (-7.3, 0, 5.72, -2), (-4.9, 0, 5.75, 5), (-4.88, .28, 5.76, -3), (-4.3, 0, 5.7, 1))):
        crate(g, (x, y, z), (.52, .27, .36), (178, 140, 98), yaw)
    m.solid((-7.6, .28, 5.74), (1.15, .56, .42), tag="crates"); m.solid((-4.6, .28, 5.74), (1.15, .56, .42), tag="crates")
    skin = cell(FOOD.index("garlic"), inset=.02)
    on = cell(FOOD.index("onion"), inset=.02)
    for x, sk, rr in ((-8.35, skin, .028), (-8.15, on, .034), (-5.75, skin, .028)):
        g.tube([(x, 2.88, 1.45), (x, 2.10, 1.45)], .005, "weave", (200, 180, 130), n=4)
        for k in range(11):
            a = k * 2.2
            g.ball((x + .032 * math.cos(a), 2.12 + k * .055, 1.45 + .032 * math.sin(a)), (rr, rr * .9, rr), "food", None, 9, 6, cell=sk)
    # 2: household goods and dry food - shelves with jars, baskets, brooms
    for y in (.45, .95, 1.45):
        g.box((-2.05, y, 6.0), (2.3, .03, .36), "wood", WOOD, .004)
    for x in (-3.15, -.95):
        g.box((x, .8, 6.0), (.05, 1.6, .36), "wood", DARK, .005)
    m.solid((-2.05, .8, 6.0), (2.3, 1.6, .38), tag="shelves")
    cols = [(236, 230, 214), (206, 150, 76), (150, 70, 40), (110, 74, 48), (226, 196, 110), (92, 110, 66), (198, 96, 52)]
    for j, y in enumerate((.965, 1.465)):
        for i in range(9):
            jar(g, (-2.98 + i * .22 + .02 * r.random(), y, 5.98 + .05 * r.random()), .050 + .01 * (i % 3 == 0), .15 + .03 * ((i + j) % 3), cols[(i * 3 + j) % 7], ((150, 110, 70), (120, 60, 50), (90, 110, 100))[i % 3], .5 + .35 * r.random())
    for i in range(3):
        basket(g, (-2.75 + i * .55, .465, 6.0), .17, .20, 20 * i)
    for i, (x, tall) in enumerate(((1.5, 0), (1.75, .1), (2.0, .04))):
        basket(g, (2.6 + i * .42, 0, 5.95), .19, .22 + tall, 30 * i, handle=i == 1)
        g.tube([(x, .32, 6.12), (x + .02, 1.55, 6.24)], .012, "wood", (178, 142, 100), n=7)
        for q in range(14):
            a = q * 2.4
            g.tube([(x, .36, 6.12), (x + .055 * math.cos(a), .02, 6.10 + .045 * math.sin(a))], [.012, .004], "weave", (206, 176, 112), n=4, ends=False)
    m.solid((2.45, .3, 6.0), (2.0, .6, .45), tag="baskets")
    # 3: fish and eggs - ice box, tray, bucket, apron on a hook
    g.box((7.2, .36, 5.75), (1.25, .66, .62), "paint", (214, 220, 216), .03)
    g.box((7.2, .72, 5.75), (1.29, .07, .66), "paint", (84, 118, 136), .02)
    for s in (-1, 1):
        g.box((7.2 + s * .42, .69, 5.43), (.06, .12, .02), "metal", STEEL, .003)
    m.solid((7.2, .38, 5.75), (1.29, .76, .66), tag="ice box")
    g.push((8.35, 0, 5.8))
    g.lathe([(0, .012), (.11, .012), (.145, .27), (.150, .275), (.14, .275), (.105, .02), (0, .02)], "metal", (170, 172, 170), n=20)
    g.lathe([(0, .19), (.13, .19)][::-1], "water", None, n=20)
    g.pop()
    m.solid((8.35, .14, 5.8), (.3, .28, .3), tag="bucket")
    for i in range(3):
        crate(g, (9.4, .28 * i, 5.75), (.52, .27, .36), (150, 168, 172) if i == 1 else (178, 140, 98), 4 * i - 4)
    m.solid((9.4, .42, 5.75), (.56, .84, .42), tag="crates")
    hooks(g, (6.0 + 2.1, 1.75, zb - .12), 180)
    coat(g, (8.1, 1.78, zb - .17), (92, 120, 130), .8, .40, yaw=180)
    towel(g, (8.32, 1.74, zb - .17), .20, .46, None, pattern="stripes")
    # a notice board and a clock near the way in
    g.box((-3.6, 1.55, -2.7 - .11), (.74, .56, .02), "wood", (170, 124, 82), .004)
    for x, y, w, h, n, q in ((-3.78, 1.62, .20, .26, "notice", 3), (-3.52, 1.66, .24, .18, "bird", -4), (-3.50, 1.43, .20, .20, "sun", 2), (-3.78, 1.36, .16, .16, "fruit", -2)):
        poster(g, (x, y, -2.7 - .124), w, h, n, 180, q)
    clock(g, (3.6, 2.15, -2.7 - .10), .17, 180)
    # a bench each side for tired feet
    for x in (-1.9 - 3.6 + .0, 5.5):
        for k in range(3):
            g.box((x, .45, -2.55 + k * .12), (1.6, .035, .105), "wood", (150, 110, 76), .005, vary=.08)
        for s in (-1, 1):
            g.box((x + s * .62, .215, -2.43), (.07, .43, .32), "wood", (128, 92, 64), .006)
        m.solid((x, .23, -2.43), (1.6, .46, .36), tag="bench")


def cafe(m):
    """A timber cafe, open to the street: bar and stools in front, kitchen in the middle, stores behind."""
    out, inn = m.part("shell"), m.part("in_walls")
    x0, x1, zf, zb, H = -3.25, 3.25, -1.75, 2.75, 2.55
    TEAL, CREAM, WOODY = (62, 104, 104), (228, 214, 184), (176, 140, 100)
    slopes = gable_roof(m, out, -3.5, 3.5, -2.55, 3.0, H, 17, "metal", (120, 132, 128), TEAL, gutters=((70, 84, 82), .035, .965, .20, .70), thick=.05)
    pitch = math.tan(math.radians(17))
    mz = .225
    gab = lambda a: H - .02 + (2.775 - abs(a)) * pitch
    zc = (.25 + zb) / 2
    sg = lambda s: lambda a: H - .02 + (2.775 - abs(zc - s * a - mz)) * pitch
    back = Wall(m, "+z", (0, 0, zb), x1 - x0, H, .14)
    left = Wall(m, "-x", (x0, 0, zc), zb - .25, H, .14, sg(-1))
    right = Wall(m, "+x", (x1, 0, zc), zb - .25, H, .14, sg(1))
    glass = m.part("glass", shade=False)
    right.window(out, glass, -.1, .9, 1.05, 1.95, CREAM, (2, 2), trim=TEAL, inn=inn, drapes=((196, 148, 84), .1))
    walls = (back, left, right)
    for w in walls:
        w.build(out, inn, "paint", CREAM, colour_in=(226, 214, 190), base=("brick", None, .40, .02), wear=.10)
        w.solids()
    for w in walls:
        weatherboards(out, w, .56, 3.2, (196, 182, 152))
    for x in (x0 + .07, x1 - .07):       # corner boards close the open ends of the side walls
        out.box((x, (H + .30) / 2, .27), (.17, H + .30, .08), "paint", TEAL, .008)
    # front posts, beam, braces
    for x in (x0 + .07, x1 - .07):
        post(m, out, x, zf - .55, H, .13, TEAL, .22)
        brace(out, (x, H - .55, zf - .52), (x - math.copysign(.50, x), H - .06, zf - .52), .08, TEAL)
    out.box((0, H - .04, zf - .55), (x1 - x0, .16, .12), "paint", TEAL, .008)
    out.box((0, H - .03, .25), (x1 - x0, .15, .12), "wood", POST, .008)
    for x in (-2.3, -1.15, 0, 1.15, 2.3):
        out.box((x, H + .0, .1), (.08, .11, 5.0), "wood", POST, .005)
    floor(out, x0 - .05, x1 + .05, -2.6, zb - .1, "tile", (176, 160, 138), .004, step=.9)
    out.box((0, -.05, -2.66), (x1 - x0 + .3, .12, .12), "stone", (158, 150, 138), .012)
    # bar in two halves, wide way in between
    bars = m.part("bar", (0, 0, -1.45))
    for a, b in ((-3.16, -1.08), (1.42, 3.16)):
        w = b - a
        bars.box(((a + b) / 2, 1.03, -1.50), (w, .05, .46), "wood", (150, 104, 68), .010)
        bars.box(((a + b) / 2, .51, -1.42), (w - .06, .98, .06), "paint", TEAL, .004)
        for i in range(int(w / .19)):
            bars.box((a + .13 + i * .19, .53, -1.456), (.165, .84, .014), "paint", (76, 122, 120), .003, vary=.06)
        bars.box(((a + b) / 2, .05, -1.47), (w - .04, .10, .05), "paint", (48, 74, 74), .004)
        bars.cyl((a + .06, .20, -1.60), (b - .06, .20, -1.60), .016, "metal", (190, 160, 100), n=8)
        m.solid(((a + b) / 2, .52, -1.47), (w, 1.05, .40), tag="bar")
    for i, x in enumerate((-2.72, -2.10, -1.48, 1.86, 2.62), 1):
        s = m.part(f"stool_{i}", (x, 0, -2.10))
        stool(s, (x, 0, -2.10), .70, .165, (172, 120, 78), 13 * i)
        s.lathe([(0, .70), (.15, .70), (.165, .72), (.15, .745), (0, .75)], "cloth", (176, 84, 62) if i % 2 else (206, 158, 84), at=(x, 0, -2.10), n=16)
        m.solid((x, .37, -2.10), (.28, .74, .28), tag="stool")
        m.info.setdefault("points", {})[f"stool_{i}_sit"] = [x, .75, -2.10]
    kitchen(m, inn, TEAL)
    pantry(m, inn, x0, zb)
    for i, x in enumerate((-2.1, 2.3), 1):
        pendant(m, f"lamp_{i}", (x, H - .06, -1.35), .55, .15, (186, 92, 62))
    pendant(m, "lamp_3", (.4, H - .06, .75), .45, .16, (70, 104, 104))
    # outside: a hanging cup sign, a picture menu, plants
    sign(out, (0, H - .42, -2.36), "cup", .60, CREAM, TEAL)
    for x in (-3.02, 3.02):
        pot_plant(out, (x, 0, -2.80), .12, .22, 10 if x < 0 else 4, .44, (150, 146, 136), n=11)
        m.solid((x, .15, -2.80), (.26, .32, .26), tag="pot")
    out.box((-2.3, .60, zb + .20), (.62, .9, .36), "metal", (150, 154, 150), .01)
    m.solid((-2.3, .5, zb + .16), (.62, 1.0, .36), tag="box")
    far = far_shell(m, [(w, "paint", CREAM) for w in walls], slopes)
    for a, b in ((-3.16, -1.08), (1.42, 3.16)):
        far.box(((a + b) / 2, .52, -1.47), (b - a, 1.05, .4), "paint", TEAL, 0)
    far.box((.5, .5, 1.1), (4.6, 1.0, .6), "paint", (120, 90, 66), 0)
    for x in (x0 + .07, x1 - .07):
        far.box((x, 1.3, -2.3), (.13, 2.6, .13), "paint", TEAL, 0)
    m.note(far_from=60.0, ends={k: 34.0 for k in ("in_", "stool", "stove", "tap", "counter", "lamp", "bar", "goods")})
    m.info["probe"] = {"at": [0, 1.5, .1], "size": [6.4, 3.1, 5.2], "energy": .8, "colour": [.93, .91, .86]}


def kitchen(m, inn, teal):
    """Stove, counter and sink in one line at z = 1, all facing the street."""
    k, z = m.mark(), 1.10
    c, g = m.part("counter", (-.5, 0, z)), m.part("in_kitchen")
    # built facing +Z about x = 0, then turned round, so left and right swap
    stove(m, 1.5, z, colour=(206, 208, 202))
    cupboard(c, .16, 1.18, z, teal, 2, 1)
    cupboard(c, -1.10, .16, z, teal, 3, 0)
    cupboard(g, -2.88, -2.02, z, teal, 2, 0)
    cupboard(g, -2.02, -1.10, z, teal, 1, 3)
    worktop(c, -2.05, 1.185, z - .32, z + .33, "stone", (196, 190, 178))
    worktop(c, -2.90, -2.05, z - .32, z + .33, "stone", (196, 190, 178), hole=(-2.86, -2.14, z - .17, z + .23))
    sink(m, -2.5, z + .01, w=.72, d=.36)
    for x0, x1 in ((-2.90, 1.19), (1.19, 1.83)):
        g.box(((x0 + x1) / 2, .55, z - .335), (x1 - x0, 1.02, .03), "wood", (150, 112, 78), .004)
    g.box((-.53, 1.09, z - .30), (4.72, .03, .18), "wood", (160, 118, 80), .006)
    m.solid((-.86, .45, z), (4.08, .92, .64), tag="counter")
    # things in use on the work surface
    g.lathe([(0, 0), (.13, 0), (.15, .02), (.15, .05), (.145, .05), (.14, .025), (0, .012)], "metal", (200, 198, 192), at=(-.55, .90, z + .05), n=22)
    for i, c0 in enumerate(((186, 116, 78), (206, 200, 184), (92, 116, 132), (206, 200, 184), (186, 116, 78))):
        a = i * 1.257
        g.lathe([(0, .072), (.032, .072), (.036, .068), (.037, .03), (.033, 0), (.029, 0), (.03, .01), (0, .012)][::-1], "glaze", c0, at=(-.55 + .085 * math.cos(a), .915, z + .05 + .085 * math.sin(a)), n=12)
    jar(g, (.95, .90, z - .20), .055, .17, (120, 74, 44), level=.8)
    jar(g, (.80, .90, z - .20), .055, .17, (222, 190, 120), level=.6)
    jar(g, (.65, .90, z - .20), .055, .17, (206, 128, 60), level=.7)
    for i, (x, col) in enumerate(((-.2, (226, 170, 90)), (.15, (176, 110, 60)))):      # covered cakes on the ledge
        g.lathe([(0, 0), (.055, 0), (.02, .02), (.02, .06), (.115, .07), (.12, .078), (0, .076)], "glaze", (226, 220, 204), at=(x, 1.105, z - .30), n=20)
        g.lathe([(0, .0), (.075, 0), (.082, .02), (.07, .045), (0, .052)], "food", col, at=(x, 1.183, z - .30), n=16, cell=cell(FOOD.index("bread"), inset=.03))
        g.lathe([(.105, 0), (.105, .06), (.08, .105), (.012, .125), (.012, .14), (0, .142)], "jar", None, at=(x, 1.183, z - .30), n=18)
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
    q = np.random.default_rng(12)
    for w, x, y in ((2.2, -1.0, 1.35), (2.2, -1.0, 1.75), (1.7, 1.9, 1.35), (1.7, 1.9, 1.75)):
        p.push((0, 0, z), yaw=180)
        shelf(p, (-x, y, 0), w, .22, WOOD)
        for i in range(int(w / .17)):
            a = -x - w / 2 + .12 + i * .17
            t = q.random()
            col = ((186, 116, 78), (206, 200, 184), (92, 116, 132), (112, 136, 120))[q.integers(0, 4)]
            if y < 1.5 and t < .6:
                p.lathe([(.028, 0), (.036, .01), (.040, .08), (.037, .08), (.034, .012), (0, .01)], "glaze", col, at=(a, y, .10), n=10)
            elif t < .85:
                jar(p, (a, y, .11), .045, .13 + .05 * q.random(), ((120, 74, 44), (222, 190, 120), (232, 226, 210), (92, 110, 66))[q.integers(0, 4)], level=.4 + .5 * q.random())
            else:
                bottle(p, (a, y, .11), .032, .23, (72, 96, 74), "gloss")
        p.pop()
    picture(p, (.45, 1.62, z - .01), .34, .34, "fruit", 180, WOOD)
    clock(p, (.45, 2.12, z - .012), .13, 180)
    crate(p, (-1.5, 0, 2.38), (.52, .27, .36), (178, 140, 98), 3)
    crate(p, (-1.5, .28, 2.38), (.52, .27, .36), (178, 140, 98), -4)
    m.solid((-1.5, .28, 2.38), (.54, .56, .38), tag="crates")
    sack(p, (-.75, 0, 2.38), (190, 168, 130), (.36, .46, .28), (112, 74, 48), 8)
    m.solid((-.75, .24, 2.38), (.38, .5, .32), tag="sack")
    p.box((1.9, .80, 2.36), (1.7, .04, .46), "wood", (150, 108, 72), .006)
    for sx in (-1, 1):
        p.box((1.9 + sx * .78, .39, 2.36), (.05, .78, .40), "wood", DARK, .005)
    for i in range(3):
        p.ball((1.35 + i * .17, .875, 2.36), (.075, .058, .15), "food", None, 14, 8, cell=cell(FOOD.index("bread"), inset=.03), rot=turn(8 - 7 * i))
    radio(p, (2.45, .82, 2.40), 190, (92, 116, 120))
    m.solid((1.9, .41, 2.36), (1.7, .82, .46), tag="table")


def build(name):
    m = Model(name)
    (market if name == "market" else cafe)(m)
    if name == "market":
        m.light = dict(near=.8, far=5, rays=32, strength=.8, room=.2, ground=True)
    return m
