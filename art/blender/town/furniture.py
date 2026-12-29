"""Things that stand in rooms. Each function draws into parts of a model, at a place and turn."""
import math
import numpy as np
from atlases import DECOR
from kit import cell, tint, turn

WOOD = (176, 132, 90)
DARK = (104, 72, 50)
STEEL = (196, 196, 192)
BLACK = (34, 33, 33)
WHITE = (232, 229, 220)


def picture(p, at, w, h, name, yaw=0.0, frame=DARK, deep=0.022, tilt=0.0):
    """A framed picture. It faces +Z before turning."""
    p.push(at, yaw=yaw, roll=tilt)
    c, t = cell(DECOR.index(name)), 0.024
    p.add([(-w / 2, -h / 2, .006), (w / 2, -h / 2, .006), (w / 2, h / 2, .006), (-w / 2, h / 2, .006)], [(0, 0, 1)] * 4, [c(0, 0), c(1, 0), c(1, 1), c(0, 1)], [[0, 1, 2, 3]], "decor")
    for s in (-1, 1):
        p.box((0, s * (h / 2 + t / 2 - .003), deep / 2), (w + 2 * t, t, deep), "wood", frame, 0.003)
        p.box((s * (w / 2 + t / 2 - .003), 0, deep / 2), (t, h, deep), "wood", frame, 0.003)
    p.pop()


def poster(p, at, w, h, name, yaw=0.0, roll=0.0):
    p.push(at, yaw=yaw, roll=roll)
    c = cell(DECOR.index(name))
    p.grid(lambda u, v: ((u - .5) * w, (v - .5) * h, .004 + .006 * (2 * u - 1) ** 2 * v), 4, 2, "decor", uv=lambda u, v: c(u, v))
    p.pop()


def stove(m, x, z, name="stove", colour=WHITE, w=0.6, top=0.9, worn=True, y=0.0):
    """A gas cooker that faces +Z. Knobs and flames are their own parts, numbered left to right, back row first."""
    d = 0.60
    s = m.part(name, (x, y, z))
    s.push((x, y, z))
    s.box((0, top / 2 + .03, -.005), (w, top - .10, d - .03), "glaze", colour, .008, skip=("-y",))
    s.box((0, .035, -.02), (w - .05, .07, d - .10), "plain", BLACK, .004)
    f = d / 2
    # oven door, window, handle, drawer
    s.box((0, .46, f - .006), (w - .03, .46, .035), "glaze", colour, .008)
    s.box((0, .47, f + .012), (w - .19, .24, .006), "gloss", (22, 22, 24), .003)
    s.box((0, .145, f - .008), (w - .03, .13, .032), "glaze", colour, .008)
    for yy in (.655, .185):
        s.cyl((-w * .36, yy, f + .045), (w * .36, yy, f + .045), .009, "chrome", n=10)
        for sx in (-1, 1):
            s.cyl((sx * w * .33, yy, f), (sx * w * .33, yy, f + .045), .007, "chrome", n=8)
    # control strip
    s.box((0, top - .115, f - .004), (w, .11, .045), "metal", STEEL, .006)
    # hob tray with a raised lip, and the splash plate behind it
    s.box((0, top - .024, 0), (w + .004, .032, d), "glaze", colour, .010)
    s.box((0, top - .012, 0), (w - .07, .012, d - .09), "gloss", (40, 40, 42), .004)
    s.box((0, top + .06, -f + .016), (w, .15, .022), "glaze", colour, .008)
    pts = m.info.setdefault("points", {})
    spots = [(-.145, -.13), (.145, -.13), (-.145, .135), (.145, .135)]
    for i, (bx, bz) in enumerate(spots, 1):
        r = (.042, .034, .050, .034)[i - 1]
        s.push((bx, top - .006, bz))
        s.lathe([(0, .0), (r + .022, .0), (r + .018, .006), (r + .004, .008), (r + .002, .018), (r - .004, .020), (0, .020)], "metal", (120, 116, 110), n=20)
        s.lathe([(0, .020), (r - .002, .020), (r, .024), (r - .006, .029), (0, .030)], "iron", BLACK, n=20)
        s.pop()
        fl = m.part(f"{name}_flame_{i}", (x + bx, y + top + .012, z + bz))
        fl.push((x + bx, y + top + .012, z + bz))
        for k in range(14):
            a = k / 14 * 2 * math.pi
            o, t = np.array([math.cos(a), 0, math.sin(a)]), np.array([-math.sin(a), 0, math.cos(a)])
            b, tip = o * r, o * (r + .022) + np.array([0, .021, 0])
            for q in (t * .006, np.array([0, .005, 0]) + o * -.003):
                fl.add([b - q, b + q, o * (r + .012) + q * 1.1 + (0, .010, 0), tip, o * (r + .012) - q * 1.1 + (0, .010, 0)], [(0, 1, 0)] * 5, [(0, 0)] * 5, [[0, 1, 2, 3, 4]], "flame",
                       np.array([(.25, .45, 1), (.25, .45, 1), (.5, .7, 1), (.9, .55, .3), (.5, .7, 1)]))
        fl.pop()
        pts[f"{name}_burner_{i}"] = [x + bx, y + top + .042, z + bz]
        kx = (-.21, -.075, .075, .21)[i - 1] * w / .6
        kn = m.part(f"{name}_knob_{i}", (x + kx, y + top - .115, z + f + .019))
        kn.push((x + kx, y + top - .115, z + f + .019), pitch=90)
        kn.lathe([(0, 0), (.022, 0), (.022, .004), (.0185, .006), (.017, .022), (.015, .025), (0, .025)], "plain", (44, 42, 42), n=16)
        kn.box((0, .029, 0), (.008, .010, .036), "plain", (44, 42, 42), .002)
        kn.box((0, .0345, -.012), (.003, .002, .010), "plain", (230, 226, 214), 0)
        kn.pop()
    # cast iron grates over each pair, front to back
    for gx in (-.145, .145):
        s.push((gx, top + .034, 0))
        for zz in (-.245, .245):
            s.box((0, 0, zz), (.255, .010, .010), "iron", BLACK, .002)
        for xx in (-.123, .123):
            s.box((xx, 0, 0), (.010, .010, .49), "iron", BLACK, .002)
            for zz in (-.24, .24):
                s.box((xx, -.018, zz), (.010, .034, .010), "iron", BLACK, .002)
        s.box((0, 0, 0), (.255, .010, .010), "iron", BLACK, .002)
        for bz in (-.13, .135):
            for k in range(4):
                a = math.radians(45 + 90 * k)
                s.box((math.cos(a) * .072, .003, bz + math.sin(a) * .072), (.075, .009, .008), "iron", BLACK, .002, yaw=-math.degrees(a))
        s.pop()
    s.pop()
    m.solid((x, y + top / 2, z), (w, top, d), tag=name)
    pts[f"{name}_front"] = [x, y, z + .75]
    pts.setdefault("oven", [x, y + .45, z + .3])


