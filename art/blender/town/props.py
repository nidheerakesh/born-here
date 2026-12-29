"""Loose things at true size: kitchenware, tools, furniture that moves, and toys.

Vessels stand on their base at the origin. Long tools lie along X with the working end at +X.
"""
import math
import numpy as np
import sculta
from decor import basket as weave_basket, crate as slat_crate, guitar as guitar_shape
from furniture import BLACK, DARK, STEEL, WOOD, stool as stool_shape
from kit import Model, cell, tint, turn

ENAMEL = (255, 247, 232)
VESSELS = {}        # name -> inner size, filled in while building and written to vessels.json


def ring(m, r, y0, y1, wall, n=12, r2=None, tag="Side"):
    """Solid boxes round a hollow vessel. r is the inner radius at the bottom, r2 at the rim."""
    r2 = r if r2 is None else r2
    slope = math.atan2(r2 - r, y1 - y0)
    t = max(wall, .006)
    for i in range(n):
        a = 2 * math.pi * i / n
        rm = (r + r2) / 2 + t / 2 / math.cos(slope)
        w = 2 * (max(r, r2) + t) * math.tan(math.pi / n)
        m.solid((math.cos(a) * rm, (y0 + y1) / 2, math.sin(a) * rm), (w, (y1 - y0) / math.cos(slope), t), yaw=-math.degrees(a) - 90, pitch=math.degrees(slope), tag=tag)


def base(m, r, t):
    for yaw in (0, 45):
        m.solid((0, t / 2, 0), (r * 1.72, t, r * 1.72 * (.5 if yaw else 1)), yaw=yaw, tag="Base")


def vessel(name, r, r2, h, wall, foot):
    v = math.pi * h * (r * r + r * r2 + r2 * r2) / 3 * 1e6
    VESSELS[name] = {"inner_radius_bottom": r, "inner_radius_top": r2, "inner_height": h, "wall": wall, "floor_y": foot, "rim_y": round(foot + h, 4), "holds_ml": round(v)}


def loop(p, x, y, z, w, out, r, mat, col, side=1):
    """A bent bar handle on the side of a pot."""
    t = np.linspace(-1, 1, 9)
    p.tube([(x + side * out * (1 - abs(q) ** 3.2), y + .008 * (1 - q * q), z + q * w) for q in t], r, mat, col, n=8)
    for s in (-1, 1):
        p.box((x, y, z + s * w), (.008, .024, .020), mat, col, .002)


def pot(m, p):
    r, h, w, f = .100, .124, .0025, .004
    p.lathe([(0, .0005), (r - .012, .0), (r, .006), (r + w, .016), (r + w, f + h - .004), (r + w + .003, f + h - .002), (r + w + .003, f + h), (r, f + h + .0005), (r, .018), (r - .010, f + .002), (0, f)], "glaze", (40, 160, 154), n=36)
    for s in (-1, 1):
        loop(p, s * (r + w), .095, 0, .042, .040, .0055, "plain", (255, 244, 224), s)
    lid = m.part("lid", (0, f + h, 0))
    y = f + h
    lid.lathe([(0, y + .020), (.05, y + .018), (r - .004, y + .004), (r + .005, y + .002), (r + .006, y + .0045), (r - .002, y + .0075), (.05, y + .021), (0, y + .0232)], "glaze", (40, 160, 154), n=36)
    lid.lathe([(.006, 0), (.006, .010), (.018, .016), (.019, .024), (.010, .030), (0, .031)], "plain", (255, 244, 224), at=(0, y + .022, 0), n=16)
    vessel("pot", r, r, h, w, f)
    base(m, r + w, f)
    ring(m, r, f, f + h, w)
    for s in (-1, 1):
        m.solid((s * (r + .024), .098, 0), (.040, .014, .094), tag="Handle")
    m.info["points"] = {"grip_left": [-(r + .040), .10, 0], "grip_right": [r + .040, .10, 0], "food": [0, f, 0]}


def pan(m, p):
    sculta.draw(p, "pan", "metal", (84, 88, 108))
    r, r2, h, w, f = .103, .131, .045, .004, .0045
    vessel("pan", r, r2, h, w, f)
    base(m, r + w, f)
    ring(m, r, f, f + h, w, r2=r2)
    m.solid((.215, .034, 0), (.20, .012, .022), roll=9, tag="Handle")
    m.info["points"] = {"grip_right": [.25, .043, 0], "food": [0, f, 0]}


