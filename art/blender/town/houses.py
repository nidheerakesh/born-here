"""The four neighbours' houses. One plan, turned round for the south side of the street; four different households.

Houses 1 and 2 have the door in the +Z wall and the kitchen on the back wall. Houses 3 and 4 have a porch and the
door in the -Z wall, between the counter and the sink. Beds are always along the +X wall, in three nooks.
"""
import math
import numpy as np
from atlases import FOOD
from decor import *
from furniture import *
from goods import on_shelf
from kit import Model, cell, tint, turn
from merge import indoors
from shell import Wall, board, ceiling, far_shell, floor, gable_roof, gable_top, partition, weatherboards

NAMES = ["house_1", "house_2", "house_3", "house_4"]
X0, X1, H, T = -4.65, 4.65, 2.5, .22

CREAM, WARM = (255, 246, 226), (255, 236, 200)
STYLE = {
    "house_1": dict(out=("plaster", (252, 156, 126)), base=("brick", None, .40, .06), roof=("roof", (72, 112, 178)), pitch=25, trim=CREAM, frame=CREAM, door=((47, 150, 144), "panel", True), shutters=(72, 112, 178),
                    inside=(255, 232, 216), kit=(84, 146, 204), kit2=(255, 226, 170), top=("stone", (250, 236, 210)), hob=(255, 250, 240), curtain=(76, 140, 206), floor=("floor", None), lintel=None,
                    tiles=((255, 250, 240), (84, 146, 204)), lamp=(64, 124, 196), gutter=CREAM),
    "house_2": dict(out=("paint", (124, 196, 232)), base=("stone", (240, 222, 190), .40, .06), roof=("roof", (226, 112, 58)), pitch=24, trim=CREAM, frame=CREAM, door=((232, 84, 47), "boards", False), shutters=None,
                    inside=(255, 226, 164), kit=(240, 146, 62), kit2=(238, 104, 72), top=("wood", (206, 140, 84)), hob=(255, 214, 92), curtain=(236, 96, 60), floor=("floor", None), lintel=None,
                    tiles=((255, 214, 104), (54, 168, 164)), lamp=(250, 170, 56), axis="z", gutter=CREAM),
    "house_3": dict(out=("plaster", (184, 222, 150)), base=("stone", (232, 220, 200), .34, .06), roof=("roof", (136, 62, 100)), pitch=20, trim=(150, 92, 66), frame=CREAM, door=((246, 180, 62), "boards", True), shutters=None,
                    inside=(240, 244, 214), kit=(122, 176, 112), kit2=(190, 214, 140), top=("wood", (176, 112, 72)), hob=(255, 248, 232), curtain=(222, 130, 160), floor=("floor", None), lintel=None,
                    tiles=((250, 250, 226), (122, 186, 130)), lamp=(255, 232, 170), gutter=(150, 92, 66)),
    "house_4": dict(out=("plaster", (255, 176, 176)), base=("stone", (244, 226, 200), .80, .08), roof=("roof", (72, 150, 132)), pitch=25, trim=CREAM, frame=CREAM, door=((84, 116, 214), "boards", False), shutters=(84, 116, 214),
                    inside=(255, 236, 224), kit=(255, 240, 206), kit2=(120, 196, 172), top=("wood", (206, 144, 92)), hob=(250, 150, 170), curtain=(120, 186, 140), floor=("tile", (250, 204, 156)), lintel=None,
                    tiles=((255, 246, 230), (244, 130, 120)), lamp=(120, 186, 140), gutter=CREAM),
}


def build(name):
    s, m = STYLE[name], Model(name)
    south = name in ("house_3", "house_4")
    out, inn, glass = m.part("shell"), m.part("in_walls"), m.part("glass", shade=False)
    zb, zf = (-3.84, 4.10) if not south else (4.10, -3.67)          # outside faces of the back wall and the door wall
    ends, slopes = walls(m, s, south, out, inn, glass)
    za, zc = (min(zb, zf) + T, max(zb, zf) - T)
    floor(inn, X0 + T, X1 - T, za, zc, *s["floor"], step=.7)
    ceiling(inn, X0 + T, X1 - T, za, zc, H, beams=0 if name == "house_1" else 5, beam_colour=(190, 122, 76) if south else (218, 160, 104))
    kitchen(m, s, za, south, name)
    nooks(m, s, za, zc, south, name)
    pendant(m, "lamp_1", (-2.7, H - .001, 1.1), .72, .17, s["lamp"], "cone" if name == "house_3" else "dome")
    pendant(m, "lamp_2", (-1.6 if not south else -1.7, H - .001, -2.0), .45, .14, s["lamp"])
    {"house_1": one, "house_2": two, "house_3": three, "house_4": four}[name](m, m.part("in_living"), out, za, zc)
    far = far_shell(m, [(w, s["out"][0], s["out"][1]) for w in ends], slopes)
    chimney(m.part("chimney"), far, s, name)
    m.wobble(["shell", "chimney", "glass", name + "_far"])
    indoors(m, 65.0, "table")
    m.info["no_shadow"].append("chimney")
    m.note(probe={"at": [0, 1.25, (za + zc) / 2], "size": [X1 - X0 - 2 * T + .1, H + .1, zc - za + .1]})
    return m


def name3(s):
    """Only the green house shows its timbers."""
    return s is STYLE["house_3"]