def cupboard(p, x0, x1, z, colour, doors=2, drawers=0, top=0.86, d=0.56, knob="metal", y=0.0, wood="paint", gap_floor=0.09, depth_sign=1):
    """Base cupboard, z is the middle of its depth. It faces +Z, or -Z when depth_sign is -1."""
    if depth_sign < 0:
        p.push(((x0 + x1) / 2, 0, z), yaw=180)
        cupboard(p, -(x1 - x0) / 2, (x1 - x0) / 2, 0, colour, doors, drawers, top, d, knob, y, wood, gap_floor)
        p.pop()
        return
    w, f = x1 - x0, z + d / 2
    p.box(((x0 + x1) / 2, y + gap_floor + (top - gap_floor) / 2, z - .012), (w, top - gap_floor, d - .025), wood, colour, .003, skip=("+y",))
    p.box(((x0 + x1) / 2, y + gap_floor / 2, z - .04), (w - .01, gap_floor, d - .09), "wood", DARK, .002, skip=("-y",))
    n = max(doors, drawers)
    cw = w / n
    for i in range(n):
        cx = x0 + cw * (i + .5)
        split = top - .17 if (drawers and doors) else top
        rows = []
        if drawers and doors:
            rows = [(gap_floor + .012, split - .008, True), (split + .008, top - .014, False)]
        elif drawers:
            h = (top - gap_floor - .02) / 3
            rows = [(gap_floor + .012 + h * k, gap_floor + h * (k + 1), False) for k in range(3)]
        else:
            rows = [(gap_floor + .012, top - .014, True)]
        for a, b, door in rows:
            h, yy = b - a, y + (a + b) / 2
            tilt = (p.rng.random() - .5) * .5
            p.push((cx, yy, f), roll=tilt)
            p.box((0, 0, -.002), (cw - .012, h, .018), wood, colour, .004, vary=.03)
            if door:        # raised frame
                for sx in (-1, 1):
                    p.box((sx * (cw / 2 - .034), 0, .010), (.052, h - .006, .010), wood, colour, .003, vary=.03)
                for sy in (-1, 1):
                    p.box((0, sy * (h / 2 - .031), .010), (cw - .12, .052, .010), wood, colour, .003, vary=.03)
            kx = (cw / 2 - .035) * (1 if i % 2 == 0 else -1) if door else 0
            ky = h / 2 - .08 if door else 0
            if knob == "bar":
                p.tube([(kx - .045 * (not door), ky - .045 * door, .012), (kx - .045 * (not door), ky - .045 * door, .036), (kx + .045 * (not door), ky + .045 * door, .036), (kx + .045 * (not door), ky + .045 * door, .012)], .0045, "chrome", n=6)
            else:
                p.push((kx, ky, .010), pitch=90)
                p.lathe([(.006, 0), (.006, .012), (.014, .018), (.012, .027), (0, .029)], knob, STEEL if knob == "metal" else (214, 196, 160), n=8, crease=80)
                p.pop()
            p.pop()