def steam(m, p):
    r, h, w, f = .112, .088, .002, .003
    p.lathe([(0, .0), (r - .008, 0), (r + w, .008), (r + w, f + h - .002), (r + w + .003, f + h), (r, f + h), (r, .012), (r - .008, f), (0, f)], "glaze", (250, 186, 62), n=36)
    for s in (-1, 1):
        loop(p, s * (r + w), .060, 0, .042, .038, .0055, "wood", (170, 104, 62), s)
    tray = m.part("tray", (0, f + h - .010, 0))
    tray.push((0, f + h - .020, 0))
    sculta.draw(tray, "tray", "metal", (255, 247, 232))
    tray.pop()
    y = f + h + .044
    lid = m.part("lid", (0, y, 0))
    lid.lathe([(0, y + .032), (.06, y + .028), (r - .002, y + .006), (r + .007, y + .003), (r + .008, y + .0055), (r - .001, y + .009), (.06, y + .031), (0, y + .0352)], "glaze", (250, 186, 62), n=36)
    lid.lathe([(.006, 0), (.006, .010), (.018, .016), (.019, .024), (.010, .030), (0, .031)], "wood", (170, 104, 62), at=(0, y + .034, 0), n=16)
    vessel("steam", r, r, h, w, f)
    VESSELS["steam"]["tray"] = {"floor_y": round(f + h - .0145, 4), "inner_radius": .1105, "inner_height": .057}
    base(m, r + w, f)
    ring(m, r, f, f + h, w)
    ring(m, .111, f + h, y, .003, tag="Tray")
    m.info["points"] = {"grip_left": [-(r + .038), .065, 0], "grip_right": [r + .038, .065, 0], "food": [0, f, 0]}


def bowl(m, p, col=(96, 186, 220), band=(255, 246, 226)):
    r, r2, h, w, f = .040, .076, .054, .0035, .012
    p.lathe([(0, .004), (.028, .003), (.030, 0), (.035, 0), (.036, .006), (.048, .013), (.066, .032), (.076, .054)], "glaze", col, n=32, crease=50)
    p.lathe([(.076, .054), (.0795, .0655), (.0785, .0665), (.0765, .066)], "glaze", band, n=32, crease=50)
    p.lathe([(.0765, .066), (.072, .050), (.060, .030), (.044, .016), (.02, .0122), (0, .012)], "glaze", (255, 247, 232), n=32)
    vessel("bowl", r, r2, h, w, f)
    base(m, .036, f)
    ring(m, r, f, f + h, w, r2=r2, n=10)
    m.info["points"] = {"grip_left": [-.078, .058, 0], "grip_right": [.078, .058, 0], "food": [0, f, 0]}


def plate(m, p):
    p.lathe([(0, .003), (.062, .003), (.064, 0), (.069, 0), (.070, .004), (.092, .010), (.120, .0205), (.122, .022), (.1205, .0238)], "glaze", (255, 246, 228), n=40)
    p.lathe([(.1205, .0238), (.110, .0205)], "glaze", (44, 164, 156), n=40)
    p.lathe([(.110, .0205), (.093, .0145), (.080, .0082), (.074, .0066), (0, .0064)], "glaze", (255, 246, 228), n=40)
    vessel("plate", .078, .118, .017, .004, .0064)
    base(m, .072, .0064)
    ring(m, .078, .0064, .0225, .004, r2=.117, n=10)
    m.info["points"] = {"food": [0, .0064, 0]}


def board(m, p):
    sculta.draw(p, "board", "wood", (217, 151, 79))
    VESSELS["board"] = {"flat": True, "size": [.36, .24], "floor_y": .020, "holds_ml": 1000}
    m.solid((-.02, .010, 0), (.32, .020, .24), tag="Board")
    m.solid((.171, .010, 0), (.018, .020, .24), tag="Board")
    m.info["points"] = {"food": [-.028, .020, 0], "grip_right": [.150, .010, 0]}