def walls(m, s, south, out, inn, glass):
    pitch, axis = s["pitch"], s.get("axis", "x")
    mat, col = s["out"]
    zd, zk = (4.10, -3.84) if not south else (-3.67, 4.10)
    mid = (zd + zk) / 2
    L, D = X1 - X0, abs(zd - zk)
    eave = H - .02
    span = 5.0 if axis == "z" else 4.5
    top = lambda side, at: gable_top(side, at, eave, span, 0.0, pitch)
    gable_sides = ("+z", "-z") if axis == "z" else ("+x", "-x")
    mk = lambda side, at, length: Wall(m, side, at, length, H, T, top(side, at) if side in gable_sides else None)
    door_side, back_side = ("+z", "-z") if not south else ("-z", "+z")
    front, back = mk(door_side, (0, 0, zd), L), mk(back_side, (0, 0, zk), L)
    right, left = mk("+x", (X1, 0, mid), D), mk("-x", (X0, 0, mid), D)
    f, tr, li, cu = s["frame"], s["trim"], s["lintel"], s["curtain"]
    kw = dict(trim=f, inn=inn)
    sh = s["shutters"]
    front.door(out, "door", 0, 1.04, 2.06, s["door"][0], frame=f, style=s["door"][1], window=s["door"][2], hinge=-1, trim=f, handle=(255, 206, 96))
    if not south:
        front.window(out, glass, -2.7, 1.4, .90, 2.04, f, (3, 2), shutters=sh, drapes=(cu, .12), **kw)
        front.window(out, glass, 2.6, .9, 1.0, 2.04, f, (2, 2), shutters=sh, drapes=(cu, .3), **kw)
        back.window(out, glass, -1.0, .85, 1.22, 2.04, f, (2, 2), **kw)          # over the sink, seen from inside at x = 1
        left.window(out, glass, 1.0, 1.2, .95, 2.04, f, (2, 2), shutters=sh, drapes=(cu, .1), **kw)
    else:
        front.window(out, glass, 1.65, 1.1, 1.22, 2.04, f, (2, 2), **kw)         # over the counter (x = -1.65)
        front.window(out, glass, -1.02, .6, 1.22, 2.04, f, (1, 2), **kw)         # over the sink
        back.window(out, glass, -2.5, 1.7, .85, 2.04, f, (4, 2), shutters=sh, drapes=(cu, .1), **kw)
        left.window(out, glass, .7, 1.1, .95, 2.04, f, (2, 2), shutters=sh, drapes=(cu, .1), **kw)
    for z in (-2.5, 0, 2.5):
        right.window(out, glass, mid - z, .7, 1.25, 2.02, f, (2, 2), drapes=(cu, .15), **kw)
    ws = (front, back, right, left)
    for w in ws:
        w.build(out, inn, mat, col, colour_in=s["inside"], base=s["base"], step=.65, wear=.08)
        w.solids()
    if mat == "paint":
        for w in ws:
            weatherboards(out, w, .56, 4.6, tuple(int(c * .93) for c in col))
        for x in (X0, X1):
            for z in (zd, zk):
                out.box((x, 1.3, z), (.20, 2.45, .20), "paint", tr, .034)
    if name3(s):         # dark timber set in pale plaster
        for w in ws:
            w.on(out)
            for a in np.linspace(-w.L / 2 + .06, w.L / 2 - .06, 5 if w.L > 9 else 4):
                if not any(h[0] - .15 < a < h[1] + .15 for h in w.holes):
                    out.box((a, 1.38, .008), (.19, 2.18, .060), "wood", tr, .016, vary=.05, skip=("-z", "-y", "+y"))
            out.box((0, H - .10, .010), (w.L, .20, .066), "wood", tr, .016, skip=("-z",))
            out.pop()
    g = dict(gutters=(s["gutter"], .055, .945, .62, .36) if not south else (s["gutter"], .055, .945, .10, .36)) if axis == "x" else dict(gutters=(s["gutter"], .10, .90, .32, .32))
    slopes = gable_roof(m, out, -5, 5, -4.5, 4.5, eave, pitch, *s["roof"], tr, axis=axis, thick=.09, **g)
    if south:
        porch(m, out, s, eave)
    else:
        out.box((0, -.09, zd + .33), (1.8, .18, .66), "stone", (240, 222, 190), .034)
        if axis == "x":         # a small hood over the door
            out.box((0, 2.44, zd + .30), (2.0, .10, .64), *s["roof"], .03, pitch=14)
            for q in (-.62, .62):
                brace_arm(out, (q * 1.22, 1.96, zd), (q * 1.22, 2.36, zd + .44), tr)
    return ws, slopes


def brace_arm(p, a, b, colour):
    board(p, a, b, .09, .09, "paint", colour)
    p.box((a[0], (a[1] + b[1]) / 2, a[2] + .02), (.11, .52, .08), "paint", colour, .02)


def porch(m, p, s, eave):
    z = -4.32
    p.box((0, -.06, -4.08), (9.3, .13, .80), "stone", (236, 220, 192), .03)
    for x in (-4.5, -1.55, 1.55, 4.5):
        p.box((x, eave / 2, z), (.17, eave, .17), "paint", s["trim"], .034)
        p.box((x, .06, z), (.28, .20, .28), "stone", (236, 220, 192), .034)
        m.solid((x, eave / 2, z), (.14, eave, .14), tag="Post")
        for q in (-1, 1):
            if -4.4 < x + q * .4 < 4.4:
                p.tube([(x, eave - .42, z), (x + q * .34, eave - .06, z)], .034, "paint", s["trim"], n=6)
    p.box((0, eave - .06, z), (9.3, .17, .15), "paint", s["trim"], .03)
    for a, b in ((-4.44, -1.61), (1.61, 4.44)):       # rails either side of the way in
        p.box(((a + b) / 2, .78, z), (b - a, .08, .11), "paint", s["trim"], .02)
        for i in range(int((b - a) / .30)):
            p.box((a + .17 + i * .30, .42, z), (.062, .70, .050), "paint", s["trim"], 0, skip=("+y", "-y"))
        m.solid(((a + b) / 2, .42, z), (b - a, .84, .08), tag="Rail")


def chimney(out, far, s, name):
    """`out` is a part of its own without a shadow: the shadow made a dark square on the roof."""
    if name in ("house_1", "house_4"):
        x, z, top = -3.0, -1.6, H + 2.9 * math.tan(math.radians(s["pitch"]))
        for p in (out, far):
            p.box((x, top + .35, z), (.68, 1.56, .62), "brick" if name == "house_1" else "stone", None, .03, roll=-2.5)
        out.box((x, top + 1.12, z), (.86, .16, .80), "concrete", (250, 232, 200), .03, roll=-2.5)
        out.lathe([(.16, 0), (.18, .02), (.145, .28), (.18, .30), (.185, .36), (.14, .37), (.11, .30), (.11, .05)], "plaster", (214, 112, 72), at=(x + .02, top + 1.18, z), n=12)
    else:                   # a plain flue
        x, z = -3.0, -2.4
        y = H + (2.0 if name == "house_2" else 2.1) * math.tan(math.radians(s["pitch"]))
        out.cyl((x, y - .3, z), (x, y + .75, z), .13, "brick", None, n=14)
        out.lathe([(0, -.05), (.17, -.05), (.24, .02), (.22, .07), (0, .20)], "plaster", (214, 112, 72), at=(x, y + .80, z), n=14)