def worktop(p, x0, x1, z0, z1, mat="wood", colour=(150, 108, 72), top=0.90, thick=.038, hole=None):
    """Slab from x0 to x1 and z0 (back) to z1 (front), with an optional opening for a sink."""
    y = top - thick / 2
    bits = [(x0, x1, z0, z1)] if hole is None else [(x0, hole[0], z0, z1), (hole[1], x1, z0, z1), (hole[0], hole[1], z0, hole[2]), (hole[0], hole[1], hole[3], z1)]
    for a, b, c, d in bits:
        if b - a > .004 and d - c > .004:
            p.box(((a + b) / 2, y, (c + d) / 2), (b - a, thick, d - c), mat, colour, .006 if hole is None else .003, vary=.0)


def sink(m, x, z, name="tap", top=0.90, w=0.52, d=0.38, kind="steel", y=0.0, neck=.24):
    """Bowl, tap and turning handle. The bowl is open; the counter must leave a hole."""
    s = m.part(name, (x, y, z))
    mat, col = ("metal", STEEL) if kind == "steel" else ("glaze", (236, 232, 222))
    h, t = (.17, .006) if kind == "steel" else (.21, .022)
    s.push((x, y + top, z + .02))
    lip = .004
    for sx in (-1, 1):
        s.box((sx * (w / 2 - t / 2), -h / 2 + lip, 0), (t, h, d), mat, col, t * .4)
        s.box((0, -h / 2 + lip, sx * (d / 2 - t / 2)), (w - 2 * t, h, t), mat, col, t * .3)
    if kind == "steel":     # the pressed rim
        for sx in (-1, 1):
            s.box((sx * (w / 2 + .008), .003, 0), (.030, .006, d + .046), mat, col, .002)
            s.box((0, .003, sx * (d / 2 + .008)), (w, .006, .030), mat, col, .002)
    s.box((0, -h + lip + t / 2, 0), (w - .002, max(t, .008), d - .002), mat, col, .002)
    s.lathe([(0, .0), (.022, .0), (.036, .003), (.040, .001)], "chrome", at=(0, -h + lip + max(t, .008) - .001, 0), n=18)
    s.lathe([(0, .0015), (.020, .0015)], "plain", BLACK, at=(0, -h + lip + max(t, .008), 0), n=12)
    # tap
    b = -d / 2 - .045
    s.lathe([(.026, 0), (.026, .006), (.017, .012), (.015, .05), (.012, .055)], "chrome", at=(0, .0, b), n=16)
    a = np.linspace(0, math.pi, 9)
    arc = [(0, neck + .075 * math.sin(q), b + .075 - .075 * math.cos(q)) for q in a]
    s.tube([(0, .05, b), (0, neck * .6, b)] + arc + [(0, neck - .035, b + .15)], .0105, "chrome", n=10)
    s.pop()
    top_y = y + top
    hd = m.part(f"{name}_handle", (x, top_y + .068, z + .02 + b), name)
    hd.push((x, top_y + .068, z + .02 + b))
    hd.lathe([(0, .0), (.0155, .0), (.0155, .016), (.011, .022), (0, .022)], "chrome", at=(.0, -.008, 0), n=14)
    hd.box((.042, .006, 0), (.066, .008, .013), "chrome", None, .003, roll=14)
    hd.pop()
    st = m.part(f"{name}_stream", (x, top_y + neck - .035, z + .02 + b + .15), name)
    st.tube([(x, top_y + neck - .035, z + .02 + b + .15), (x, top_y + .1, z + .02 + b + .152), (x, top_y - h + .015, z + .02 + b + .152)], [.0055, .0045, .004], "water", n=6, ends=False)
    m.info.setdefault("hidden", []).append(f"{name}_stream")
    m.info.setdefault("points", {})[f"{name}_spout"] = [x, top_y + neck - .035, z + .02 + b + .15]
    m.info["points"][f"{name}_front"] = [x, y, z + .75]
    m.info["points"][f"{name}_basin"] = [x, top_y - h + .015, z + .02]


def shelf(p, at, w, d=.22, colour=WOOD, brackets=True, yaw=0.0, thick=.024):
    """A wall shelf; `at` is the middle of its top at the wall. It sticks out to +Z."""
    p.push(at, yaw=yaw)
    p.box((0, -thick / 2, d / 2), (w, thick, d), "wood", colour, .004)
    if brackets:
        for sx in (-1, 1):
            q = sx * (w / 2 - min(.12, w * .2))
            p.box((q, -thick - .075, .006), (.022, .15, .010), "iron", BLACK, .002)
            p.box((q, -thick - .004, d * .42), (.022, .007, d * .8), "iron", BLACK, .002)
            p.tube([(q, -thick - .13, .010), (q, -thick - .07, d * .28), (q, -thick - .006, d * .7)], .005, "iron", BLACK, n=6)
    p.pop()