def knife(m, p):
    # A wedge blade, drawn as sections from heel to tip, lying on its side
    prof = [(0.0, -.022, .020), (.02, -.0225, .020), (.09, -.021, .019), (.14, -.015, .0185), (.170, -.004, .0175), (.184, .0135, .0160)]
    P, N, U, F = [], [], [], []
    for s in (1, -1):
        b = len(P)
        for x, edge, spine in prof:
            t = .0011 * (1 - x / .26)
            for z, y in ((edge, 0), (edge + (spine - edge) * .35, t * .8), (spine, t)):
                P.append((x, .0125 + s * y, z)); N.append((0, s, -.12)); U.append((x / .4 * 1.5, z / .4))
        for i in range(len(prof) - 1):
            for j in range(2):
                F.append([b + i * 3 + j, b + i * 3 + 3 + j, b + i * 3 + 4 + j, b + i * 3 + 1 + j])
    p.add(P, N, U, F, "metal", tint("metal", (255, 250, 238)))
    sp = [(x, .0125 + s * .0011 * (1 - x / .26), z) for x, _, z in prof for s in (1, -1)]
    p.add(sp, [(0, 0, 1)] * len(sp), [(q[0], q[1]) for q in sp], [[2 * i, 2 * i + 2, 2 * i + 3, 2 * i + 1] for i in range(len(prof) - 1)], "metal", tint("metal", (223, 217, 208)))
    p.add([(0, .0136, -.022), (0, .0114, -.022), (0, .0114, .020), (0, .0136, .020)], [(-1, 0, 0)] * 4, [(0, 0)] * 4, [[0, 1, 2, 3]], "metal", tint("metal", (223, 217, 208)))
    p.cyl((-.012, .0125, .006), (.004, .0125, .006), .0095, "metal", (218, 212, 203), n=12)
    p.pillow((-.066, .0125, .007), (.118, .023, .028), "wood", (116, 64, 38), power=4.5, nu=16, nv=6)
    for x in (-.035, -.066, -.098):
        p.cyl((x, .0008, .007), (x, .0242, .007), .0032, "metal", (223, 209, 156), n=8)
    m.solid((.090, .0125, 0), (.18, .004, .038), tag="Blade")
    m.solid((-.066, .0125, .007), (.118, .023, .028), tag="Grip")
    m.info["points"] = {"grip_right": [-.066, .0125, .007], "edge": [.08, .0125, -.021], "tip": [.184, .0125, .0145]}


def _dish(p, x, y, r, deep, long, mat, col):
    """The bowl of a spoon: a dished oval with thickness, opening upwards."""
    for s, k in ((1, 0.0), (-1, .0012)):
        def fn(u, v):
            t = u * 2 * math.pi
            q = v
            return np.array([x + math.cos(t) * r * long * q * (1 + .06 * math.cos(t)), y + deep * (q * q - 1) - k * (1 - .5 * q), math.sin(t) * r * q])
        p.grid(fn, 20, 4, mat, col, flip=s > 0)
        p.n[-1][:21] = (0, s, 0)


def spoon(m, p):
    _dish(p, .062, .0095, .0195, .0085, 1.35, "metal", (255, 247, 232))
    p.tube([(.038, .0088, 0), (.022, .0105, 0), (-.03, .0085, 0), (-.085, .0035, 0), (-.108, .0030, 0)], [.0035, .0026, .0026, .0038, .0030], "metal", (255, 247, 232), n=8)
    m.solid((.062, .005, 0), (.050, .009, .036), tag="Bowl")
    m.solid((-.035, .006, 0), (.15, .006, .009), tag="Grip")
    m.info["points"] = {"grip_right": [-.085, .004, 0], "tip": [.062, .003, 0]}


def ladle(m, p):
    p.push((.135, .0, 0))
    p.lathe([(0, 0), (.018, .002), (.034, .013), (.0405, .030), (.0415, .034), (.0395, .034), (.0325, .0145), (.017, .0040), (0, .0022)], "metal", (255, 247, 232), n=24)
    p.pop()
    p.tube([(.098, .031, 0), (.080, .046, 0), (.02, .040, 0), (-.08, .022, 0), (-.150, .0085, 0)], [.0042, .0036, .0036, .0044, .0050], "metal", (255, 247, 232), n=8)
    p.tube([(-.095, .0194, 0), (-.150, .0085, 0), (-.168, .0060, 0)], [.0075, .0085, .0060], "plain", BLACK, n=10)
    m.solid((.135, .016, 0), (.066, .030, .066), tag="Bowl")
    m.solid((-.04, .028, 0), (.25, .008, .012), roll=-8, tag="Grip")
    m.info["points"] = {"grip_right": [-.13, .012, 0], "tip": [.135, .002, 0], "pour": [.176, .034, 0]}


def spatula(m, p):
    p.push((0, .004, 0))
    sculta.draw(p, "spatula", "metal", (235, 227, 215))
    p.pop()
    p.tube([(.040, .0045, 0), (.01, .012, 0), (-.05, .013, 0), (-.150, .0080, 0)], [.0035, .0035, .0040, .0040], "metal", (235, 227, 215), n=8)
    p.pillow((-.105, .0105, 0), (.115, .018, .024), "wood", (160, 84, 34), power=3.5, nu=14, nv=6)
    m.solid((.10, .004, 0), (.10, .004, .078), tag="Blade")
    m.solid((-.06, .011, 0), (.20, .014, .020), tag="Grip")
    m.info["points"] = {"grip_right": [-.105, .0105, 0], "tip": [.15, .004, 0]}