def kitchen(m, s, za, south, name):
    z = za + .33
    c, k = m.part("counter", (-1.4, 0, z)), m.part("in_kitchen")
    kit, (tm, tc) = s["kit"], s["top"]
    stove(m, -3, z + .015, colour=s["hob"])
    right = 1.62 if south else 1.55
    cupboard(k, X0 + T, -3.33, z, kit, 2, 1, colour2=s["kit2"])
    worktop(k, X0 + T, -3.315, za, za + .64, tm, tc)
    m.solid(((X0 + T - 3.33) / 2, .45, z), (-3.33 - X0 - T, .9, .62), tag="counter")
    if south:
        cupboard(c, -2.67, -.62, z, kit, 3, 2, colour2=s["kit2"])
        worktop(c, -2.685, -.60, za, za + .64, tm, tc)
        cupboard(k, .62, right, z, kit, 2, 0, colour2=s["kit2"])
        worktop(k, .60, right + .02, za, za + .64, tm, tc, hole=(.74, 1.30, za + .16, za + .56))
        m.solid((-1.645, .45, z), (2.05, .9, .62), tag="counter"); m.solid(((.62 + right) / 2, .45, z), (right - .62, .9, .62), tag="counter")
        sink(m, 1.02, z + .015, w=.52, d=.36, kind="ceramic" if name == "house_4" else "steel")
    else:
        cupboard(c, -2.67, .50, z, kit, 4, 2, colour2=s["kit2"])
        cupboard(k, .50, right, z, kit, 2, 0, colour2=s["kit2"])
        worktop(c, -2.685, .55, za, za + .64, tm, tc)
        worktop(c, .55, right + .02, za, za + .64, tm, tc, hole=(.70, 1.30, za + .16, za + .56))
        sink(m, 1.0, z + .015, w=.56, d=.36)
        m.solid(((right - 2.67) / 2, .45, z), (right + 2.67, .9, .62), tag="counter")
    # tiles: two colours, laid differently in each house
    a, b = s["tiles"]
    spans = ((X0 + T + .08, -.62), (.66, right)) if south else ((X0 + T + .08, right),)
    n = NAMES.index(name)
    for x0, x1 in spans:
        for i, x in enumerate(np.arange(x0, x1 + .01, .15)):
            for j in range(2):
                on = ((i + j) % 2 == 0, (i % 3 == 0) != (j == 1), j == 1, (i * 5 + j * 3) % 7 == 0)[n]
                glazed(k, (x, .975 + j * .15, za + .010), b if on else a)
    pts = m.info.setdefault("points", {})
    pts["counter_top"] = [-1.0, .90, z]
    q = np.random.default_rng(30 + n)
    if south:           # a tall shelf on the left wall
        g = m.part("shelf", (-4.5, 0, -2.0))
        for y in (.30, .72, 1.14, 1.56):
            g.box((-4.26, y, -2.02), (.32, .040, .84), "wood", WOOD, .011)
        for sz in (-1, 1):
            g.box((-4.26, .84, -2.02 + sz * .43), (.34, 1.68, .044), "wood", DARK, .012)
        m.solid((-4.26, .84, -2.02), (.32, 1.68, .88), tag="shelf")
        for i in range(6):
            pts[f"shelf_slot_{i + 1}"] = [-4.26, (.315, .735, 1.155)[i // 2], -2.20 + .36 * (i % 2)]
        for i in range(4):
            jar(m.part("goods_shelf"), (-4.27, 1.574, -2.35 + i * .20), .048, .13 + .04 * q.random(), ((255, 240, 206), (240, 150, 60), (150, 80, 48), (120, 176, 76))[i], level=.4 + .4 * q.random())
        shelf(k, (-3.75, 1.62, za), .95, .20, WOOD)
        x = -4.1
    else:
        g = m.part("shelf", (0, 1.62, za))
        shelf(g, (-.20, 1.62, za), 1.35, .25, WOOD)
        shelf(g, (-.20, 2.02, za), 1.35, .22, WOOD)
        for i in range(6):
            pts[f"shelf_slot_{i + 1}"] = [-.62 + (i % 3) * .42, 1.62 if i < 3 else 2.02, za + .12]
        shelf(k, (-2.0, 1.62, za), 1.25, .20, WOOD)
        x = -2.5
    for i in range(4):
        jar(m.part("goods_shelf"), (x + i * .15, 1.62, za + .10), .045, .12 + .05 * q.random(), ((255, 240, 206), (150, 80, 48), (250, 206, 90), (232, 100, 60))[(i + n) % 4], level=.35 + .5 * q.random())
    on_shelf(m, [f"shelf_slot_{i}" for i in (1, 2, 3, 5)], (("pot", "jars", "bowls", "pot"), ("bowls", "pot", "jars", "bottles"), ("jars", "bowls", "pot", "jars"), ("pot", "bottles", "pot", "bowls"))[n])
    k.lathe([(0, 0), (.045, 0), (.052, .06), (.050, .13), (.044, .13), (.046, .06), (.040, .01)], "glaze", s["tiles"][1], at=(-2.45, .90, za + .13), n=14)
    for a0, b0 in ((8, 3), (-7, -5), (2, -9)):
        k.push((-2.45, .91, za + .13), roll=a0, pitch=b0)
        k.cyl((0, 0, 0), (0, .22, 0), .0055, "wood", WOOD, n=5)
        k.ball((0, .25, 0), (.024, .036, .007), "wood", WOOD, 8, 5)
        k.pop()
    bottle(k, (-2.62, .90, za + .10), .030, .26, (240, 196, 60), "gloss", cap=(206, 190, 150))
    pot_plant(k, (1.45, .90, za + .15), .06, .11, 11, .22, n=8)
    towel(k, (-3.0, .665, z + .375), .28, .38, None, pattern="stripes")


BEDS = {        # name: three of (width, frame, cover, pattern, metal, messy, pillows, blanket)
    "house_1": [(.98, (160, 95, 48), (255, 247, 232), None, 0, 0, 2, (70, 116, 168)), (.98, (160, 95, 48), (158, 192, 207), None, 0, 0, 2, None), (.95, (160, 95, 48), (211, 199, 175), "quilt", 0, 0, 1, None)],
    "house_2": [(1.05, (184, 111, 51), (212, 79, 30), "quilt", 0, .3, 2, (234, 165, 33)), (.95, (184, 111, 51), (68, 153, 149), None, 0, .4, 2, (223, 119, 31)), (.95, (66, 64, 82), (77, 103, 151), None, 1, 1.0, 1, None)],
    "house_3": [(.98, (136, 88, 56), (227, 219, 196), None, 0, 0, 1, (154, 177, 147)), (.98, (136, 88, 56), (135, 156, 170), None, 0, .3, 1, None), (.95, (136, 88, 56), (229, 220, 197), "stripes", 0, 0, 1, None)],
    "house_4": [(1.0, (191, 123, 62), (130, 168, 109), None, 0, .5, 2, (217, 169, 88)), (.98, (205, 202, 189), (203, 116, 66), None, 1, .4, 2, None), (.95, (191, 123, 62), (223, 209, 174), "quilt", 0, 0, 1, None)],
}


def nooks(m, s, za, zc, south, name):
    p = m.part("in_sleep")
    for i, z in enumerate((-2.5, 0, 2.5), 1):
        w, wood, cover, pat, metal, messy, pil, extra = BEDS[name][i - 1]
        bed(m, f"bed_{i}", (3.38, 0, z), w, 0, wood, cover=cover, pattern=pat, metal=bool(metal), messy=messy, pillows=pil, extra=extra)
    for i, z in enumerate((-1.25, 1.25)):
        partition(m, p, 2.95, X1 - T, z - .05, z + .05, H, s["inside"], post=s["trim"] if name == "house_3" else WOOD)
        nightstand(m, p, (4.23, 0, z + .24), (223, 133, 57) if name != "house_3" else (194, 98, 44), (.34, .50, .30))
    rodz = [(za + .02, -1.32), (-1.18, 1.18), (1.32, zc - .02)]
    for i, (a, b) in enumerate(rodz):
        if south and i == 0:
            a = za + .72
        p.cyl((2.96, 2.16, a), (2.96, 2.16, b), .014, "wood", DARK, n=7, ends=False)
        p.push((2.96, 0, b - .02), yaw=90)
        curtain(p, .0, .42, .06, 2.15, s["curtain"] if i != 1 else tuple(int(c * .94) for c in s["curtain"]), 6, .05, seed=i * 2.0 + len(name))
        p.pop()


# --- 1: a shopkeeper and a clinic assistant; everything has its place ---

def one(m, p, out, za, zc):
    table(m, "table", (-3.0, 0, 1.1), (1.25, .75, .80), (184, 114, 58))
    chair(m, "chair_1", (-3.0, 0, 1.78), 182, (184, 114, 58))
    chair(m, "chair_2", (-3.0, 0, .42), 1, (184, 114, 58))
    m.info["points"]["table_top"] = [-3.0, .752, 1.1]
    vase(p, (-3.0, .752, 1.0), .05, .16, (255, 247, 232), 5)
    rug(p, (-.6, 0, .9), 1.1, 2.6, "rug2", 0)
    x = X0 + T
    # the accounts: desk, ledgers in a row, a lamp
    p.box((x + .30, .735, 3.0), (.56, .03, 1.15), "wood", (170, 100, 48), .005)
    p.box((x + .30, .37, 2.50), (.50, .70, .04), "wood", (170, 100, 48), .004)
    p.box((x + .30, .37, 3.40), (.50, .70, .34), "wood", (170, 100, 48), .006)
    for y in (.20, .42, .62):
        p.box((x + .555, y, 3.40), (.012, .18, .30), "wood", (180, 110, 54), .003)
        p.box((x + .570, y, 3.40), (.016, .014, .09), "metal", STEEL, .002)
    m.solid((x + .30, .37, 3.0), (.56, .75, 1.15), tag="desk")
    books(p, (x + .10, .75, 2.78), .52, .25, 90, "books2", .16)
    p.box((x + .34, .755, 3.12), (.22, .010, .31), "plain", (255, 247, 232), .001, yaw=6)
    p.box((x + .33, .762, 2.80), (.24, .022, .32), "plain", (32, 89, 146), .003, yaw=-4)
    p.lathe([(0, 0), (.07, 0), (.07, .012), (.012, .02), (.010, .26), (0, .26)], "metal", (210, 170, 79), at=(x + .16, .75, 3.42), n=14)
    p.lathe([(.035, .34), (.075, .22), (.078, .22), (.038, .345)], "glaze", (69, 139, 116), at=(x + .16, .75, 3.42), n=14)
    chair(m, "chair_3", (x + .86, 0, 3.02), -92, (139, 88, 53), "cloth", "slats", fabric=(93, 137, 177))
    calendar(p, (x + .012, 1.50, 3.25), 90, "sea")
    clock(p, (x + .012, 1.85, 2.55), .13, 90)
    armchair(m, "in_sofa", (-1.75, 0, zc - .42), 180, (106, 140, 171), (227, 219, 196), wide=1.35)
    picture(p, (.95, 1.55, zc - .01), .36, .28, "hills", 180, WOOD)
    hooks(p, (1.35, 1.62, zc - .001), 180)
    coat(p, (1.52, 1.65, zc - .06), (255, 247, 232), .92, .38, yaw=180)              # the clinic coat
    coat(p, (1.22, 1.65, zc - .06), (65, 92, 139), .82, .40, yaw=180, seed=1)
    shoes(p, (.95, 0, zc - .20), (95, 80, 75), 182); shoes(p, (1.25, 0, zc - .20), (255, 247, 232), 177, .24)
    p.box((0, .008, zc - .40), (.90, .014, .50), "weave", (127, 130, 128), .004)
    bookcase(m, p, (x, 0, -1.0), (.95, 1.10, .28), 90, (170, 100, 48))
    pot_plant(p, (x + .15, 1.07, -1.25), .07, .12, 10, .30, (255, 247, 232), n=8)
    picture(p, (x + .01, 1.62, -.75), .30, .30, "portrait", 90, WOOD)
    wardrobe(m, "wardrobe", (2.15, 0, zc - .30), (.80, 1.95, .52), (184, 114, 58), yaw=180)
    # outside: bicycle, square pots, a boot scraper
    bicycle(out, (2.6, 0, 4.36), (24, 97, 158))
    m.solid((2.6, .5, 4.36), (1.7, 1.0, .3), tag="bicycle")
    for x0 in (-.98, .98):
        out.box((x0, .17, 4.36), (.30, .36, .30), "concrete", (191, 179, 163), .012)
        out.ball((x0, .58, 4.36), (.21, .26, .21), "soil", (65, 106, 41), 10, 8)
        for i in range(26):
            a, h = i * 2.4, -.8 + 1.75 * i / 25
            r = math.sqrt(max(.02, 1 - h * h))
            d = np.array([r * math.cos(a), h, r * math.sin(a)])
            out.card((x0 + d[0] * .15, .58 + d[1] * .20, 4.36 + d[2] * .15), d + (0, .5, 0), .20, .20, "leaves", cell(1, 2), d, up=(-math.sin(a), 0, math.cos(a)))
        m.solid((x0, .4, 4.36), (.32, .8, .32), tag="pot")
    barrel(m, out, (4.35, 0, -4.14), .25, .80, (92, 116, 136))


# --- 2: a cook and two farm hands; loud, warm, always something on the stove ---

def two(m, p, out, za, zc):
    table(m, "table", (-3.0, 0, .95), (1.55, .74, .92), (200, 115, 46), cloth=(223, 126, 31))
    for i, (x, z, yaw, c) in enumerate([(-3.4, 1.72, 184, (68, 153, 149)), (-2.62, 1.76, 172, (212, 79, 30)), (-3.35, .20, -4, (229, 169, 32)), (-2.6, .16, 8, WOOD)], 1):
        chair(m, f"chair_{i}", (x, 0, z), yaw, c, "wood", "sticks" if i % 2 else "slats", paint=i < 4)
    m.info["points"]["table_top"] = [-3.0, .745, .95]
    p.lathe([(0, 0), (.07, 0), (.14, .06), (.15, .085), (.142, .085), (.07, .012), (0, .012)], "wood", (176, 94, 37), at=(-3.0, .747, .95), n=20)
    for k, (dx, dz) in enumerate(((.03, .03), (-.05, .02), (.01, -.05))):
        p.ball((-3.0 + dx, .80, .95 + dz), .034, "food", None, 7, 5, cell=cell(FOOD.index("tomato"), inset=.02))
    x = X0 + T
    rug(p, (-.75, 0, 2.3), 1.7, 1.15, "rug", -6)
    armchair(m, "in_sofa", (-3.55, 0, zc - .45), 176, (203, 81, 28), (73, 156, 149), wide=1.40)
    p.pillow((-3.05, .56, zc - .42), (.40, .36, .14), "cloth", (234, 165, 33), yaw=20, pitch=-14)
    armchair(m, "in_armchair", (-1.65, 0, zc - .48), 205, (94, 141, 122), (223, 126, 31))
    radio(p, (x + .20, .80, -1.05), 80, (203, 67, 28))
    p.push((x + .23, 0, -1.0), yaw=90)
    cupboard(p, -.55, .55, 0, (73, 156, 149), 2, 1, top=.76, d=.42)
    p.box((0, .785, 0), (1.16, .03, .46), "wood", WOOD, .005)
    p.pop()
    m.solid((x + .23, .40, -1.0), (.46, .80, 1.16), tag="sideboard")
    pot_plant(p, (x + .22, .80, -.62), .08, .14, 9, .42, (212, 79, 30), n=9)
    for i, (n, z, y, w) in enumerate((("sun", -1.25, 1.60, .34), ("bird", -.78, 1.68, .24), ("portrait", -.78, 1.36, .22), ("fruit", 2.9, 1.55, .36))):
        picture(p, (x + .01, y, z), w, w, n, 90, ((223, 154, 31), (68, 153, 149), DARK, WOOD)[i])
    # the big pots hang and stand by the stove
    for i, (px, r) in enumerate(((-4.05, .15), (-3.72, .11))):
        p.lathe([(0, 0), (r, 0), (r + .004, r * 1.1), (r + .010, r * 1.1), (r - .004, r * 1.1), (r - .004, .006), (0, .006)], "metal", (173, 164, 150) if i else (210, 97, 39), at=(px, .90, za + .28), n=14)
        for s in (-1, 1):
            p.tube([(px + s * r, .90 + r * .9, za + .25), (px + s * (r + .035), .90 + r * .92, za + .28), (px + s * r, .90 + r * .9, za + .31)], .006, "metal", STEEL, n=5)
    for i, z in enumerate((-.10, .12, .34)):
        q = (.10, .125, .09)[i]
        p.lathe([(0, 0), (q * .8, 0), (q, .035), (q - .004, .035), (q * .8, .004)], "iron", (66, 64, 82), at=(x + .02, 1.72, z), n=16, rot=turn(0, 0, -90))
        p.cyl((x + .035, 1.72 + q, z), (x + .035, 1.72 + q + .13, z), .008, "iron", (66, 64, 82), n=6)
    hooks(p, (1.3, 1.62, zc - .001), 180)
    coat(p, (1.47, 1.65, zc - .06), (223, 119, 31), .85, .42, yaw=180); coat(p, (1.15, 1.65, zc - .06), (120, 139, 92), .74, .40, yaw=180, seed=2)
    for i, (sx, c) in enumerate(((.85, (136, 80, 40)), (1.14, (112, 124, 82)), (1.44, (205, 45, 29)))):
        shoes(p, (sx, 0, zc - .19 - .03 * (i % 2)), c, 176 + 6 * i, .28 - .02 * i)
    p.box((0, .008, zc - .40), (.90, .014, .50), "weave", (195, 132, 59), .004)
    football(p, (2.45, .11, 3.55))
    poster(p, (3.9, 1.55, 1.302), .40, .40, "abstract", 0, -2)
    wardrobe(m, "wardrobe", (2.12, 0, zc - .30), (.78, 1.90, .52), (211, 110, 30), yaw=180, paint=True)
    # outside: bench, crates, window box full of flowers
    for k in range(3):
        out.box((2.6, .45, 4.20 + k * .12), (1.5, .042, .112), "wood", (198, 129, 66), None, vary=.05)
    for s in (-1, 1):
        out.box((2.6 + s * .58, .215, 4.32), (.07, .43, .32), "wood", (176, 108, 54), .006)
    m.solid((2.6, .23, 4.32), (1.5, .46, .36), tag="bench")
    out.box((-2.7, .74, 4.20), (1.35, .16, .17), "paint", (68, 153, 149), .006)
    flowers_in_box(out, -3.32, -2.08, .80, 4.20, cells=(4, 3, 2, 4))
    pot_plant(out, (-.98, 0, 4.32), .15, .26, 9, .62, (212, 79, 30), n=12); pot_plant(out, (.98, 0, 4.32), .12, .22, 4, .44, (223, 154, 31), n=11)
    crate(out, (-4.2, 0, -4.13), (.52, .27, .36), (204, 145, 80), 4); crate(out, (-4.18, .28, -4.13), (.52, .27, .36), (204, 145, 80), -3)
    m.solid((-4.2, .28, -4.13), (.54, .56, .40), tag="crates")


def football(p, at, r=.11):
    p.ball(at, r, "plain", (255, 247, 232), 14, 10)
    g = (1 + 5 ** .5) / 2
    for a in (-1, 1):
        for b in (-1, 1):
            for v in ((0, a, b * g), (a, b * g, 0), (b * g, 0, a)):
                n = np.array(v) / math.hypot(1, g)
                x = np.cross(n, (.3, .8, .52)); x /= np.linalg.norm(x); y = np.cross(n, x)
                ring = [n * math.cos(.33) + (x * math.cos(t) + y * math.sin(t)) * math.sin(.33) for t in np.linspace(0, 6.2832, 6)[:-1]]
                p.add([np.asarray(at) + n * (r + .001)] + [np.asarray(at) + q * (r + .0012) for q in ring], [n] + ring, [(0, 0)] * 6, [[0, i + 1, (i + 1) % 5 + 1] for i in range(5)], "plain", tint("plain", (75, 80, 95)))


def bicycle(p, at, colour):
    """Leans on the wall behind it, front wheel to the right."""
    p.push(at, pitch=-9)
    for x in (-.52, .52):
        t = np.linspace(0, 6.2832, 23)
        p.tube([(x + .335 * math.cos(q), .345 + .335 * math.sin(q), 0) for q in t], .017, "plain", (66, 64, 82), n=6, ends=False)
        p.tube([(x + .315 * math.cos(q), .345 + .315 * math.sin(q), 0) for q in t], .006, "chrome", n=4, ends=False)
        for k in range(12):
            a = k * .5236
            p.tube([(x, .345, .018 * (-1) ** k), (x + .31 * math.cos(a), .345 + .31 * math.sin(a), 0)], .0012, "chrome", n=3, ends=False)
        p.cyl((x, .345, -.045), (x, .345, .045), .016, "metal", STEEL, n=8)
        p.tube([(x + .365 * math.cos(q), .345 + .365 * math.sin(q), 0) for q in np.linspace(.5, 2.9, 9)], [.016] * 9, "metal", STEEL, n=4)
    c = ("gloss", colour)
    seat, crank, head, low = (-.20, .82, 0), (-.08, .30, 0), (.34, .86, 0), (.37, .74, 0)
    for a, b, r in ((seat, crank, .016), (head, (-.18, .74, 0), .015), (low, crank, .018), (crank, (-.52, .345, .04), .010), (crank, (-.52, .345, -.04), .010), ((-.18, .74, 0), (-.52, .345, .04), .008), ((-.18, .74, 0), (-.52, .345, -.04), .008), (head, low, .019)):
        p.cyl(a, b, r, *c, n=8)
    p.tube([low, (.42, .60, 0), (.52, .345, .04)], .011, *c, n=6); p.tube([low, (.42, .60, 0), (.52, .345, -.04)], .011, *c, n=6)
    p.tube([(-.20, .82, 0), (-.215, .92, 0)], .012, "chrome", n=6)
    p.pillow((-.22, .945, 0), (.27, .06, .15), "plain", (118, 67, 41), power=2.6, nu=12, nv=5)
    p.tube([(.34, .86, 0), (.32, .97, 0)], .013, "chrome", n=6)
    p.tube([(.18, .955, -.27), (.26, .98, -.24), (.33, .975, -.10), (.33, .975, .10), (.26, .98, .24), (.18, .955, .27)], .010, "chrome", n=6)
    for s in (-1, 1):
        p.cyl((.17, .953, s * .27), (.25, .979, s * .245), .015, "plain", (118, 67, 41), n=8)
        p.tube([(-.08, .30, s * .05), (-.08 + s * .10, .30 - s * .13, s * .06)], .007, "metal", STEEL, n=5)
        p.box((-.08 + s * .10, .30 - s * .13, s * .10), (.09, .018, .07), "plain", (66, 64, 82), .003)
    p.lathe([(.075, -.004), (.095, 0), (.075, .004)], "metal", (138, 130, 120), at=(-.08, .30, .045), n=18, rot=turn(0, 90))
    for y in (.315, .235):
        p.tube([(-.08, y + (.08 if y > .3 else -.02), .045), (-.52, .345 + (.035 if y > .3 else -.035), .045)], .004, "iron", (66, 64, 82), n=4)
    p.push((.62, .70, 0))
    basket(p, (.0, 0, 0), .15, .20)
    p.pop(); p.pop()


# --- 3: a retired woman and her son; quiet, dark timber, plants everywhere ---

def three(m, p, out, za, zc):
    x = X0 + T
    dark = (136, 88, 56)
    # low table and floor cushions on a woven mat, and an ordinary table for eating
    p.box((-1.35, .006, 2.75), (2.3, .012, 1.75), "weave", (217, 196, 130), .003)
    table(m, "table_low", (-1.35, 0, 2.75), (1.10, .34, .70), dark, leg=.07)
    for q, (cx, cz, c) in enumerate(((-2.18, 2.75, (154, 177, 147)), (-.52, 2.80, (195, 87, 52)), (-1.35, 3.42, (223, 212, 179)))):
        p.pillow((cx, .055, cz), (.48, .10, .48), "cloth", c, yaw=6 * q, power=6, nu=14, nv=5)
    m.info["points"]["table_top"] = [-3.1, .752, .55]
    teapot(p, (-1.45, .342, 2.75))
    for dx, dz in ((.18, .10), (.30, -.10)):
        p.lathe([(0, .008), (.022, .008), (.024, 0), (.030, .01), (.034, .045), (.031, .045), (.026, .014), (0, .012)], "glaze", (138, 166, 149), at=(-1.45 + dx, .342, 2.75 + dz), n=12)
    table(m, "table", (-3.1, 0, .55), (1.05, .75, .75), (166, 107, 61))
    chair(m, "chair_1", (-3.1, 0, 1.20), 183, (166, 107, 61)); chair(m, "chair_2", (-3.1, 0, -.10), 3, (166, 107, 61))
    chair(m, "chair_3", (-3.86, 0, .55), 92, (166, 107, 61))
    p.lathe([(0, 0), (.05, 0), (.105, .03), (.11, .036), (.05, .008), (0, .008)], "glaze", (116, 146, 153), at=(-3.1, .752, .55), n=18)
    for k, (dx, dz) in enumerate(((.03, .02), (-.035, .01), (.0, -.04))):
        p.ball((-3.1 + dx, .79, .55 + dz), .030, "food", (243, 141, 34), 9, 6, cell=cell(FOOD.index("potato"), inset=.02))
    # plant stand under the window, scrolls and a clock
    for i, y in enumerate((.35, .70)):
        p.box((x + .17 + .0, y, 2.6), (.28, .024, 1.15), "wood", dark, .004)
    for z in (2.08, 3.12):
        for dx in (.05, .29):
            p.box((x + dx, .36, z), (.030, .72, .030), "wood", dark, .003)
    m.solid((x + .17, .36, 2.6), (.30, .72, 1.15), tag="plants")
    pots = ((223, 215, 191), (138, 166, 149), (184, 88, 51), (116, 146, 153))
    for i in range(7):
        y, z = (.712, 2.16 + i * .29) if i < 4 else (.362, 2.24 + (i - 4) * .36)
        pot_plant(p, (x + .17, y, z), .055 + .012 * (i % 3), .10 + .02 * (i % 2), (6, 10, 12, 1, 6, 11, 10)[i], (.30, .24, .20, .34, .20, .16, .20)[i], pots[i % 4], n=7, mat="glaze")
    bookcase(m, p, (x, 0, -.62), (.90, .95, .28), 90, dark, rows=2)
    vase(p, (x + .15, .93, -.85), .055, .22, (116, 146, 153), 14)
    p.push((x + .008, 1.72, -.62), yaw=90)          # a long hanging picture
    p.box((0, 0, .003), (.36, .80, .004), "cloth", (217, 196, 148), 0)
    c = cell(0)
    p.grid(lambda u, v: ((u - .5) * .30, (v - .5) * .46, .008), 1, 1, "decor", uv=lambda u, v: c(.3 + u * .4, v))
    for y in (-.40, .40):
        p.cyl((-.20, y, .008), (.20, y, .008), .010, "wood", dark, n=8)
    p.pop()
    clock(p, (1.75, 1.95, zc - .012), .13, 180, dark)
    hooks(p, (1.45, 1.55, zc - .001), 180, colour=dark)
    coat(p, (1.62, 1.58, zc - .06), (135, 156, 170), .85, .40, yaw=180); coat(p, (1.32, 1.58, zc - .06), (182, 82, 66), .95, .36, yaw=180, seed=1)
    shoes(out, (.95, 0, -3.92), (104, 76, 62), 4, .27); shoes(out, (1.25, 0, -3.90), (184, 94, 81), -5, .23)      # left on the porch
    p.box((0, .008, za + .92), (.86, .014, .46), "weave", (160, 145, 109), .004)
    wardrobe(m, "wardrobe", (2.22, 0, zc - .30), (.78, 1.90, .52), dark, yaw=180)
    p.push((x + .16, .0, 3.62), yaw=90)     # walking stick and umbrella in a stand
    p.lathe([(0, 0), (.09, 0), (.10, .42), (.092, .42), (.084, .012), (0, .012)], "glaze", (116, 146, 153), n=16)
    p.tube([(.02, .02, 0), (.05, .78, .02), (.05, .84, .02), (.02, .875, .02), (-.03, .87, .02)], .011, "wood", dark, n=6)
    p.tube([(-.03, .02, 0), (-.05, .70, -.02), (-.055, .82, -.02)], [.02, .03, .008], "cloth", (94, 129, 141), n=7)
    p.pop()
    # porch: bench, pots in a row, a wind chime
    for k in range(3):
        out.box((-3.0, .42, -4.05 + k * .12), (1.5, .042, .112), "wood", (166, 107, 61), None, vary=.05)
    for s in (-1, 1):
        out.box((-3.0 + s * .58, .20, -3.93), (.07, .40, .30), "wood", dark, .006)
    m.solid((-3.0, .22, -3.93), (1.5, .44, .34), tag="bench")
    for i, (px, r, lf, t) in enumerate(((2.3, .13, 6, .46), (2.75, .10, 1, .52), (3.15, .15, 15, .44), (3.6, .11, 10, .34), (4.0, .13, 6, .40))):
        pot_plant(out, (px, 0, -3.95), r, r * 1.6, lf, t, pots[i % 4], n=10, mat="glaze")
    m.solid((3.15, .15, -3.95), (2.0, .32, .3), tag="pots")
    for i in range(5):
        a = i * 1.257
        out.cyl((-1.2 + .035 * math.cos(a), 1.98 - .03 * i, -4.10 + .035 * math.sin(a)), (-1.2 + .035 * math.cos(a), 2.22, -4.10 + .035 * math.sin(a)), .006, "metal", (212, 182, 107), n=6)
    out.lathe([(0, 0), (.055, 0), (.055, .012), (0, .012)], "wood", dark, at=(-1.2, 2.23, -4.10), n=12)


def teapot(p, at):
    c = (116, 146, 153)
    p.lathe([(0, 0), (.045, 0), (.075, .03), (.080, .055), (.066, .088), (.040, .100), (.036, .104), (.012, .110), (.012, .118), (.016, .125), (0, .132)], "glaze", c, at=at, n=20)
    x, y, z = at
    p.tube([(x + .070, y + .045, z), (x + .105, y + .065, z), (x + .125, y + .100, z)], [.016, .011, .008], "glaze", c, n=8)
    p.tube([(x + .055 * math.cos(q), y + .098 + .085 * math.sin(q), z) for q in np.linspace(.35, 2.8, 9)], .0055, "weave", (184, 127, 55), n=6)


# --- 4: a farm hand and a clinic assistant; half workshop, always mending something ---

def four(m, p, out, za, zc):
    x = X0 + T
    table(m, "table", (-3.05, 0, .55), (1.30, .75, .80), (191, 123, 62), drawer=True)
    for i, (cx, cz, yaw, c, pt) in enumerate([(-3.4, 1.22, 176, (142, 176, 115), True), (-2.7, 1.25, 186, WOOD, False), (-3.05, -.12, 0, WOOD, False)], 1):
        chair(m, f"chair_{i}", (cx, 0, cz), yaw, c, "wood", "slats", paint=pt)
    m.info["points"]["table_top"] = [-3.05, .752, .55]
    vase(p, (-3.3, .752, .5), .045, .15, (197, 77, 39), 4)
    # workbench with vice, tools on a board, a half mended chair leg
    bx = x + .30
    p.box((bx, .86, 2.75), (.58, .06, 1.55), "wood", (184, 121, 61), .008)
    for z in (2.08, 3.42):
        for dx in (-.22, .22):
            p.box((bx + dx, .42, z), (.08, .83, .08), "wood", (171, 109, 54), .006)
    p.box((bx, .22, 2.75), (.50, .03, 1.30), "wood", (171, 109, 54), .004)
    m.solid((bx, .45, 2.75), (.58, .90, 1.55), tag="bench")
    p.box((bx + .20, .95, 2.25), (.12, .11, .13), "iron", (100, 127, 143), .01); p.box((bx + .33, .95, 2.25), (.05, .11, .13), "iron", (100, 127, 143), .008)
    p.cyl((bx + .30, .94, 2.25), (bx + .44, .94, 2.25), .012, "metal", STEEL, n=8); p.cyl((bx + .42, .87, 2.25), (bx + .42, 1.01, 2.25), .006, "metal", STEEL, n=6)
    p.box((x + .012, 1.50, 2.75), (.020, .62, 1.05), "wood", (210, 164, 97), .004)
    tools(p, x + .026, 2.75)
    p.tube([(bx - .05, .905, 2.62), (bx + .02, .91, 2.95), (bx + .06, .905, 3.22)], [.018, .024, .016], "wood", (203, 134, 69), n=8)
    for i in range(16):
        q = p.rng.random(3)
        p.box((bx - .2 + .4 * q[0], .893, 2.45 + .85 * q[1]), (.022, .003, .010), "wood", (223, 168, 97), 0, yaw=q[2] * 180)
    crate(p, (bx, .235, 2.45), (.44, .22, .34), (184, 127, 75), 3)
    p.lathe([(0, 0), (.06, 0), (.06, .11), (.055, .115), (0, .115)], "iron", (184, 44, 26), at=(bx, .235, 3.05), n=14)
    # a sofa with a blanket, medical books, a stove-side log basket
    armchair(m, "in_sofa", (-1.35, 0, zc - .45), 180, (171, 157, 119), (197, 77, 39), wide=1.35)
    cloth_over(p, (-1.75, .62, zc - .28), .5, .30, .30, (142, 176, 115))
    rug(p, (-1.35, 0, 2.55), 1.75, 1.10, "rug2", 4)
    p.box((-.2, .20, 2.35), (.42, .36, .42), "wood", (184, 121, 61), .01)
    m.solid((-.2, .20, 2.35), (.42, .40, .42), tag="box")
    p.box((-.2, .40, 2.35), (.20, .035, .26), "plain", (255, 247, 232), .003, yaw=14); p.box((-.2, .432, 2.35), (.19, .028, .25), "plain", (58, 156, 149), .003, yaw=-6)
    bookcase(m, p, (x, 0, -.70), (.92, 1.12, .28), 90, (184, 121, 61))
    pot_plant(p, (x + .15, 1.09, -.95), .07, .12, 12, .22, (197, 77, 39), n=9)
    picture(p, (x + .01, 1.60, -.45), .28, .28, "bird", 90, WOOD); poster(p, (x + .01, 1.58, -.98), .24, .32, "notice", 90, 2)
    calendar(p, (1.25, 1.55, zc - .012), 180, "hills")
    hooks(p, (1.80, 1.58, zc - .001), 180)
    coat(p, (1.97, 1.61, zc - .06), (146, 156, 80), .86, .42, yaw=180); coat(p, (1.65, 1.61, zc - .06), (255, 247, 232), .92, .38, yaw=180, seed=1)
    wardrobe(m, "wardrobe", (2.55, 0, zc - .30), (.62, 1.86, .50), (210, 155, 91), yaw=180)
    p.box((0, .008, za + .92), (.86, .014, .46), "weave", (166, 131, 79), .004)
    # porch: boots, hoe and spade, logs, sacks
    boots(out, (1.95, 0, -3.92), (75, 114, 88), 8); boots(out, (2.30, 0, -3.95), (160, 99, 48), -6)
    for i, (px, c) in enumerate(((3.0, (204, 148, 83)), (3.18, (184, 121, 61)))):
        out.tube([(px, .10, -4.02), (px + .03, 1.45, -3.74)], .015, "wood", c, n=7)
        if i:
            out.box((px - .002, .16, -4.03), (.17, .26, .008), "iron", (127, 119, 109), .002, pitch=11)
        else:
            out.box((px, .10, -4.08), (.16, .012, .12), "iron", (127, 119, 109), .002)
    logs(out, -4.3, -.0, -3.88, 7, 4)
    m.solid((-3.65, .32, -3.86), (1.35, .66, .34), tag="logs")
    pot_plant(out, (-1.15, 0, -3.95), .14, .24, 11, .36, n=11); pot_plant(out, (1.28, 0, -3.95), .12, .22, 15, .44, (197, 77, 39), n=10)
    # a patch on the roof where newer tiles went in
    k = math.tan(math.radians(25))
    n = np.array([0, 1, k]) / math.hypot(1, k)
    f = lambda u, v: np.array([1.2 + 1.5 * u, H - .02 + (4.5 - (3.5 - 1.3 * v)) * k + .11, (3.5 - 1.3 * v)])
    out.grid(f, 3, 3, "roof", (184, 84, 41), uv=lambda u, v: (u * .62 + .1, v * .6 + .2), flip=False)


def tools(p, x, z):
    """Hammer, saw, pliers, chisels and a square, hung on a board that faces +X."""
    w = lambda y, dz: (x + .012, y, z + dz)
    p.cyl(w(1.36, -.38), w(1.62, -.38), .011, "wood", WOOD, n=6); p.box(w(1.64, -.38), (.022, .028, .10), "iron", (104, 99, 93), .003)
    p.add([(x + .006, 1.70, z - .24), (x + .006, 1.70, z + .16), (x + .006, 1.645, z + .16), (x + .006, 1.59, z - .24)], [(1, 0, 0)] * 4, [(0, 0), (1, 0), (1, .1), (0, .2)], [[0, 1, 2, 3]], "metal", tint("metal", STEEL))
    p.box((x + .012, 1.645, z - .30), (.022, .13, .11), "wood", DARK, .008)
    for i, dz in enumerate((-.20, -.13, -.06)):
        p.cyl(w(1.40, dz), w(1.48, dz), .012, "wood", (217, 148, 58), n=6); p.box(w(1.345, dz), (.004, .10, .012 + .006 * i), "metal", STEEL, .001)
    for s in (-1, 1):
        p.tube([w(1.30, .10 + s * .035), w(1.40, .10 + s * .022), w(1.44, .10), w(1.49, .10 + s * -.008)], [.009, .008, .008, .005], "gloss", (195, 44, 27), n=6)
    p.box(w(1.46, .30), (.006, .30, .035), "metal", STEEL, .001); p.box(w(1.325, .38), (.014, .035, .19), "wood", DARK, .003)


def boots(p, at, colour, yaw):
    p.push(at, yaw=yaw)
    for s in (-1, 1):
        p.push((s * .065, 0, 0), yaw=s * 4)
        p.pillow((0, .045, .045), (.095, .09, .28), "gloss", colour, power=3, nu=12, nv=5)
        p.lathe([(.048, .05), (.050, .16), (.056, .30), (.060, .34), (.054, .34), (.044, .16)], "gloss", colour, n=12, squash=np.array([1, 1, 1.15]))
        p.box((0, .008, .045), (.10, .018, .29), "plain", (88, 78, 67), .004)
        p.pop()
    p.pop()