def table(m, name, at, s, colour=WOOD, yaw=0.0, leg=.055, mat="wood", drawer=False, cloth=None, solid=True):
    """`s` = width, height, depth."""
    w, h, d = s
    p = m.part(name, at)
    p.push(at, yaw=yaw)
    boards = max(3, round(d / .16))
    for i in range(boards):
        bd = d / boards
        p.box(((p.rng.random() - .5) * .002, h - .015, -d / 2 + bd * (i + .5)), (w, .030 + .001 * p.rng.random(), bd - .0006), mat, colour, .0025, vary=.07)
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.push((sx * (w / 2 - leg * .9), 0, sz * (d / 2 - leg * .9)))
            q = leg / 2
            for (ya, yb, k) in ((0, h * .55, .78), (h * .55, h - .028, 1.0)):
                p.box((0, (ya + yb) / 2, 0), (leg * k, yb - ya, leg * k), mat, colour, .005, vary=.03)
            p.pop()
        p.box((sx * (w / 2 - leg * .9), h - .075, 0), (.020, .09, d - leg * 2.6), mat, colour, .003)
        p.box((0, h - .075, sx * (d / 2 - leg * .9)), (w - leg * 2.6, .09, .020), mat, colour, .003)
    if drawer:
        p.box((0, h - .072, d / 2 - leg * .9 + .014), (w * .34, .072, .014), mat, colour, .004)
        p.push((0, h - .072, d / 2 - leg * .9 + .02), pitch=90)
        p.lathe([(0, 0), (.006, 0), (.006, .012), (.013, .018), (.012, .026), (0, .028)], "metal", (190, 170, 120), n=10)
        p.pop()
    if cloth:
        cloth_over(p, (0, h + .001, 0), w * .62, d + .02, .17, cloth)
    p.pop()
    if solid:
        m.solid((at[0], at[1] + h / 2, at[2]), (w, h, d), yaw=yaw, tag=name)


def cloth_over(p, at, w, d, drop, colour, mat="cloth", uv=None):
    """A cloth laid across a table, hanging over the two long sides."""
    L = d + 2 * drop

    def fn(u, v):
        s = v * L
        x = (u - .5) * w
        if s < drop:
            y, z = -(drop - s), -d / 2 - .006 - .018 * (1 - s / drop) * (1 + math.sin(u * 19))
        elif s > L - drop:
            y, z = -(s - L + drop), d / 2 + .006 + .018 * ((s - L + drop) / drop) * (1 + math.sin(u * 17 + 2))
        else:
            y, z = .003 + .0012 * math.sin(u * 7 + s * 9), s - drop - d / 2
        return np.array([x + .004 * math.sin(s * 14), y, z]) + at
    p.grid(fn, 16, 12, mat, colour, uv=uv, flip=True, two=False)


def chair(m, name, at, yaw=0.0, colour=WOOD, seat="wood", back="slats", h=.45, solid=True, paint=False, fabric=(120, 130, 120)):
    """A plain kitchen chair, facing +Z."""
    w, d, mat = .42, .41, "paint" if paint else "wood"
    p = m.part(name, at)
    p.push(at, yaw=yaw)
    lean = 9
    for sx in (-1, 1):
        x = sx * (w / 2 - .022)
        p.tube([(x, 0, d / 2 - .01), (x, h * .5, d / 2 - .024), (x, h - .02, d / 2 - .03)], [.014, .017, .019], mat, colour, n=6)
        p.tube([(x * 1.02, 0, -d / 2 - .03), (x, h * .5, -d / 2 + .012), (x, h, -d / 2 + .02), (x * .98, h + .25, -d / 2 - .012), (x * .96, h + .46, -d / 2 - .062)], [.014, .017, .018, .016, .012], mat, colour, n=6)
        p.cyl((x, h * .42, d / 2 - .02), (x, h * .38, -d / 2 + .01), .009, mat, colour, n=6)
    p.cyl((-w / 2 + .02, h * .28, d / 2 - .018), (w / 2 - .02, h * .28, d / 2 - .018), .009, mat, colour, n=6)
    for z in (d / 2 - .032, -d / 2 + .022):
        p.box((0, h - .045, z), (w - .06, .05, .018), mat, colour, .003)
    for sx in (-1, 1):
        p.box((sx * (w / 2 - .024), h - .045, 0), (.018, .05, d - .07), mat, colour, .003)
    if seat == "wood":
        p.pillow((0, h - .008, .0), (w + .01, .028, d + .01), mat, colour, power=7, nu=16, nv=4, sag=.008, uv=lambda u, v: (.2 + .4 * math.cos(u * 6.28) * math.sin(v * 3.14) * .5, .3 + .4 * math.sin(u * 6.28) * math.sin(v * 3.14) * .5))
    else:
        p.pillow((0, h - .004, .0), (w - .01, .03 if seat == "weave" else .055, d - .01), seat, None if seat == "weave" else fabric, power=6, nu=16, nv=5, sag=.012)
    if back == "slats":
        for k, yy in enumerate((.20, .31, .42)):
            z = -d / 2 - .002 - .20 * (yy - .12)
            p.grid(lambda u, v: ((u - .5) * (w - .05), h + yy + (v - .5) * (.055 + .012 * math.sin(u * 3.14)), z - .028 * math.sin(u * 3.14) + .008), 5, 1, mat, colour)
            p.grid(lambda u, v: ((u - .5) * (w - .05), h + yy + (v - .5) * (.055 + .012 * math.sin(u * 3.14)), z - .028 * math.sin(u * 3.14) - .006), 5, 1, mat, colour, flip=True)
            for s in (-1, 1):
                p.grid(lambda u, v: ((u - .5) * (w - .05), h + yy + s * .5 * (.055 + .012 * math.sin(u * 3.14)), z - .028 * math.sin(u * 3.14) - .006 + .014 * v), 5, 1, mat, colour, flip=s > 0)
    else:
        p.box((0, h + .42, -d / 2 - .055), (w - .05, .07, .020), mat, colour, .007, pitch=-12)
        for k in range(5):
            x = (k - 2) * .066
            p.cyl((x, h - .01, -d / 2 + .02), (x, h + .40, -d / 2 - .050), .0075, mat, colour, n=6)
    p.pop()
    if solid:
        m.solid((at[0], at[1] + h / 2, at[2]), (w, h, d), yaw=yaw, tag=name)