def wooden_spoon(m, p):
    _dish(p, .125, .0125, .028, .0095, 1.4, "wood", (208, 141, 68))
    p.tube([(.092, .0105, 0), (.075, .012, 0), (-.02, .0085, 0), (-.150, .0065, 0)], [.0085, .0062, .0056, .0065], "wood", (208, 141, 68), n=10)
    m.solid((.125, .007, 0), (.078, .012, .052), tag="Bowl")
    m.solid((-.03, .008, 0), (.24, .011, .013), tag="Grip")
    m.info["points"] = {"grip_right": [-.09, .0075, 0], "tip": [.125, .004, 0]}


def cup(m, p, col=(246, 178, 62)):
    p.lathe([(0, .003), (.026, .003), (.028, 0), (.033, .001), (.0375, .010), (.0400, .045), (.0405, .084), (.0395, .086), (.0372, .084), (.0366, .045), (.0338, .012), (.028, .0072), (0, .0068)], "glaze", col, n=28, crease=60)
    t = np.linspace(-1.25, 1.25, 10)
    p.tube([(.037 + .030 * math.cos(q) - .004, .046 + .027 * math.sin(q), 0) for q in t], .0046, "glaze", col, n=8)
    vessel("cup", .033, .037, .077, .003, .0068)
    base(m, .036, .0068)
    ring(m, .0345, .0068, .084, .0035, r2=.037, n=8)
    m.solid((.055, .046, 0), (.024, .056, .010), tag="Handle")
    m.info["points"] = {"grip_right": [.062, .046, 0], "drink": [-.038, .085, 0]}


def kettle(m, p):
    col = (232, 84, 56)
    p.lathe([(0, 0), (.080, 0), (.092, .004), (.099, .022), (.097, .062), (.083, .100), (.060, .122), (.050, .127), (.046, .127), (.046, .120)], "glaze", col, n=36, crease=50)
    p.tube([(.080, .040, 0), (.112, .058, 0), (.130, .090, 0), (.152, .118, 0)], [.022, .0165, .0125, .0100], "glaze", col, n=14, ends=False)
    p.tube([(.150, .1155, 0), (.1525, .1185, 0)], [.0112, .0108], "metal", STEEL, n=14)
    p.tube([(.1522, .1181, 0), (.140, .103, 0)], [.0085, .0085], "plain", BLACK, n=10)
    t = np.linspace(.32, math.pi - .32, 13)
    p.tube([(math.cos(q) * .078, .110 + math.sin(q) * .098, 0) for q in t], .0042, "metal", STEEL, n=8)
    p.tube([(math.cos(q) * .078, .110 + math.sin(q) * .098, 0) for q in np.linspace(1.0, math.pi - 1.0, 7)], [.008, .0105, .011, .011, .011, .0105, .008], "wood", (136, 68, 32), n=10)
    for s in (-1, 1):
        p.box((s * .074, .118, 0), (.018, .026, .016), "metal", STEEL, .004)
    lid = m.part("lid", (0, .125, 0))
    lid.lathe([(.050, .1255), (.049, .129), (.030, .137), (.008, .140), (.006, .147), (.0125, .152), (.0125, .158), (.006, .162), (0, .1625)], "glaze", col, n=28, crease=50)
    vessel("kettle", .092, .060, .115, .002, .003)
    m.solid((0, .062, 0), (.17, .124, .17), tag="Body")
    m.solid((.125, .085, 0), (.03, .08, .024), roll=-38, tag="Spout")
    m.solid((0, .205, 0), (.11, .016, .022), tag="Handle")
    m.info["points"] = {"grip_right": [0, .208, 0], "pour": [.153, .119, 0]}


def basket(m, p):
    weave_basket(p, (0, 0, 0), .19, .20, handle=True)
    vessel("basket", .14, .175, .18, .010, .014)
    base(m, .14, .014)
    ring(m, .14, .014, .2, .010, r2=.172, n=10)
    m.info["points"] = {"grip_right": [0, .405, 0], "inside": [0, .02, 0]}


def bottle(m, p):
    p.lathe([(0, .008), (.026, .003), (.033, .0), (.037, .004), (.0375, .15), (.030, .185), (.0145, .215), (.0135, .262), (.0160, .263), (.0160, .272), (.0125, .273), (.0118, .215), (0, .213)], "gloss", (45, 118, 71), n=24, crease=50)
    p.lathe([(.0165, .258), (.0165, .280), (0, .281)], "plain", (116, 103, 90), n=16)
    m.solid((0, .095, 0), (.066, .19, .066), tag="Body")
    m.solid((0, .235, 0), (.030, .09, .030), tag="Neck")
    m.info["points"] = {"grip_right": [0, .10, 0], "drink": [0, .281, 0]}