def stool(p, at, h=.45, r=.16, colour=WOOD, yaw=0.0, mat="wood"):
    p.push(at, yaw=yaw)
    p.lathe([(0, h - .03), (r - .008, h - .03), (r, h - .022), (r, h - .008), (r - .010, h), (r * .5, h - .003), (0, h - .004)], mat, colour, n=20, crease=60)
    for k in range(4):
        a = math.radians(45 + 90 * k)
        c, s = math.cos(a), math.sin(a)
        p.cyl((c * r * 1.05, 0, s * r * 1.05), (c * r * .66, h - .028, s * r * .66), .012, mat, colour, n=8, r2=.015)
    for k in range(4):
        a, b = math.radians(45 + 90 * k), math.radians(135 + 90 * k)
        yy = h * (.32 if k % 2 else .42)
        g = r * (1.05 - .39 * yy / h)
        p.cyl((math.cos(a) * g, yy, math.sin(a) * g), (math.cos(b) * g, yy, math.sin(b) * g), .008, mat, colour, n=6)
    p.pop()


def bed(m, name, at, w=.95, yaw=0.0, colour=WOOD, cover=(120, 140, 150), sheet=(226, 220, 206), pattern=None, L=2.02, h=.46, messy=0.0, metal=False, pillows=1, solid=True, extra=None):
    """Lengthways along X, head towards +X before turning."""
    p = m.part(name, at)
    p.push(at, yaw=yaw)
    mat = "iron" if metal else "wood"
    for sx, top in ((1, .92), (-1, .58)):
        x = sx * (L / 2 - .025)
        if metal:
            for sz in (-1, 1):
                p.cyl((x, 0, sz * (w / 2 - .02)), (x, top, sz * (w / 2 - .02)), .016, mat, colour, n=8, ends=False)
                p.ball((x, top + .018, sz * (w / 2 - .02)), .023, "metal", (196, 168, 104), 8, 5)
            for yy in (top - .06, h - .16):
                p.cyl((x, yy, -w / 2 + .02), (x, yy, w / 2 - .02), .010, mat, colour, n=8)
            for k in range(1, 6):
                z = -w / 2 + w * k / 6
                p.cyl((x, h - .16, z), (x, top - .06, z), .006, mat, colour, n=5, ends=False)
        else:
            for sz in (-1, 1):
                p.box((x, top / 2, sz * (w / 2 - .028)), (.055, top, .055), mat, colour, .006)
            k = 4 if sx > 0 else 2
            for i in range(k):
                yy = h - .10 + (top - h + .06) * (i + .5) / k
                p.box((x, yy, 0), (.022, (top - h + .06) / k - .006, w - .10), mat, colour, .004, vary=.08)
    for sz in (-1, 1):
        p.box((0, h - .17, sz * (w / 2 - .02)), (L - .10, .13, .024), mat, colour, .004)
    for i in range(5):
        p.box((-L / 2 + .25 + i * (L - .5) / 4, h - .20, 0), (.08, .02, w - .06), "wood", WOOD, .003)
    p.pillow((0, h - .055, 0), (L - .11, .19, w - .04), "cloth", sheet, power=7, nu=20, nv=5)
    for i in range(pillows):
        z = 0 if pillows == 1 else (i - .5) * w * .48
        p.pillow((L / 2 - .30, h + .085, z), (.38, .13, w * (.62 if pillows == 1 else .46)), "cloth", (236, 232, 222), yaw=4 + 5 * i, power=2.7, nu=16, nv=6, sag=.03)
    # blanket with folds, turned back near the pillow and hanging over the sides
    c = cell(DECOR.index(pattern)) if pattern else None
    drop, a, b = .26, -L / 2 + .06, L / 2 - .60 - messy * .25

    def fn(u, v):
        s = (v - .5) * (w + 2 * drop)
        side = max(abs(s) - w / 2 + .01, 0)
        x = a + (b - a) * u + messy * .16 * math.sin(v * 5 + 1) * u
        fold = .006 * math.sin(x * 9 + s * 5) + .005 * math.sin(s * 17 + x * 4) + messy * .022 * max(0, math.sin(x * 7 + s * 6 + math.sin(s * 9)))
        y = h + .052 + fold + .012 * math.exp(-((u - 1) / .05) ** 2)
        z = s
        if side > 0:
            r = min(side / .05, 1)
            y = h + .052 - side - .012 * r + fold * (1 - r)
            z = math.copysign(w / 2 + .018 * r + .016 * math.sin(x * 13 + s) * min(side / .15, 1), s)
        if u < .001:
            y -= .02
        return np.array([x, y, z])
    p.grid(fn, 18, 16, "decor" if c else "cloth", None if c else cover, uv=(lambda u, v: c(u * .98, v)) if c else None, flip=True)
    if not messy:       # the turned-back sheet
        p.grid(lambda u, v: fn(1.0, v) + np.array([.17 * u - .10, .010 + .008 * math.sin(u * 3.14), 0]), 3, 16, "cloth", sheet, flip=True)
    if extra:           # a second folded blanket across the foot
        def g(u, v):
            q = fn(.05 + .26 * u, .12 + .76 * v)
            return q + np.array([0, .020 + .014 * math.sin(u * 3.14), 0])
        e = cell(DECOR.index(extra)) if isinstance(extra, str) else None
        p.grid(g, 5, 12, "decor" if e else "cloth", None if e else extra, uv=(lambda u, v: e(u, v)) if e else None, flip=True)
    p.pop()
    r = abs(math.cos(math.radians(yaw)))
    m.solid((at[0], at[1] + (h + .05) / 2, at[2]), (L, h + .05, w), yaw=yaw, tag=name)
    m.info.setdefault("points", {})[name + "_lie"] = [at[0], at[1] + h + .06, at[2]]