def crate(m, p):
    slat_crate(p, (0, 0, 0), (.52, .27, .36), (208, 150, 83))
    m.solid((0, .008, 0), (.50, .016, .34), tag="Base")
    for s in (-1, 1):
        m.solid((0, .135, s * .173), (.52, .27, .014), tag="Side")
        m.solid((s * .253, .135, 0), (.014, .27, .33), tag="Side")
    m.info["points"] = {"grip_left": [-.26, .22, 0], "grip_right": [.26, .22, 0], "inside": [0, .02, 0]}


def _shaft(p, x0, x1, y, r=.0155, col=(204, 148, 83)):
    n = 9
    xs = np.linspace(x0, x1, n)
    p.tube([(x, y + .003 * math.sin(x * 5), .003 * math.sin(x * 3.1 + 1)) for x in xs], [r * (1 + .05 * math.sin(i * 1.9)) for i in range(n)], "wood", col, n=10)


def hoe(m, p):
    """Rests on its edge and the end of its shaft, as a dropped hoe does."""
    slope = math.degrees(math.atan2(.150, 1.42))
    p.push((-.78, .016, 0), roll=slope)
    _shaft(p, 0, 1.45, 0)
    p.pop()
    p.push((.62, .001, 0), rot=turn(0, 0, slope) @ turn(90) @ turn(0, 90))
    sculta.draw(p, "hoe", "iron", (139, 130, 119))
    p.pop()
    m.solid((-.08, .092, 0), (1.42, .030, .030), roll=slope, tag="Shaft")
    m.solid((.62, .08, 0), (.012, .15, .165), roll=slope, tag="Head")
    m.info["points"] = {"grip_left": [-.10, .088, 0], "grip_right": [-.62, .033, 0], "tip": [.63, .002, 0]}


def broom(m, p):
    _shaft(p, -.78, .42, .030, .013, (184, 71, 35))
    p.pillow((.45, .030, 0), (.085, .046, .15), "wood", (176, 108, 50), power=5, nu=14, nv=4)
    r = p.rng
    for i in range(74):
        z, y = (i % 15 - 7) * .0095, .030 + (i // 15 - 2) * .0075
        dz, dy = (z * 1.55) + (r.random() - .5) * .02, .030 + (y - .030) * 1.2 + (r.random() - .5) * .012
        L = .26 + .03 * r.random()
        p.tube([(.48, y, z), (.60, (y + dy) / 2, z * 1.2 + (dz - z) * .2), (.48 + L, max(dy, .004), dz)], [.0032, .0026, .0014], "weave", (229, 183, 87), n=4, ends=False)
    p.box((.535, .030, 0), (.012, .049, .165), "cloth", (184, 44, 26), .004)
    m.solid((-.18, .030, 0), (1.2, .026, .026), tag="Shaft")
    m.solid((.60, .026, 0), (.30, .044, .20), tag="Head")
    m.info["points"] = {"grip_left": [.0, .030, 0], "grip_right": [-.62, .030, 0], "tip": [.75, .008, 0]}


def bucket(m, p):
    col = (120, 196, 226)
    p.lathe([(0, .008), (.104, .008), (.106, 0), (.110, .0), (.112, .012), (.128, .13), (.146, .268), (.150, .272), (.150, .278), (.145, .280), (.142, .270), (.108, .016), (0, .012)], "metal", col, n=32)
    for y, r in ((.09, .1235), (.19, .1365)):
        p.lathe([(r - .001, 0), (r + .003, .003), (r + .0015, .006)], "metal", col, at=(0, y, 0), n=32, crease=80)
    h = m.part("handle", (0, .262, 0))
    t = np.linspace(0, math.pi, 15)
    h.tube([(math.cos(q) * .150, .262 + math.sin(q) * .145, 0) for q in t], .0035, "metal", (176, 171, 161), n=6)
    h.cyl((-.05, .407, 0), (.05, .407, 0), .0115, "wood", (184, 114, 51), n=10)
    for s in (-1, 1):
        p.box((s * .148, .262, 0), (.006, .036, .030), "metal", col, .002)
    vessel("bucket", .108, .142, .262, .002, .012)
    base(m, .112, .012)
    ring(m, .108, .012, .278, .004, r2=.142, n=12)
    m.info["points"] = {"grip_right": [0, .407, 0]}


def clipboard(m, p):
    p.box((0, .002, 0), (.225, .004, .32), "wood", (161, 94, 44), .001)
    p.box((.001, .0048, .008), (.210, .0014, .290), "plain", (255, 247, 232), 0, yaw=.8)
    p.box((-.002, .0058, .010), (.210, .0008, .290), "plain", (255, 247, 232), 0, yaw=-.4)
    for i in range(14):
        z = -.095 + i * .0165
        w = .09 + .07 * abs(math.sin(i * 2.3))
        p.add([(-.085, .0063, z), (-.085 + w, .0063, z), (-.085 + w, .0063, z + .0022), (-.085, .0063, z + .0022)], [(0, 1, 0)] * 4, [(0, 0)] * 4, [[0, 1, 2, 3]], "plain", (.16, .17, .22))
        p.add([(.082, .0063, z - .003), (.090, .0063, z - .003), (.090, .0063, z + .005), (.082, .0063, z + .005)], [(0, 1, 0)] * 4, [(0, 0)] * 4, [[0, 1, 2, 3]], "plain", (.5, .5, .5) if i % 3 else (.12, .38, .25))
    p.box((0, .0085, -.146), (.105, .009, .030), "metal", STEEL, .003)
    p.tube([(-.04, .012, -.150), (-.03, .020, -.166), (.03, .020, -.166), (.04, .012, -.150)], .0022, "metal", STEEL, n=6)
    p.cyl((.095, .008, -.06), (.097, .008, .08), .004, "plain", (30, 77, 160), n=8)
    m.solid((0, .005, 0), (.225, .010, .32), tag="Board")
    m.info["points"] = {"grip_left": [-.11, .004, .05]}


def ball(m, p):
    """A stitched leather ball, 22 cm: twelve dark patches and twenty pale ones with sunken seams."""
    R, g = .110, (1 + 5 ** .5) / 2
    c = np.array([(0, a, b * g) for a in (-1, 1) for b in (-1, 1)] + [(a, b * g, 0) for a in (-1, 1) for b in (-1, 1)] + [(b * g, 0, a) for a in (-1, 1) for b in (-1, 1)], float)
    near = lambda a, b: a != b and np.linalg.norm(c[a] - c[b]) < 2.1
    cut = {(a, b): c[a] * 2 / 3 + c[b] / 3 for a in range(12) for b in range(12) if near(a, b)}
    faces = [([q for (a, _), q in cut.items() if a == k], (236, 90, 56)) for k in range(12)]
    for a in range(12):
        for b in range(a):
            for d in range(b):
                if near(a, b) and near(b, d) and near(a, d):
                    faces.append(([cut[k] for k in ((a, b), (b, a), (b, d), (d, b), (d, a), (a, d))], (255, 250, 238)))
    for pts, col in faces:
        mid = np.mean(pts, 0)
        n = mid / np.linalg.norm(mid)
        x = pts[0] - mid; x /= np.linalg.norm(x); y = np.cross(n, x)
        pts = sorted(pts, key=lambda q: math.atan2((q - mid) @ y, (q - mid) @ x))
        ring = [q + (w - q) * t for q, w in zip(pts, pts[1:] + pts[:1]) for t in (0, .5)]
        k = len(ring)
        P, N, C, F = [n * R], [n], [1.0], []
        for f, dip, shade in ((.55, 0, 1), (.93, 0, 1), (1.0, .0016, .38)):
            for q in ring:
                w = mid + (q - mid) * f
                w = w / np.linalg.norm(w)
                P.append(w * (R - dip)); N.append(w + (q - mid) * (.25 if f == 1 else 0)); C.append(shade)
        for i in range(k):
            h = (i + 1) % k
            F.append([0, 1 + i, 1 + h])
            F += [[1 + r * k + i, 1 + r * k + h, 1 + r * k + k + h, 1 + r * k + k + i] for r in (0, 1)]
        p.add(np.array(P) + (0, R, 0), N, [(0, 0)] * len(P), F, "plain", np.array(C)[:, None] * tint("plain", col))
    m.info["sphere"] = {"at": [0, R, 0], "radius": R}


def stool(m, p):
    stool_shape(p, (0, 0, 0), .46, .165, (200, 131, 62))
    m.solid((0, .445, 0), (.29, .03, .29), tag="Seat")
    m.solid((0, .215, 0), (.26, .43, .26), tag="Legs")
    m.info["points"] = {"sit": [0, .46, 0]}


def guitar(m, p):
    p.push((0, .0, 0), rot=np.array([[0, 1, 0], [0, 0, 1], [1, 0, 0]], float))       # lying on its back, neck along +X
    guitar_shape(p, (0, 0, 0), 0, 0)
    p.pop()
    m.solid((.26, .046, 0), (.49, .092, .34), tag="Body")
    m.solid((.76, .088, 0), (.52, .024, .055), tag="Neck")
    m.info["points"] = {"grip_left": [.80, .09, 0], "grip_right": [.24, .10, 0]}


def shelf(m, p):
    """The free-standing pantry shelf of the item list."""
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.box((sx * .43, .80, sz * .15), (.040, 1.60, .040), "wood", (184, 114, 55), .005)
    pts = {}
    for i, y in enumerate((.12, .52, .92, 1.32)):
        for k in range(3):
            p.box((0, y, -.11 + k * .11), (.94, .020, .105), "wood", (194, 124, 60), .003, vary=.09)
        m.solid((0, y, 0), (.94, .022, .34), tag="Board")
        for q in range(3):
            pts[f"slot_{i * 3 + q + 1}"] = [-.29 + q * .29, y + .012, 0]
    for sx in (-1, 1):
        m.solid((sx * .43, .8, 0), (.04, 1.6, .34), tag="Side")
    for s in (-1, 1):
        p.push((0, .80, -.152), roll=s * 57)
        p.box((0, 0, 0), (1.5, .028, .008), "iron", (106, 100, 93), .001)
        p.pop()
    m.info["points"] = pts


def crop_store(m, p):
    """A big slatted bin for the harvest, with a sloping lid."""
    w, h, d = 1.6, .85, .9
    col = (184, 131, 75)
    for j in range(5):
        y = .10 + (h - .10) * (j + .5) / 5
        for s in (-1, 1):
            p.box((0, y, s * (d / 2 - .012)), (w, .125, .022), "wood", col, .004, vary=.12)
            p.box((s * (w / 2 - .012), y, 0), (.022, .125, d - .05), "wood", col, .004, vary=.12)
    for sx in (-1, 0, 1):
        for sz in (-1, 1):
            p.box((sx * (w / 2 - .05), h / 2, sz * (d / 2 - .045)), (.06, h, .045), "wood", col, .005)
    p.box((0, .09, 0), (w - .05, .025, d - .05), "wood", col, .002)
    lid = m.part("lid", (0, h, -d / 2))
    for k in range(5):
        lid.box((0, h + .020, -d / 2 + .10 + k * .19), (w + .06, .024, .185), "wood", (170, 121, 72), .004, vary=.10)
    for s in (-1, 1):
        lid.box((s * .55, h + .040, 0), (.07, .022, d - .04), "wood", (170, 121, 72), .004)
    m.solid((0, h / 2, 0), (w, h, d), tag="Bin")
    m.info["points"] = {"inside": [0, .12, 0], "front": [0, 0, .85]}


def stall_box(m, p):
    """A tilted display crate that sits on a stall, with nine empty slots."""
    p.push((0, .06, 0), pitch=12)
    slat_crate(p, (0, 0, 0), (.86, .13, .56), (204, 145, 80), slats=2)
    for x in (-.143, .143):
        p.box((x, .062, 0), (.012, .10, .53), "wood", (204, 145, 80), .002)
    p.pop()
    for s in (-1, 1):
        p.box((s * .40, .055, -.20), (.03, .16, .05), "wood", (184, 127, 68), .003)
    R = turn(0, 12)
    m.info["points"] = {f"slot_{i + 1}": [round(float(v), 4) for v in R @ np.array([(i % 3 - 1) * .286, .018, (i // 3 - 1) * .165]) + (0, .06, 0)] for i in range(9)}
    m.solid((0, .09, 0), (.86, .13, .56), pitch=12, tag="Crate")


def fishing_rod(m, p):
    xs = np.linspace(-.85, 1.35, 12)
    p.tube([(x, .030 + .012 * max(0, x) ** 2, 0) for x in xs], [.0085 * (1 - .82 * (i / 11)) for i in range(12)], "wood", (184, 108, 35), n=8)
    p.cyl((-.88, .030, 0), (-.52, .030, 0), .0140, "bark", (223, 171, 103), n=12)
    p.cyl((-.44, .0095, -.018), (-.44, .0095, .018), .024, "metal", (141, 139, 135), n=16)
    p.tube([(-.44, .0095, .02), (-.44, .0095, .034), (-.462, .0095, .036), (-.462, .0095, .052)], .0028, "chrome", n=6)
    p.box((-.44, .022, 0), (.05, .010, .012), "metal", (141, 139, 135), .002)
    line = [(-.44, .034, 0)]
    for x in (-.10, .35, .80, 1.35):
        y = .030 + .012 * max(0, x) ** 2
        t = np.linspace(0, 2 * math.pi, 9)
        p.tube([(x, y + .012 + .006 * math.cos(q), .006 * math.sin(q)) for q in t], .0009, "chrome", n=4, ends=False)
        line.append((x, y + .012, 0))
    p.tube(line, .0004, "plain", (255, 247, 232), n=3, ends=False)
    m.solid((-.35, .030, 0), (1.0, .026, .026), tag="Rod")
    m.solid((.65, .034, 0), (1.4, .012, .012), tag="Rod")
    m.info["points"] = {"grip_right": [-.70, .030, 0], "grip_left": [-.36, .030, 0], "line_end": [1.35, .064, 0]}


def watering_can(m, p):
    col = (64, 170, 130)
    p.lathe([(0, .004), (.092, 0), (.098, .004), (.098, .19), (.101, .194), (.101, .200), (.095, .200), (.095, .012), (0, .010)], "iron", col, n=28)
    p.tube([(.09, .045, 0), (.17, .10, 0), (.27, .22, 0)], [.022, .015, .012], "iron", col, n=10, ends=False)
    p.push((.27, .22, 0), rot=turn(0, 0, -40))
    p.lathe([(.012, -.005), (.034, .030), (.036, .034), (0, .040)], "metal", (203, 178, 116), n=18)
    p.pop()
    t = np.linspace(-.5, 2.2, 12)
    p.tube([(-.055 - .095 * math.cos(q - .5), .17 + .105 * math.sin(q - .1), 0) for q in t], .0075, "iron", col, n=8)
    m.solid((0, .10, 0), (.18, .20, .18), tag="Body")
    m.info["points"] = {"grip_right": [-.10, .27, 0], "pour": [.30, .25, 0]}


def bouquet(m, p):
    """Cut flowers tied with string, lying down."""
    for k in range(13):
        a = k * 2.4
        s = np.array([1, .10 * math.sin(a) + .10, .24 * math.cos(a)])
        c = cell((2, 3, 4, 5, 15)[k % 5])
        p.card((-.16, .022, 0), s, .20, .40, "plants", c, (0, 1, .1), rows=2, bend=.05, up=(0, math.cos(a), math.sin(a)))
    for k in range(8):
        a = k * .8
        p.tube([(-.19, .016 + .010 * math.sin(a), .012 * math.cos(a)), (.0, .022 + .010 * math.sin(a), .016 * math.cos(a))], .0022, "plain", (108, 161, 54), n=5)
    p.tube([(-.06, .021 + .017 * math.sin(t), .020 * math.cos(t)) for t in np.linspace(0, 12.6, 25)], .0014, "weave", (219, 184, 116), n=4)
    m.solid((-.02, .03, 0), (.36, .06, .14), tag="Bunch")
    m.info["points"] = {"grip_right": [-.10, .022, 0]}


LIST = {        # name: (function, kilograms)
    "pot": (pot, .9), "pan": (pan, 1.1), "steam": (steam, 1.2), "bowl": (bowl, .3), "plate": (plate, .35), "board": (board, .8),
    "knife": (knife, .15), "spoon": (spoon, .06), "ladle": (ladle, .14), "spatula": (spatula, .11), "wooden_spoon": (wooden_spoon, .05),
    "cup": (cup, .25), "kettle": (kettle, .9), "basket": (basket, .5), "bottle": (bottle, .45), "crate": (crate, 2.2),
    "hoe": (hoe, 1.6), "broom": (broom, .8), "bucket": (bucket, 1.1), "clipboard": (clipboard, .25), "ball": (ball, .43), "stool": (stool, 2.8),
    "guitar": (guitar, 1.8), "shelf": (shelf, 14), "crop_store": (crop_store, 60), "stall_box": (stall_box, 3), "fishing_rod": (fishing_rod, .35),
    "watering_can": (watering_can, .9), "bouquet": (bouquet, .2)}
NAMES = list(LIST)
FIXED = ("shelf", "crop_store", "stall_box")


def build(name):
    make, kg = LIST[name]
    m = Model(name)
    m.folder = "props"
    p = m.part(name + "_mesh")
    m.info.setdefault("points", {})
    make(m, p)
    m.light = dict(near=.12, far=.5, rays=48, strength=.8, room=0, ground=True)
    m.note(mass=kg, meta={"kind": name})
    if name not in FIXED:
        m.note(body="RigidBody3D")
    return m