def wardrobe(m, name, at, s=(1.0, 1.95, .55), colour=WOOD, yaw=0.0, paint=False, mirror=False):
    """Two doors facing +Z; the doors are separate parts hinged at their outer edges."""
    w, h, d = s
    mat = "paint" if paint else "wood"
    p = m.part(name, at)
    p.push(at, yaw=yaw)
    for sx in (-1, 1):
        p.box((sx * (w / 2 - .012), h / 2, 0), (.024, h, d), mat, colour, .004)
    p.box((0, h / 2, -d / 2 + .006), (w - .04, h - .04, .012), mat, colour, .001)
    p.box((0, h + .012, .012), (w + .06, .045, d + .05), mat, colour, .012)
    p.box((0, .05, .004), (w - .02, .10, d - .02), mat, colour, .004)
    p.box((0, h - .02, 0), (w - .04, .03, d - .02), mat, colour, .002)
    p.pop()
    R = turn(yaw)
    for i, sx in enumerate((-1, 1), 1):
        piv = np.asarray(at) + R @ np.array([sx * (w / 2 - .002), 0, d / 2])
        q = m.part(f"{name}_door_{i}", piv, name)
        q.push(at, yaw=yaw)
        dw = w / 2 - .006
        cx, cy, dh = sx * (w / 4), (h + .10) / 2, h - .13
        q.box((cx, cy, d / 2 + .009), (dw, dh, .018), mat, colour, .003, vary=.03)
        for e in (-1, 1):
            q.box((cx + e * (dw / 2 - .036), cy, d / 2 + .021), (.07, dh, .009), mat, colour, .003, vary=.03)
        for yy in (cy - dh / 2 + .04, cy + .1, cy + dh / 2 - .04):
            q.box((cx, yy, d / 2 + .021), (dw - .14, .08, .009), mat, colour, .003, vary=.03)
        if mirror and sx > 0:
            q.box((cx, cy + .1 + dh / 4 - .02, d / 2 + .020), (dw - .15, dh / 2 - .13, .003), "chrome", None, .001)
        q.push((-sx * -.035 + cx - sx * (dw / 2) , cy, d / 2 + .026), pitch=90)
        q.lathe([(0, 0), (.007, 0), (.006, .014), (.014, .020), (.013, .028), (0, .031)], "metal", (176, 152, 104), n=12)
        q.pop(); q.pop()
    m.solid((at[0], at[1] + h / 2, at[2]), (w, h, d), yaw=yaw, tag=name)


def curtain(p, x0, x1, y0, y1, colour, folds=6, deep=.05, mat="cloth", two=True, pattern=None, seed=0.0):
    """Hangs in the XY plane; push it into place first."""
    c = cell(DECOR.index(pattern)) if pattern else None

    def fn(u, v):
        a = (1 - v) * .5 + .5
        s = u * folds * 2 * math.pi + seed
        return np.array([x0 + (x1 - x0) * u + .012 * math.sin(s * 2) * a, y0 + (y1 - y0) * v + .006 * math.sin(s), deep * a * (.7 * math.sin(s) + .3 * math.sin(s * 1.7 + 1 + v * 1.5))])
    p.grid(fn, folds * 4, 3, "decor" if c else mat, None if c else colour, uv=(lambda u, v: c(u, v)) if c else None, col=lambda u, v: .80 + .20 * math.sin(u * folds * 2 * math.pi + seed))


def rod(p, x0, x1, y, z=0.0, colour=(60, 50, 44)):
    p.cyl((x0, y, z), (x1, y, z), .010, "iron", colour, n=6, ends=False)
    for x in (x0, x1):
        p.ball((x, y, z), .020, "iron", colour, 6, 4)


def rug(p, at, w, d, name, yaw=0.0):
    c = cell(DECOR.index(name))
    p.push(at, yaw=yaw)
    p.grid(lambda u, v: ((u - .5) * w + .008 * math.sin(v * 9), .006 + .005 * max(0, math.sin(u * 7 + v * 5)) + .006 * (abs(2 * u - 1) > .98), (v - .5) * d + .010 * math.sin(u * 8)), 10, 6, "decor", uv=lambda u, v: c(u, v), flip=True)
    for s in (-1, 1):       # fringe
        for k in range(int(d / .06)):
            z = -d / 2 + .03 + k * .06
            k_ = (p.rng.random() - .5) * .02
            p.add([(s * w / 2, .008, z - .012), (s * w / 2, .008, z + .012), (s * (w / 2 + .05), .004, z + .009 + k_), (s * (w / 2 + .05), .004, z - .009 + k_)], [(0, 1, 0)] * 4, [(0, 0), (.1, 0), (.1, .2), (0, .2)], [[0, 1, 2, 3]], "cloth", tint("cloth", (206, 192, 164)))
    p.pop()


def pendant(m, name, at, drop, r=.16, colour=(70, 92, 84), style="dome"):
    """Hanging lamp; `at` is the point on the ceiling. The bulb is its own part so it can be lit."""
    p = m.part(name, at)
    p.push(at)
    p.lathe([(0, 0), (.045, 0), (.042, -.018), (.012, -.026)], "plain", (226, 222, 212), n=14)
    p.cyl((0, -.02, 0), (0, -drop + .12, 0), .0035, "plain", BLACK, n=6)
    p.push((0, -drop, 0))
    if style == "dome":
        out = [(.022, .125), (.030, .110), (.045, .100), (r * .72, .062), (r * .95, .018), (r, 0)]
    else:
        out = [(.022, .17), (r * .45, .165), (r * .9, 0), (r * .92, 0)]
    p.lathe(out + [(r - .003, 0)] + [(max(a - .004, .01), b - .004) for a, b in out[::-1][1:]], "cloth" if style != "dome" else "glaze", colour, n=16, crease=50)
    p.pop(); p.pop()
    b = m.part(name + "_bulb", (at[0], at[1] - drop + .04, at[2]), name)
    b.lathe([(0, -.030), (.018, -.026), (.030, -.004), (.026, .018), (.013, .042), (.013, .060)], "glow", None, at=(at[0], at[1] - drop + .035, at[2]), n=14)
    m.info.setdefault("lights", []).append({"name": name + "_light", "at": [at[0], at[1] - drop - .06, at[2]], "range": 7.5, "energy": 1.6})


def books(p, at, w, h=.24, yaw=0.0, name="books", d=.15):
    c = cell(DECOR.index(name))
    p.push(at, yaw=yaw)
    a, b = 0.02, 0.98
    p.add([(-w / 2, 0, d / 2), (w / 2, 0, d / 2), (w / 2, h, d / 2), (-w / 2, h, d / 2)], [(0, 0, 1)] * 4, [c(a, .02), c(b, .02), c(b, .95), c(a, .95)], [[0, 1, 2, 3]], "decor")
    p.box((0, h * .40, 0), (w, h * .80, d - .004), "plain", (214, 204, 182), 0, skip=("-y", "+z"))
    p.pop()


def pot_plant(p, at, r=.09, h=.15, leaf=5, tall=.34, colour=(172, 104, 74), n=9, wide=.8, mat="stone"):
    """A plant in a clay pot. `leaf` is a cell of the plants sheet."""
    p.push(at)
    p.lathe([(0, 0), (r * .72, 0), (r * .96, h * .80), (r * 1.08, h * .80), (r * 1.08, h), (r * .96, h), (r * .92, h * .86), (0, h * .84)], "plaster", colour, n=14)
    p.lathe([(0, h * .86), (r * .93, h * .85)], "soil", None, n=12)
    c = cell(leaf)
    for k in range(n):
        a = k * 2.4 + p.rng.random() * .5
        q = k / n
        d = np.array([math.cos(a) * (.25 + .6 * q), 1.0 - .35 * q, math.sin(a) * (.25 + .6 * q)])
        s = tall * (.75 + .4 * p.rng.random())
        nn = np.array([d[0] * .6, .9, d[2] * .6])
        p.card((math.cos(a) * r * .3, h * .82, math.sin(a) * r * .3), d, s * wide, s, "plants", c, nn, bend=.25, up=(-math.sin(a), .1, math.cos(a)) if k % 2 else (.3, .2, .9), rows=2)
    p.pop()


def jar(p, at, r=.045, h=.13, fill=None, lid=(150, 110, 70), level=.75, mat="flesh"):
    """A glass jar with dry goods inside."""
    p.push(at)
    p.lathe([(0, .002), (r - .004, .002), (r, .010), (r, h * .82), (r * .80, h * .93), (r * .80, h)], "jar", None, n=12)
    if fill:
        p.lathe([(0, .004), (r - .005, .005), (r - .004, h * level), (0, h * level + .004)], "plaster", fill, n=10)
    p.lathe([(r * .86, h * .95), (r * .88, h + .014), (r * .82, h + .020), (0, h + .021)], "wood", lid, n=12)
    p.pop()


def towel(p, at, w, L, colour, yaw=0.0, pattern=None, cellv=None):
    """Hangs over a rail at `at`, both ends down."""
    c = cell(DECOR.index(pattern)) if pattern else None
    p.push(at, yaw=yaw)

    def fn(u, v):
        s = (v - .42) * L * 1.7
        x = (u - .5) * w * (1 - .05 * abs(s))
        z = .012 if s > .012 else (-.012 if s < -.012 else s)
        return np.array([x, .012 - max(abs(s) - .012, 0) + .003 * math.sin(u * 5), z + math.copysign(.010 * math.sin(u * 9 + 1) * min(abs(s) * 5, 1) + .004, s)])
    p.grid(fn, 6, 10, "decor" if c else "cloth", None if c else colour, uv=(lambda u, v: c(u, v)) if c else None, flip=False)
    p.pop()


def coat(p, at, colour, L=.85, w=.40, yaw=0.0, seed=0):
    """A coat on a hook, a narrow folded shape."""
    p.push(at, yaw=yaw)

    def fn(u, v):
        t = u * 2 * math.pi
        k = 1 - v
        ww = w * (.18 + .82 * min(1, k * 3.2) ** .7) * (.92 + .16 * k)
        dd = .075 * (.35 + .65 * min(1, k * 4)) * (1 + .35 * k)
        fold = 1 + .10 * math.sin(t * 5 + seed + k * 2) * min(1, k * 2)
        return np.array([math.cos(t) * ww / 2 * fold, -L * k + .012 * math.sin(t * 3) * k, .06 + math.sin(t) * dd * fold])
    p.grid(fn, 16, 5, "cloth", colour, flip=True)
    for s in (-1, 1):
        p.tube([(s * w * .36, -.13, .07), (s * w * .52, -.32, .085), (s * w * .50, -.55, .10), (s * w * .47, -.66, .11)], [.05, .05, .044, .040], "cloth", colour, n=7)
    p.pop()


def shoes(p, at, colour, yaw=0.0, size=.26):
    p.push(at, yaw=yaw)
    for s in (-1, 1):
        p.push((s * .055, 0, s * .012), yaw=s * 5)
        p.pillow((0, .014, 0), (.088, .028, size), "plain", (58, 52, 48), power=3.5, nu=8, nv=3)
        p.pillow((0, .048, size * .12), (.082, .075, size * .72), "cloth", colour, power=2.6, nu=8, nv=4)
        p.pillow((0, .070, -size * .27), (.078, .105, size * .42), "cloth", colour, power=2.8, nu=8, nv=4)
        p.pillow((0, .118, -size * .26), (.052, .022, size * .30), "plain", (30, 27, 25), power=2.6, nu=8, nv=3)
        p.pop()
    p.pop()


def bottle(p, at, r=.034, h=.24, colour=None, mat="jar", neck=.35, fill=None, cap=(60, 56, 52)):
    p.push(at)
    q = h * (1 - neck)
    p.lathe([(0, 0), (r - .003, 0), (r, .005), (r, q), (r * .55, q + h * neck * .45), (r * .36, q + h * neck * .55), (r * .36, h)], mat, colour, n=10, crease=60)
    if fill:
        p.lathe([(0, .004), (r - .004, .004), (r - .004, q * .8), (0, q * .8)], "gloss", fill, n=8)
    p.lathe([(r * .42, h - .018), (r * .42, h + .006), (0, h + .007)], "plain", cap, n=8)
    p.pop()


def radio(p, at, yaw=0.0, colour=(150, 84, 62)):
    p.push(at, yaw=yaw)
    p.box((0, .075, 0), (.25, .15, .08), "plain", colour, .014)
    p.box((-.045, .078, .041), (.13, .105, .004), "cloth", (188, 170, 134), .002)
    for yy in (.045, .10):
        p.push((.082, yy, .040), pitch=90)
        p.lathe([(0, 0), (.017, 0), (.015, .012), (0, .013)], "plain", (232, 222, 198), n=12)
        p.pop()
    p.cyl((.1, .15, -.02), (.16, .38, -.03), .002, "chrome", n=6)
    p.pop()


def clock(p, at, r=.13, yaw=0.0, frame=(96, 64, 44)):
    p.push(at, yaw=yaw)
    c = cell(DECOR.index("clock"))
    t = np.linspace(0, 2 * math.pi, 25)[:-1]
    p.add([(math.cos(a) * r, math.sin(a) * r, .022) for a in t], [(0, 0, 1)] * 24, [c(.5 + .485 * math.cos(a), .5 + .485 * math.sin(a)) for a in t], [list(range(24))], "decor")
    p.push(pitch=90)
    p.lathe([(r - .002, .020), (r - .002, .030), (r + .008, .034), (r + .016, .028), (r + .018, 0)], "wood", frame, n=28)
    p.pop()
    p.box((-.022, .026, .025), (.008, .075, .002), "plain", BLACK, 0, roll=40)
    p.box((.030, .030, .027), (.005, .10, .002), "plain", BLACK, 0, roll=-45)
    p.pop()
