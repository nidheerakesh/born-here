"""The clinic, the farm, the pond, the green and the cemetery."""
import math
import numpy as np
from atlases import FOOD
from decor import *
from furniture import *
from kit import Model, _soft, cell, tint, turn
from ground import tone
from merge import indoors
from market import sack
from shell import Wall, board, ceiling, far_shell, floor, gable_roof, gable_top, partition

NAMES = ["clinic", "farm", "pond", "green", "cemetery"]
OLD = (222, 172, 108)       # honey-coloured timber


def bench(m, p, at, yaw=0.0, w=1.6, colour=(226, 150, 86), feet="iron"):
    """A street bench with a back, facing +Z before turning."""
    p.push(at, yaw=yaw)
    for k in range(4):
        p.box((0, .445 + .004 * (k in (0, 3)), -.16 + k * .115), (w, .036, .100), "wood", colour, .006, vary=.09)
    for k in range(2):
        p.box((0, .62 + k * .16, -.235 - .035 * k), (w, .115, .030), "wood", colour, .006, pitch=-12, vary=.09)
    for s in (-1, 1):
        x = s * (w / 2 - .18)
        c = (51, 84, 112) if feet == "iron" else (240, 226, 202)
        mat = "iron" if feet == "iron" else "stone"
        if feet == "iron":
            p.tube([(x, 0, .22), (x, .22, .17), (x, .41, .19), (x, .425, 0), (x, .42, -.19), (x, .60, -.255), (x, .86, -.315)], .017, mat, c, n=6)
            p.tube([(x, 0, -.27), (x, .20, -.18), (x, .41, -.10)], .017, mat, c, n=6)
        else:
            p.box((x, .21, 0), (.12, .42, .40), mat, c, .015)
            p.box((x, .62, -.26), (.06, .42, .04), "wood", colour, .005, pitch=-12)
    p.pop()
    m.solid((at[0], at[1] + .22, at[2]), (w, .46, .46), yaw=yaw, tag="bench")
    b = turn(yaw) @ np.array([0, .65, -.27]) + at
    m.solid(b, (w, .44, .07), yaw=yaw, tag="bench")


# --- clinic ----------------------------------------------------------------------------------

def clinic(m):
    out, inn, glass = m.part("shell"), m.part("in_walls"), m.part("glass", shade=False)
    x0, x1, zb, zf, H, T = -6.6, 6.6, -4.7, 4.55, 2.75, .22
    WHITE_, GREEN, PALE = (255, 255, 252), (40, 164, 156), (255, 234, 202)
    eave, pitch = H - .02, 19
    mid = (zb + zf) / 2
    side = lambda s, x: Wall(m, s, (x, 0, mid), zf - zb, H, T, gable_top(s, (x, 0, mid), eave, 5.0, 0, pitch))
    front, back = Wall(m, "+z", (0, 0, zf), x1 - x0, H, T), Wall(m, "-z", (0, 0, zb), x1 - x0, H, T)
    right, left = side("+x", x1), side("-x", x0)
    front.door(out, "door", 0, 1.10, 2.10, GREEN, frame=WHITE_, style="panel", window=True, trim=GREEN)
    kw = dict(trim=GREEN, inn=inn)
    for a in (-4.4, -2.2, 2.6, 4.7):
        front.window(out, glass, a, 1.15, .95, 2.15, WHITE_, (2, 2), drapes=((255, 212, 134), .14), **kw)
    for a in (-3.0, 1.0, 4.2):          # seen from inside: x = 3.0, -1.0, -4.2
        back.window(out, glass, a, 1.0, 1.35, 2.15, WHITE_, (2, 1), drapes=((255, 212, 134), .5 if a > 4 else .14), **kw)
    right.window(out, glass, -2.0, 1.0, 1.0, 2.1, WHITE_, (2, 2), **kw)
    left.window(out, glass, 1.8, 1.2, 1.0, 2.1, WHITE_, (2, 2), drapes=((255, 212, 134), .14), **kw)
    ws = (front, back, right, left)
    for w in ws:
        w.build(out, inn, "plaster", (252, 250, 240), colour_in=PALE, base=("plaster", (128, 214, 204), .62, .06), step=.7)
        w.solids()
    slopes = gable_roof(m, out, -7, 7, -5, 5, eave, pitch, "roof", (48, 160, 154), WHITE_, gutters=(WHITE_, .055, .945, .24, .39))
    far = far_shell(m, [(w, "plaster", (252, 250, 240)) for w in ws], slopes)
    ia, ib, za, zc = x0 + T, x1 - T, zb + T, zf - T
    floor(inn, ia, ib, za, zc, step=.8)
    ceiling(inn, ia, ib, za, zc, H, beams=6, beam_colour=(214, 156, 100))
    for a, b, z, nz in ((ia, ib, zc, -1), (ia, ib, za, 1)):         # a washable green band round the room, broken at the door
        for u, v in (((a, -.62), (.62, b)) if nz < 0 else ((a, b),)):
            inn.panel((u, .10, z + nz * .004), (v - u, 0, 0), (0, .80, 0), (0, 0, nz), "paint", (150, 212, 188), step=1.2, lines_v=(.12, .30, .68))
            inn.box(((u + v) / 2, .915, z + nz * .010), (v - u, .035, .024), "wood", (214, 156, 100), 0)
    for x, nx in ((ia, 1), (ib, -1)):
        inn.panel((x + nx * .004, .10, za), (0, 0, zc - za), (0, .80, 0), (nx, 0, 0), "paint", (150, 212, 188), step=1.2, lines_v=(.12, .30, .68))
        inn.box((x + nx * .010, .915, (za + zc) / 2), (.024, .035, zc - za), "wood", (214, 156, 100), 0)
    p = m.part("in_rooms")
    waiting(m, p, ia, zc)
    # desk: the clinician sits behind it and faces the door
    d = m.part("desk", (0, 0, -2))
    d.box((0, .735, -2.0), (1.55, .035, .75), "wood", (208, 144, 77), .006)
    d.box((0, .42, -1.68), (1.45, .56, .025), "wood", (198, 132, 69), .004)
    d.box((-.56, .36, -2.02), (.38, .70, .66), "wood", (198, 132, 69), .006); d.box((.74, .36, -2.02), (.035, .70, .66), "wood", (198, 132, 69), .004)
    for y in (.17, .39, .60):
        d.box((-.56, y, -2.36), (.34, .19, .016), "wood", (208, 144, 77), .003); d.box((-.56, y, -2.375), (.10, .014, .018), "metal", STEEL, .002)
    m.solid((0, .38, -2.0), (1.55, .76, .75), tag="desk")
    p.box((.12, .757, -2.10), (.22, .008, .31), "plain", (255, 247, 232), 0, yaw=5); p.box((-.48, .770, -1.85), (.24, .035, .32), "plain", (76, 156, 127), .003, yaw=-6)
    p.box((-.47, .798, -1.85), (.23, .020, .31), "plain", (203, 78, 41), .003, yaw=3)
    p.lathe([(0, 0), (.035, 0), (.035, .10), (.031, .10), (.031, .006), (0, .006)], "glaze", (94, 162, 176), at=(.42, .753, -1.80), n=14)
    for a in (-8, 4, 11):
        p.push((.42, .76, -1.80), roll=a, pitch=a * .6); p.cyl((0, 0, 0), (0, .16, 0), .0038, "plain", ((21, 58, 151), (191, 35, 27), (66, 64, 82))[a % 3], n=6); p.pop()
    pot_plant(p, (.62, .753, -1.85), .05, .09, 6, .20, (255, 247, 232), n=7)
    stethoscope(p, (.16, .757, -1.80))
    chair(m, "chair_1", (.1, 0, -2.75), 0, (46, 166, 158), "cloth", "slats", paint=True, fabric=(255, 206, 104))
    chair(m, "chair_2", (.95, 0, -1.05), 198, WOOD)
    treatment(m, p, ia, za)
    wet_side(m, p, ib, za)
    children(m, p, ib, zc)
    extras(m, p, ia, ib, za)
    m.info.setdefault("points", {}).update({"desk_front": [.0, 0, -1.2], "desk_seat": [.1, .47, -2.7], "bed_1_front": [-2.6, 0, -2.2]})
    for i, (x, z) in enumerate(((0, -1.6), (-3.8, 1.6), (4.0, 1.2), (-4.0, -3.0)), 1):
        pendant(m, f"lamp_{i}", (x, H - .001, z), .60, .20, (244, 172, 74))
        m.info["lights"][-1].update(range=4.6, energy=2.6)             # a warm pool under each lamp, not an even flood
    # outside: ramp with rail, sign, bench, pots
    out.box((0, -.07, zf + .36), (2.4, .16, .74), "concrete", (207, 196, 179), .012)
    for s in (-1, 1):
        out.tube([(s * 1.12, 0, zf + .66), (s * 1.12, .92, zf + .66), (s * 1.12, .92, zf + .10), (s * 1.12, .60, zf + .06)], .020, "iron", GREEN, n=8)
        m.solid((s * 1.12, .46, zf + .38), (.05, .92, .62), tag="Rail")
    out.box((0, 2.52, zf + .28), (1.9, .06, .62), "roof", (48, 160, 154), .02, pitch=10)
    for s in (-1, 1):
        out.tube([(s * .82, 2.12, zf + .01), (s * .82, 2.44, zf + .48)], .024, "paint", GREEN, n=6)
    cross(out, (1.35 + .25, 2.10, zf + .30), 90)
    pot_plant(out, (-1.45, 0, zf + .22), .15, .28, 15, .50, (246, 180, 74), n=12); pot_plant(out, (1.55, 0, zf + .22), .15, .28, 2, .46, (246, 180, 74), n=12)
    m.solid((-1.45, .2, zf + .22), (.32, .4, .32), tag="pot"); m.solid((1.55, .2, zf + .22), (.32, .4, .32), tag="pot")
    bench(m, out, (-3.3, 0, zf + .24), 0, 1.5, feet="stone")
    out.box((5.7, .55, zb - .22), (.8, .8, .34), "metal", (223, 219, 208), .012); m.solid((5.7, .5, zb - .20), (.8, 1.0, .36), tag="box")
    indoors(m, 70.0, "screen", "counter", "waiting_bench_2")
    m.note(probe={"at": [0, 1.38, (za + zc) / 2], "size": [ib - ia + .1, H + .1, zc - za + .1], "colour": [.98, .88, .74], "energy": .72})


def cross(p, at, yaw):
    """A lit box with a green cross, the plain sign for care, readable from both ends of the street."""
    p.push(at, yaw=yaw)
    p.box((0, 0, 0), (.56, .56, .10), "plain", (255, 247, 232), .012)
    for s in (1, -1):
        for w, h in ((.40, .13), (.13, .40)):
            p.box((0, 0, s * .053), (w, h, .012), "gloss", (25, 176, 105), 0, vary=0)
    p.pop()
    p.tube([(at[0], at[1] + .22, at[2] - .28), (at[0], at[1] + .22, at[2] - .52)], .012, "iron", BLACK, n=6)


def stethoscope(p, at):
    x, y, z = at
    t = np.linspace(0, 5.2, 16)
    p.tube([(x + (.07 + .008 * q) * math.cos(q), y + .006, z + (.05 + .006 * q) * math.sin(q)) for q in t], .0045, "plain", (67, 85, 104), n=6)
    p.cyl((x + .02, y, z), (x + .02, y + .012, z), .021, "chrome", n=14)
    for s in (-1, 1):
        e = np.array([x + .112 * math.cos(5.2), y + .006, z + .081 * math.sin(5.2)])
        p.tube([e, e + (.03, .004, -.03 + s * .03), e + (.10, .010, -.06 + s * .045), e + (.13, .010, -.06 + s * .03)], .003, "chrome", n=5)


def waiting(m, p, ia, zc):
    for i, (x, z, yaw) in enumerate(((-2.35, zc - .34, 180), (-4.22, zc - .34, 180)), 1):
        q = m.part(f"waiting_bench_{i}", (x, 0, z))
        q.push((x, 0, z), yaw=yaw)
        for k in range(3):
            q.box((0, .445, -.14 + k * .14), (1.7, .030, .125), "wood", (208, 144, 77), .005, vary=.05)
            if k < 2:
                q.box((0, .62 + k * .15, -.235 - k * .02), (1.7, .10, .022), "wood", (208, 144, 77), .005, vary=.05)
        for s in (-1, 1):
            q.tube([(s * .72, 0, .16), (s * .72, .42, .16), (s * .72, .42, -.20), (s * .72, .80, -.27)], .014, "iron", (46, 140, 140), n=6)
            q.tube([(s * .72, 0, -.20), (s * .72, .42, -.16)], .014, "iron", (46, 140, 140), n=6)
        q.pop()
        m.solid((x, .24, z), (1.7, .48, .48), tag="bench")
        m.info.setdefault("points", {})[f"waiting_{i}"] = [x, .46, z - .02]
    rug(p, (-3.9, 0, 1.55), 2.5, 1.8, "rug2", 4)
    rug(p, (.05, 0, -2.05), 2.6, 1.9, "rug", -2)
    p.box((-3.36, .20, zc - .32), (.34, .40, .36), "wood", (198, 132, 69), .006); m.solid((-3.36, .2, zc - .32), (.34, .4, .36), tag="table")
    for i, c in enumerate(((203, 78, 41), (94, 162, 176), (229, 185, 73))):
        p.box((-3.36 + .02 * i, .408 + i * .007, zc - .32), (.20, .006, .27), "plain", c, 0, yaw=14 * i - 12)
    pot_plant(p, (ia + .62, 0, zc - .60), .20, .36, 10, 1.15, (240, 132, 84), n=15)
    m.solid((ia + .62, .3, zc - .60), (.4, .6, .4), tag="plant")
    clock(p, (.95, 2.15, zc - .012), .15, 180, (46, 140, 140))
    for i, (x, w, h, n) in enumerate(((-3.31, .46, .36, "hills"), (1.45, .34, .44, "notice"))):
        picture(p, (x, 1.58, zc - .010), w, h, n, 180, WOOD) if i == 0 else poster(p, (x, 1.55, zc - .010), w, h, n, 180, 1)
    p.box((0, .008, zc - .55), (1.2, .014, .75), "weave", (232, 142, 84), .004)
    for z, y, w, h, n, c in ((.36, 1.62, .66, .48, "sea", WOOD), (-.28, 1.72, .30, .30, "bird", (240, 132, 84)), (-.28, 1.28, .30, .30, "fruit", (46, 166, 158))):
        picture(p, (ia + .008, y, z), w, h, n, 90, c)
    picture(p, (.30, 1.82, -4.47), .72, .50, "hills", 0, WOOD); picture(p, (4.72, 1.66, -4.47), .40, .40, "abstract", 0, (240, 132, 84))


def treatment(m, p, ia, za):
    """High couch with a paper sheet, a curtain screen, a trolley and the medicine cabinet."""
    b = m.part("bed_1", (-4.0, 0, -3.0))
    b.push((-4.0, 0, -3.0))
    c = (230, 226, 215)
    for sx in (-1, 1):
        for sz in (-1, 1):
            b.cyl((sx * .82, 0, sz * .28), (sx * .82, .60, sz * .28), .018, "metal", c, n=8)
        b.cyl((sx * .82, .22, -.28), (sx * .82, .22, .28), .012, "metal", c, n=8)
    for sz in (-1, 1):
        b.cyl((-.92, .58, sz * .30), (.92, .58, sz * .30), .018, "metal", c, n=8)
    b.pillow((.16, .655, 0), (1.62, .11, .68), "gloss", (64, 180, 172), power=8, nu=16, nv=5)
    b.push((-.62, .66, 0), roll=-22)
    b.pillow((-.16, .06, 0), (.62, .11, .68), "gloss", (64, 180, 172), power=8, nu=14, nv=5)
    b.pillow((-.18, .16, 0), (.34, .10, .46), "cloth", (255, 247, 232), power=2.8, nu=14, nv=5)
    b.pop()
    b.grid(lambda u, v: (-.55 + 1.45 * u, .717 + .003 * math.sin(u * 31) * math.sin(v * 9), (v - .5) * .52), 10, 3, "plain", (255, 247, 232), flip=True)
    b.pop()
    m.solid((-4.0, .37, -3.0), (1.95, .74, .70), tag="bed_1")
    m.info.setdefault("points", {})["bed_1_lie"] = [-4.0, .74, -3.0]
    s = m.part("screen", (-4.2, 0, -2.0))          # curtain on a ceiling rail, pushed back
    s.tube([(ia + .02, 2.25, -1.75), (-2.75, 2.25, -1.75), (-2.55, 2.25, -1.95), (-2.55, 2.25, za + .02)], .011, "metal", STEEL, n=6)
    for x in (-5.0, -3.4):
        s.cyl((x, 2.25, -1.75), (x, 2.74, -1.75), .006, "metal", STEEL, n=5)
    s.push((0, 0, -1.75)); curtain(s, ia + .06, ia + .95, .30, 2.24, (255, 206, 140), 9, .06, seed=1); s.pop()
    s.push((-2.55, 0, za + .06), yaw=-90); curtain(s, .02, .55, .30, 2.24, (255, 206, 140), 6, .06, seed=4); s.pop()
    # trolley with steel trays
    t = (-2.95, 0, -3.95)
    for y in (.35, .82):
        p.box((t[0], y, t[2]), (.46, .02, .36), "metal", STEEL, 0)
        for sz in (-1, 1):
            p.box((t[0], y + .025, t[2] + sz * .175), (.46, .05, .008), "metal", STEEL, 0)
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.cyl((t[0] + sx * .21, .05, t[2] + sz * .16), (t[0] + sx * .21, .90, t[2] + sz * .16), .010, "metal", STEEL, n=6)
            p.cyl((t[0] + sx * .21 - .008, .028, t[2] + sz * .16), (t[0] + sx * .21 + .008, .028, t[2] + sz * .16), .028, "plain", BLACK, n=10)
    m.solid((t[0], .45, t[2]), (.46, .9, .36), tag="trolley")
    p.lathe([(0, 0), (.06, 0), (.085, .03), (.10, .032), (.082, .032), (.058, .006), (0, .006)], "metal", STEEL, at=(t[0] - .08, .83, t[2]), n=18)
    for i in range(3):
        p.cyl((t[0] + .10, .85 + .0, t[2] - .09 + i * .08), (t[0] + .19, .85, t[2] - .09 + i * .08), .026, "cloth", (255, 247, 232), n=12)
    bottle(p, (t[0] + .02, .83, t[2] - .12), .024, .13, (184, 89, 26), "gloss", cap=(255, 247, 232))
    # cabinet: glass doors above, wooden below; doors are their own parts
    cabinet(m, (-1.15, 0, za), 1.15)
    # drip stand by the bed
    p.cyl((-5.3, .03, -3.75), (-5.3, 1.85, -3.75), .010, "chrome", n=8)
    for k in range(4):
        a = k * 1.57 + .4
        p.tube([(-5.3, .06, -3.75), (-5.3 + .24 * math.cos(a), .03, -3.75 + .24 * math.sin(a))], .010, "chrome", n=5)
    p.tube([(-5.40, 1.80, -3.75), (-5.36, 1.86, -3.75), (-5.24, 1.86, -3.75), (-5.20, 1.80, -3.75)], .005, "chrome", n=5)
    p.pillow((-5.40, 1.66, -3.75), (.11, .20, .03), "jar", None, power=5, nu=12, nv=5)
    # sight chart with shapes instead of letters
    p.push((ia + .012, 1.55, -.9), yaw=90)
    p.box((0, 0, 0), (.40, .62, .008), "plain", (255, 247, 232), 0)
    for r, (y, s, n) in enumerate(((.22, .105, 1), (.09, .070, 2), (-.01, .048, 3), (-.09, .034, 4), (-.16, .024, 5), (-.22, .016, 6))):
        for i in range(n):
            x = (i - (n - 1) / 2) * s * 1.7
            k = (i * 2 + r) % 4
            q = {0: [(-.5, -.5), (.5, -.5), (0, .5)], 1: [(-.5, -.5), (.5, -.5), (.5, .5), (-.5, .5)], 2: [(math.cos(a) * .5, math.sin(a) * .5) for a in np.linspace(0, 6.28, 13)[:-1]], 3: [(0, -.55), (.5, 0), (0, .55), (-.5, 0)]}[k]
            p.add([(x + a * s, y + b * s, .006) for a, b in q], [(0, 0, 1)] * len(q), [(0, 0)] * len(q), [list(range(len(q)))], "plain", (.03, .03, .03))
    p.pop()


def cabinet(m, at, w):
    x, _, z = at
    c = m.part("cabinet", (x, 0, z + .20))
    col = (255, 247, 232)
    cupboard(c, x - w / 2, x + w / 2, z + .22, col, 2, 0, top=.90, d=.42, wood="plain")
    c.box((x, .915, z + .22), (w + .03, .03, .46), "metal", STEEL, 0)
    for s in (-1, 0, 1):
        c.box((x + s * (w / 2 - .014), 1.42, z + .16), (.026, .98, .30), "plain", col, 0)
    c.box((x, 1.92, z + .16), (w + .03, .035, .33), "plain", col, 0); c.box((x, 1.42, z + .012), (w, .98, .012), "plain", (255, 247, 232), 0)
    q = np.random.default_rng(5)
    for y in (.94, 1.24, 1.55):
        if y > 1:
            c.box((x, y - .012, z + .15), (w - .04, .014, .25), "glass", None, 0)
        i = 0
        a = x - w / 2 + .07
        while a < x + w / 2 - .06:
            if abs(a - x) > .04:
                t = q.random()
                if t < .55:
                    bottle(c, (a, y, z + .13 + .04 * q.random()), .020 + .008 * q.random(), .10 + .08 * q.random(), ((184, 89, 26), (255, 247, 232), (129, 188, 178), (100, 142, 170))[q.integers(0, 4)], "gloss", .3, cap=(255, 247, 232))
                else:
                    c.box((a, y + .035, z + .14), (.05, .07 + .02 * q.random(), .08), "plain", ((255, 247, 232), (88, 167, 184), (223, 97, 45), (237, 208, 101))[q.integers(0, 4)], 0, yaw=8 * q.random())
            a += .090 + .045 * q.random()
            i += 1
    for s in (-1, 1):
        d = m.part(f"cabinet_glass_door_{1 if s < 0 else 2}", (x + s * (w / 2 - .002), 1.42, z + .315), "cabinet")
        dw = w / 2 - .016
        cx = x + s * (dw / 2 + .008)
        for e in (-1, 1):
            d.box((cx + e * (dw / 2 - .02), 1.42, z + .322), (.04, .95, .018), "plain", col, 0); d.box((cx, 1.42 + e * .455, z + .322), (dw - .08, .04, .018), "plain", col, 0)
        d.box((cx, 1.42, z + .320), (dw - .07, .87, .004), "glass", None, 0)
        d.ball((x + s * .035, 1.42, z + .338), .011, "metal", STEEL, 8, 5)
    m.solid((x, .96, z + .20), (w, 1.92, .42), tag="cabinet")


def wet_side(m, p, ib, za):
    """Counter with the wash basin, steriliser and gloves; weighing scale and height rule beside it."""
    z = za + .33
    c = m.part("counter", (4.2, 0, z))
    col = (96, 204, 196)
    cupboard(c, 2.75, 4.55, z, (112, 190, 168), 3, 2, wood="paint")
    cupboard(c, 4.55, ib - .02, z, (112, 190, 168), 3, 0, wood="paint")
    worktop(c, 2.73, 4.5, za, za + .64, "wood", (214, 156, 100)); worktop(c, 4.5, ib, za, za + .64, "wood", (214, 156, 100), hole=(4.68, 5.32, za + .16, za + .58))
    sink(m, 5.0, z + .02, w=.62, d=.40, kind="ceramic")
    m.solid(((2.75 + ib) / 2, .45, z), (ib - 2.75, .9, .62), tag="counter")
    for i, x in enumerate(np.arange(2.82, ib - .05, .15)):
        for j in range(2):
            glazed(p, (x, .975 + j * .15, za + .010), col if j else (255, 247, 232))
    p.box((3.15, 1.0, z - .05), (.42, .20, .30), "metal", STEEL, .01); p.box((3.15, 1.0, z + .105), (.30, .13, .012), "gloss", (70, 80, 91), 0)
    for i, cc in enumerate(((88, 167, 184), (255, 247, 232), (223, 97, 45))):
        p.box((3.66, .935 + i * .072, z - .12), (.24, .07, .12), "plain", cc, 0, yaw=3 * i - 3)
    bottle(p, (4.42, .90, z - .12), .032, .19, (175, 219, 205), "gloss", .25); towel(p, (5.75, .70 + .0, z + .375), .28, .40, (255, 247, 232))
    # scale and height rule
    sx = 1.75
    p.box((sx, .05, za + .32), (.36, .07, .46), "plain", (255, 247, 232), .01); p.box((sx, .088, za + .34), (.32, .006, .36), "plain", (66, 64, 82), 0)
    p.box((sx, .74, za + .10), (.06, 1.36, .04), "plain", (255, 247, 232), 0); p.box((sx, 1.43, za + .12), (.34, .05, .03), "metal", STEEL, 0)
    p.box((sx + .06, 1.43, za + .14), (.035, .075, .035), "plain", BLACK, 0)
    for i in range(12):
        p.box((sx, .80 + i * .10, za + .125), (.03 if i % 5 else .05, .004, .002), "plain", BLACK, 0)
    m.solid((sx, .05, za + .32), (.36, .08, .46), tag="scale"); m.solid((sx, .75, za + .10), (.10, 1.5, .06), tag="scale")
    p.push((ib - .005, .62, .9), yaw=-90)          # a rule for measuring children's height
    p.box((0, .55, .004), (.09, 1.30, .008), "wood", (223, 179, 97), 0)
    for i in range(13):
        p.box((0, -.05 + i * .10, .010), (.09 if i % 5 == 0 else .05, .006, .002), "plain", (76, 156, 127), 0)
    p.pop()


def extras(m, p, ia, ib, za):
    """Wheelchair, chairs along the wall, files behind the desk."""
    for i, z in enumerate((-.10, .62, 1.34, 2.06), 3):
        chair(m, f"chair_{i}", (ia + .34, 0, z), 90, ((46, 166, 158), (218, 150, 92))[i % 2], "cloth", "slats", paint=i % 2 == 0, fabric=((255, 206, 104), (244, 124, 84))[i % 2])
    for i in range(2):
        p.box((.95 + i * .50, .66, za + .26), (.48, 1.30, .50), "plain", (255, 214, 120), .008)
        for y in (.20, .52, .84, 1.16):
            p.box((.95 + i * .50, y, za + .515), (.44, .29, .014), "plain", (255, 226, 150), 0); p.box((.95 + i * .50, y + .06, za + .53), (.11, .016, .022), "metal", STEEL, 0)
    m.solid((1.20, .66, za + .26), (.98, 1.32, .52), tag="files")
    pot_plant(p, (.98, 1.31, za + .28), .07, .13, 6, .34, (223, 156, 33), n=9); basket(p, (1.45, 1.31, za + .28), .13, .13)
    x, z = ib - .62, -.95
    p.push((x, 0, z), yaw=-104)
    for s in (-1, 1):
        for r, t, mt, c in ((.29, .014, "plain", (66, 64, 82)), (.265, .006, "chrome", None)):
            p.tube([(s * .29, .30 + r * math.sin(a), -.06 + r * math.cos(a)) for a in np.linspace(0, 6.2832, 17)], t, mt, c, n=4, ends=False)
        for k in range(8):
            a = k * .785
            p.tube([(s * .29, .30, -.06), (s * .29, .30 + .28 * math.sin(a), -.06 + .28 * math.cos(a))], .0025, "chrome", n=3, ends=False)
        p.tube([(s * .235, .92, -.40), (s * .235, .90, -.27), (s * .235, .44, -.20), (s * .235, .44, .22), (s * .235, .14, .36)], .012, "chrome", n=6)
        p.tube([(s * .235, .66, -.22), (s * .235, .66, .14), (s * .235, .44, .18)], .011, "chrome", n=6); p.box((s * .235, .68, -.03), (.05, .03, .28), "plain", (66, 64, 82), 0)
        p.cyl((s * .235 - .012, .075, .28), (s * .235 + .012, .075, .28), .075, "plain", (66, 64, 82), n=14); p.tube([(s * .235, .075, .28), (s * .235, .44, .20)], .010, "chrome", n=5)
        p.box((s * .13, .10, .43), (.17, .012, .15), "plain", (66, 64, 82), 0, pitch=14)
    p.pillow((0, .46, .02), (.45, .05, .42), "cloth", (61, 116, 153), power=6, nu=12, nv=4); p.pillow((0, .70, -.24), (.45, .44, .035), "cloth", (61, 116, 153), power=6, nu=12, nv=4, pitch=-8)
    p.pop()
    m.solid((x, .45, z), (.80, .9, .72), tag="wheelchair")


def children(m, p, ib, zc):
    """A corner for small visitors: low table, two stools, blocks, a drawing."""
    x, z = ib - 1.0, zc - .95
    p.lathe([(0, .44), (.36, .44), (.38, .45), (.38, .47), (.36, .48), (0, .48)], "paint", (229, 185, 73), at=(x, 0, z), n=24)
    for k in range(3):
        a = k * 2.094 + .4
        p.cyl((x + .28 * math.cos(a), 0, z + .28 * math.sin(a)), (x + .22 * math.cos(a), .45, z + .22 * math.sin(a)), .018, "wood", WOOD, n=8)
    m.solid((x, .24, z), (.62, .48, .62), tag="table")
    for dx, dz, c in ((-.68, .10, (203, 78, 41)), (.10, -.66, (94, 162, 176))):
        stool(p, (x + dx, 0, z + dz), .28, .13, c, mat="paint")
        m.solid((x + dx, .14, z + dz), (.24, .28, .24), tag="stool")
    for i, c in enumerate(((203, 53, 32), (94, 162, 176), (76, 156, 127), (223, 156, 33))):
        p.box((x - .12 + .055 * (i % 3), .505 + .05 * (i == 3), z - .05 + .04 * (i % 2)), (.05, .05, .05), "paint", c, .004, yaw=20 * i)
    poster(p, (ib - .008, 1.25, z), .34, .34, "sun", -90, 2); poster(p, (ib - .008, 1.32, z - .55), .30, .30, "fruit", -90, -3)
    picture(p, (ib - .008, 1.60, .02), .60, .48, "bird", -90, WOOD); picture(p, (ib - .008, 1.66, -2.3), .90, .62, "rug2", -90, (240, 132, 84))
    shelf(p, (ib - .11, 1.66, z - .1), 1.0, .20, WOOD, yaw=-90)
    books(p, (ib - .11, 1.685, z + .14), .34, .22, -90, "books2"); pot_plant(p, (ib - .11, 1.68, z - .40), .06, .10, 9, .26, (240, 132, 84), n=7)
    pot_plant(p, (2.95, .90, -4.22), .08, .14, 5, .36, (46, 166, 158), n=8)
    pot_plant(p, (5.75, 1.80, 3.75), .12, .18, 9, .50, (240, 132, 84), n=12)        # hangs from the ceiling by three cords
    for k in range(3):
        a = k * 2.094
        p.tube([(5.75 + .14 * math.cos(a), 1.96, 3.75 + .14 * math.sin(a)), (5.75, 2.75, 3.75)], .004, "cloth", (255, 236, 200), n=3, ends=False)
    rug(p, (x - .1, 0, z - .1), 1.7, 1.5, "rug", 0)


# --- farm ------------------------------------------------------------------------------------

def field(m, n, at, w, d, kinds):
    """Ridged soil with rows of plants. Young and grown plants are parts the game can show or hide."""
    x0, z0 = at[0] - w / 2, at[2] - d / 2
    rows = int(d / .9)
    s = m.part(f"field_{n}", at)
    q = np.random.default_rng(n * 7)
    ridge = lambda z: math.cos((z - z0) / d * rows * 2 * math.pi - math.pi)
    lump = lambda x, z: .5 * _soft((x * 2.3, 0, z * 3.1)) + .5 * _soft((x * 5.1 + 3, 1, z * 4.7))

    def fn(u, v):
        x, z = x0 + w * u, z0 + d * v
        e = min(1, min(u, 1 - u) * w / .35, min(v, 1 - v) * d / .3)
        return (x + .05 * _soft((z, 0, x)) * (1 - e), -.05 + e * (.115 + .075 * ridge(z) + .035 * lump(x, z)), z)
    s.grid(fn, 18, rows * 6, "soil", None, uv=lambda u, v: ((x0 + w * u) / 2.4, (z0 + d * v) / 2.4), flip=True, col=lambda u, v: np.array([1, .97, .93]) * (.80 + .16 * ridge(z0 + d * v) + .06 * lump(x0 + w * u, z0 + d * v)))
    for stage in ("young", "grown"):
        g = m.part(f"field_{n}_{stage}", at, shade=False)
        for r in range(rows):
            kind, gap = kinds[r % len(kinds)]
            z = z0 + d * (r + .5) / rows
            for i in range(int((w - .8) / gap)):
                x = x0 + .5 + i * gap + (q.random() - .5) * gap * .25
                if q.random() < .05:
                    continue            # one that did not come up
                plant(g, kind, (x, .10 + .02 * q.random(), z + (q.random() - .5) * .07), stage == "grown", q)
    m.info.setdefault("points", {})[f"field_{n}_centre"] = [at[0], .1, at[2]]


def plant(g, kind, at, grown, q):
    a0, k = q.random() * 6.28, .85 + .3 * q.random()
    sh = .72 + .28 * q.random()
    if not grown:
        for i in range(2):
            a = a0 + i * 1.6
            g.card(at, (.25 * math.cos(a), 1, .25 * math.sin(a)), .26 * k, .26 * k, "plants", cell({"tall": 0, "cabbage": 7, "roots": 8, "beans": 10}[kind]), (0, 1, .2), col=np.array([.95, 1, .8]) * sh)
        return
    if kind == "tall":
        for i in range(3):
            a = a0 + i * 1.05
            g.card(at, (.07 * math.cos(a), 1, .07 * math.sin(a)), .74 * k, 1.48 * k, "plants", cell(9), (math.sin(a) * .5, .8, -math.cos(a) * .5), rows=2, bend=.08, up=(-math.sin(a), 0, math.cos(a)), col=np.ones(3) * sh)
        if q.random() < .34:
            a = a0 + .5
            g.ball(np.array(at) + (.10 * math.cos(a), .72 * k, .10 * math.sin(a)), (.045, .13, .045), "plain", (255, 206, 70), 6, 4, rot=turn(-math.degrees(a), 0, -16))
    elif kind == "cabbage":
        for i in range(6):
            a, t = a0 + i * 2.4, .35 + .13 * (i % 3) * 2
            g.card(at, (math.cos(a) * (1.3 - t), t, math.sin(a) * (1.3 - t)), .29 * k, .29 * k, "plants", cell(7), (math.cos(a) * .4, 1, math.sin(a) * .4), rows=2, bend=-.10, up=(-math.sin(a), 0, math.cos(a)), col=np.array([.92, 1, .95]) * sh * (.8 + .05 * i))
        g.ball(np.array(at) + (0, .08, 0), (.115 * k, .105 * k, .115 * k), "plain", (176, 218, 120), 7, 4)
    elif kind == "roots":
        for i in range(4):
            a = a0 + i * 1.57
            g.card(at, (.55 * math.cos(a), 1, .55 * math.sin(a)), .20 * k, .30 * k, "plants", cell(8), (math.cos(a) * .4, 1, math.sin(a) * .4), up=(-math.sin(a), 0, math.cos(a)), col=np.ones(3) * sh)
        g.ball(np.array(at) + (0, .01, 0), (.045, .06, .045), "plain", (255, 138, 54), 5, 2)
    else:
        for i in range(2):
            a = a0 + i * 2.6 + .8
            g.ball(np.array(at) + (.13 * math.cos(a), .16 + .11 * i, .13 * math.sin(a)), .055, "gloss", (238, 66, 44), 6, 4)
        for i in range(4):
            a = a0 + i * 1.57
            y = (0, .08, .22, .34)[i]
            g.card(np.array(at) + (0, y, 0), (.45 * math.cos(a), .9, .45 * math.sin(a)), .36 * k, .42 * k, "plants", cell(10), (math.cos(a) * .4, 1, math.sin(a) * .4), up=(-math.sin(a), 0, math.cos(a)), col=np.ones(3) * sh)


def rail_fence(m, p, pts, gap=2.0, h=1.15, colour=OLD, solid=True, rails=(.42, .88)):
    """Split-rail fence through points; posts lean a little and rails sag."""
    q = p.rng
    for a, b in zip(pts, pts[1:]):
        a, b = np.array([a[0], 0, a[1]], float), np.array([b[0], 0, b[1]], float)
        L = np.linalg.norm(b - a)
        n = max(1, round(L / gap))
        for i in range(n + 1):
            c = a + (b - a) * i / n
            p.push(c, yaw=q.random() * 20, pitch=(q.random() - .5) * 4, roll=(q.random() - .5) * 4)
            p.box((0, h / 2 - .06, 0), (.13, h + .14, .13), "wood", colour, .022, vary=.16, skip=("-y",))
            p.pop()
            if i < n:
                d = a + (b - a) * (i + 1) / n
                for y in rails:
                    if y < h:
                        j0, j1 = (q.random(2) - .5) * .06
                        board(p, c + (0, y + j0, 0), d + (0, y + j1, 0), .165, .055, "wood", np.array(colour) * (.90 + .16 * q.random()), .020, skip=("+x", "-x"))
        if solid:
            yaw = -math.degrees(math.atan2(b[2] - a[2], b[0] - a[0]))
            c = (a + b) / 2
            if abs(yaw) % 180 < 1:
                m.solid((c[0], h / 2, c[2]), (L, h, .12), tag="Fence")
            elif abs(abs(yaw) - 90) < 1:
                m.solid((c[0], h / 2, c[2]), (.12, h, L), tag="Fence")
            else:
                m.solid((c[0], h / 2, c[2]), (L, h, .12), yaw=yaw, tag="Fence")


def path_patch(p, pts, w, mat, colour=None, y=.0, seed=0.0, ends=(.9, .9), soft=.42):
    """A worn strip of ground through points. It thins out into the grass at the sides over `soft` metres, and over `ends` metres at
    its start and finish."""
    w = w + soft
    pts = np.array(pts, float)
    for _ in range(3 if len(pts) > 2 else 0):         # feet cut corners: every bend becomes a curve
        a, b = pts[:-1], pts[1:]
        pts = np.concatenate([pts[:1], np.stack([a * .75 + b * .25, a * .25 + b * .75], 1).reshape(-1, 2), pts[-1:]])
    seg = np.linalg.norm(np.diff(pts, axis=0), axis=1)
    tt = np.concatenate([[0], np.cumsum(seg)]) / seg.sum()
    n = max(8, int(seg.sum() / .55))
    from kit import SIZE
    ctr = lambda t: np.array([np.interp(t, tt, pts[:, 0]), np.interp(t, tt, pts[:, 1])])

    def fn(u, v):
        c, d = ctr(v), ctr(min(v + .01, 1)) - ctr(max(v - .01, 0))
        d = d / max(np.linalg.norm(d), 1e-6)
        s = (u - .5) * w * (1 + .14 * _soft((v * seg.sum() * 1.4 + seed, u, 0)))
        return (c[0] - d[1] * s, y + .012 * (1 - (2 * u - 1) ** 2) - .012, c[1] + d[0] * s)
    long = seg.sum()

    def edge(u, v):
        """0 at the rim to 1 on the beaten ground; the shader breaks the line up."""
        side = min(u, 1 - u) * w / soft
        tip = min(v * long / max(ends[0], .01) if ends[0] else 9, (1 - v) * long / max(ends[1], .01) if ends[1] else 9)
        return np.clip(min(side, tip), 0, 1)
    nu = 8
    p.fade.append((p.count, np.array([edge(i / nu, j / n) for j in range(n + 1) for i in range(nu + 1)])))
    p.grid(fn, nu, n, "trail_" + mat, colour, uv=lambda u, v: (fn(u, v)[0] / SIZE[mat], fn(u, v)[2] / SIZE[mat]), flip=True)
    p.n[-1][:] = (0, 1, 0)


def farm(m):
    p, g = m.part("shell"), m.part("yard")
    field(m, 1, (-4, 0, -6), 12.0, 7.2, [("tall", .50), ("tall", .50), ("cabbage", .58), ("cabbage", .58)])
    field(m, 2, (-4, 0, 6), 12.0, 7.2, [("roots", .42), ("beans", .50), ("roots", .42), ("cabbage", .58)])
    m.note(hidden=["field_1_young", "field_2_grown"])
    rail_fence(m, p, [(-14.8, -1.7), (-14.8, -14.6), (14.6, -14.6), (14.6, 14.6), (-14.8, 14.6), (-14.8, 1.7)], 2.4)
    for s in (-1, 1):
        p.box((-14.8, .78, s * 1.72), (.17, 1.66, .17), "wood", (166, 124, 82), .015); p.box((-14.8, 1.63, s * 1.72), (.22, .05, .22), "wood", (166, 124, 82), .008)
        m.solid((-14.8, .8, s * 1.72), (.18, 1.6, .18), tag="Post")
    # the gate stands open against the fence
    gt = m.part("gate", (-14.75, 0, 1.62))
    gt.push((-14.72, 0, 1.75), yaw=-80)
    for y in (.30, .55, .80, 1.05):
        gt.box((1.45, y, 0), (2.9, .085, .030), "wood", (255, 244, 226), 0, vary=.12)
    for x in (.06, 1.45, 2.84):
        gt.box((x, .68, .030), (.09, .92, .030), "wood", (255, 244, 226), 0)
    board(gt, (.08, .30, -.03), (2.80, 1.05, -.03), .08, .025, "wood", (255, 244, 226), 0)
    gt.pop()
    path_patch(g, [(-15.0, 0), (-12.8, .3), (-9, .1), (0, 0), (5, -.4), (8.6, -4), (9.6, -7.2)], 1.7, "soil", (210, 172, 122), .004, 3, (.2, 1.6))
    well(m, (-11, 0, 0))
    shed(m, p, g)
    yard(m, p, g)
    m.note(ends={"yard": 55.0, "field_1_": 70.0, "field_2_": 70.0, "well": 60.0, "well_": 40.0, "shed_door": 55.0, "gate": 60.0, "lamp": 45.0}, no_shadow=["field_*", "lamp*", "well_*"])
    m.info["points"].update({"well_front": [-11, 0, 1.3], "crop_store": [-12, 0, -3]})


def well(m, at, name="well", hood=(226, 92, 60)):
    """Stone ring, two posts, a shingled hood, a windlass with rope and bucket."""
    w = m.part(name, at)
    w.push(at)
    q = np.random.default_rng(3)
    r, h = .66, .78
    for j in range(3):
        n = 10
        for i in range(n):
            a = (i + .5 * (j % 2)) / n * 6.2832
            s = .90 + .16 * q.random()
            w.box((math.cos(a) * r, .12 + j * .255, math.sin(a) * r), (.425 * s, .245, .27), "stone", np.array((236, 218, 190)) * (.88 + .20 * q.random()), .034, yaw=-math.degrees(a) - 90 + 4 * (q.random() - .5))
    w.lathe([(.50, .74), (.50, -.3)], "stone", (114, 106, 92), n=20); w.lathe([(.50, .05), (0, .05)][::-1], "water", None, n=20)
    n = 9
    for i in range(n):
        a = i / n * 6.2832
        w.box((math.cos(a) * r, .81, math.sin(a) * r), (.475, .08, .36), "stone", np.array((250, 236, 210)) * (.94 + .14 * q.random()), .016, yaw=-math.degrees(a) - 90)
    for s in (-1, 1):
        w.box((s * .70, 1.15, 0), (.11, 2.3, .11), "wood", (171, 126, 81), .010)
        w.tube([(s * .70, 1.78, 0), (s * .70, 2.12, .34)], .025, "wood", (171, 126, 81), n=5); w.tube([(s * .70, 1.78, 0), (s * .70, 2.12, -.34)], .025, "wood", (171, 126, 81), n=5)
        w.box((s * .70, 2.13, 0), (.08, .09, 1.0), "wood", (171, 126, 81), .006)
    from shell import roof_side
    roof_side(w, (-1.0, 2.10, .62), (1.0, 2.10, .62), (1.0, 2.55, 0), (-1.0, 2.55, 0), "roof", hood, thick=.04, sag=.01, nu=4)
    roof_side(w, (1.0, 2.10, -.62), (-1.0, 2.10, -.62), (-1.0, 2.55, 0), (1.0, 2.55, 0), "roof", hood, thick=.04, sag=.01, nu=4)
    for k in (-1, 1):
        w.box((0, 2.575, k * .055), (2.06, .025, .13), "wood", (163, 120, 85), 0, pitch=36 * k)
    w.pop()
    x, y, z = at
    c = m.part(name + "_crank", (x, 1.42, z), name)
    c.cyl((x - .74, 1.42, z), (x + .84, 1.42, z), .016, "iron", (118, 110, 101), n=8); c.cyl((x - .52, 1.42, z), (x + .52, 1.42, z), .062, "wood", (184, 127, 71), n=12)
    c.tube([(x + .84, 1.42, z), (x + .84, 1.20, z), (x + .99, 1.20, z)], .014, "iron", (118, 110, 101), n=6); c.cyl((x + .88, 1.20, z), (x + 1.0, 1.20, z), .020, "wood", (184, 127, 71), n=8)
    t = np.linspace(0, 6.2832 * 6, 50)
    c.tube([(x - .15 + .05 * k / 8, 1.42 + .070 * math.cos(k), z + .070 * math.sin(k)) for k in t], .009, "weave", (217, 187, 121), n=4)
    b = m.part(name + "_bucket", (x, 1.42, z), name)
    b.cyl((x + .06, 1.36, z + .068), (x + .06, 1.10, z + .03), .008, "weave", (217, 187, 121), n=5, ends=False)
    b.push((x + .06, .845, z + .05))
    b.lathe([(0, .008), (.10, .0), (.128, .19), (.132, .195), (.124, .195), (.096, .014), (0, .014)], "metal", (183, 182, 175), n=18)
    b.tube([(math.cos(k) * .13, .19 + math.sin(k) * .10, 0) for k in np.linspace(0, math.pi, 9)], .004, "metal", (153, 148, 142), n=5)
    b.pop()
    m.solid((x, .42, z), (1.62, .86, 1.10), tag=name); m.solid((x, .42, z), (1.10, .86, 1.62), tag=name)
    for s in (-1, 1):
        m.solid((x + s * .70, 1.6, z), (.12, 1.5, .12), tag="Post")
    m.info.setdefault("points", {})[name + "_water"] = [x, .1, z]


def shed(m, p, g):
    """Tool shed: upright boards gone grey, tin roof, wide door, tools inside."""
    cx, cz, w, d, H = 10.4, -10.8, 4.6, 3.4, 2.25
    x0, x1, z0, z1 = cx - w / 2, cx + w / 2, cz - d / 2, cz + d / 2
    q = p.rng
    col = np.array((214, 82, 62))
    pitch = 20
    for side, a0, a1, fix, skip in (("back", x0, x1, z0, None), ("front", x0, x1, z1, (cx - .75, cx + .55)), ("left", z0, z1, x0, None), ("right", z0, z1, x1, (cz - .35, cz + .35))):
        n = int((a1 - a0) / .23)
        for i in range(n):
            a = a0 + (a1 - a0) * (i + .5) / n
            top = H + (d / 2 + .10 - abs(a - cz)) * math.tan(math.radians(pitch)) - .05 if side in ("left", "right") else H
            lo = 0.02 + .03 * q.random()
            c = col * (.80 + .36 * q.random())
            bits = [(lo, top)]
            if skip and skip[0] < a < skip[1]:
                bits = [(2.05, top)] if side == "front" else [(lo, 1.05), (1.65, top)]
            for y0, y1 in bits:
                s = ((a1 - a0) / n - .006, y1 - y0, .030) if side in ("back", "front") else (.030, y1 - y0, (a1 - a0) / n - .006)
                at = (a, (y0 + y1) / 2, fix) if side in ("back", "front") else (fix, (y0 + y1) / 2, a)
                p.box(at, s, "wood", c, 0, skip=("-y", "+y"))
    for x in (x0, x1):
        for z in (z0, z1):
            p.box((x, H / 2, z), (.12, H, .12), "wood", (255, 244, 226), .012)
    for y in (.5, 1.75):
        p.box((cx, y, z0 + .05), (w - .1, .09, .06), "wood", (160, 127, 95), 0)
        for x, s in ((x0, 1), (x1, -1)):
            p.box((x + s * .05, y, cz), (.06, .09, d - .1), "wood", (160, 127, 95), 0)
    gable_roof(m, p, x0 - .3, x1 + .3, z0 - .3, z1 + .35, H - .02, pitch, "roof", (96, 120, 160), (255, 244, 226), gutters=None, thick=.06)
    p.panel((x0, .012, z0), (w, 0, 0), (0, 0, d), (0, 1, 0), "soil", (184, 157, 121), step=.9)
    for a, b in ((x0, cx - .75), (cx + .55, x1)):
        m.solid(((a + b) / 2, H / 2, z1), (b - a, H, .06), tag="Wall")
    m.solid((cx, H / 2, z0), (w, H, .06), tag="Wall")
    for x in (x0, x1):
        m.solid((x, H / 2, cz), (.06, H, d), tag="Wall")
    dr = m.part("shed_door", (cx - .75, 0, z1 + .04))
    dr.push((cx - .75, 0, z1 + .04), yaw=-108)
    for i in range(6):
        dr.box((.107 + i * .215, 1.03, 0), (.208, 1.98, .024), "wood", col * (.86 + .3 * q.random()), 0)
    for y in (.35, 1.70):
        dr.box((.65, y, -.030), (1.26, .14, .034), "wood", (255, 244, 226), .008); dr.box((.22, y, .016), (.44, .035, .005), "iron", BLACK, 0)
    board(dr, (.10, .38, -.025), (1.20, 1.66, -.025), .13, .032, "wood", (255, 244, 226), .008)
    dr.pop()
    # inside: bench, sacks, crates, tools leaning in the corner
    g.box((x1 - .45, .85, cz), (.70, .05, 2.6), "wood", (184, 137, 88), .006)
    for z in (cz - 1.15, cz + 1.15):
        for dx in (-.70, -.20):
            g.box((x1 + dx, .42, z), (.07, .84, .07), "wood", (166, 124, 82), 0)
    m.solid((x1 - .45, .44, cz), (.70, .88, 2.6), tag="bench")
    for i, (z, c) in enumerate(((cz - .8, (203, 78, 41)), (cz - .55, (124, 180, 157)), (cz - .30, (223, 179, 77)))):
        pot_plant(g, (x1 - .40, .875, z), .055, .10, (0, 7, 8)[i], .14, c, n=4)
    g.lathe([(0, 0), (.09, 0), (.10, .17), (.095, .17), (.085, .01), (0, .01)], "metal", STEEL, at=(x1 - .45, .875, cz + .7), n=16)
    for i, (x, z) in enumerate(((x0 + .40, z0 + .40), (x0 + .90, z0 + .38), (x0 + .45, z0 + .85))):
        sack(g, (x, 0, z), (211, 181, 126), (.44, .56, .32), ((184, 114, 51), (223, 185, 97), (203, 131, 53))[i], 15 * i)
    m.solid((x0 + .6, .28, z0 + .5), (.95, .56, .8), tag="sacks")
    for i, k in enumerate(("hoe", "spade", "rake", "fork")):
        x = x0 + 1.75 + i * .22
        b, t = np.array([x, .10, z0 + .42]), np.array([x + .03, 1.50, z0 + .12])
        g.tube([b, t], .015, "wood", (204, 155, 96), n=6)
        if k in ("spade", "hoe"):
            g.box(b + (0, .05 if k == "spade" else 0, .0), (.17, .26, .008) if k == "spade" else (.15, .012, .13), "iron", (132, 123, 113), 0, pitch=-12)
        else:
            g.box(b, (.30 if k == "rake" else .18, .02, .02), "iron", (132, 123, 113), 0)
            for j in range(9 if k == "rake" else 4):
                o = (j / (8 if k == "rake" else 3) - .5) * (.28 if k == "rake" else .17)
                g.tube([b + (o, 0, 0), b + ((o, -.07, .02) if k == "rake" else (o, -.10, .03))], .004, "iron", (132, 123, 113), n=4)
    crate(g, (cx - .2, 0, z0 + .32), (.52, .27, .36), (204, 155, 90), 4)
    pendant(m, "lamp_shed", (cx, H - .05, cz + .2), .35, .13, (100, 136, 120))


def yard(m, p, g):
    """Compost, water butt, wheelbarrow, scarecrow, trough, straw."""
    q = np.random.default_rng(17)
    # compost bays from old boards
    for x in (4.6, 6.0, 7.4):
        for y in (.12, .34, .56, .78):
            g.box((x, y, -12.9), (.03, .18, 1.3), "wood", np.array(OLD) * (.85 + .3 * q.random()), 0)
    for x in (5.3, 6.7):
        for y in (.12, .34, .56, .78):
            g.box((x, y, -13.5), (1.4, .18, .03), "wood", np.array(OLD) * (.85 + .3 * q.random()), 0)
    for i, (x, h) in enumerate(((5.3, .62), (6.7, .36))):
        g.ball((x, .04, -12.95), (.68, h, .62), "soil", (146, 116, 74) if i else (168, 144, 88), 16, 8, shape=lambda t, a: 1 + .10 * math.sin(3 * t + a * 4))
        for k in range(12):
            a = k * 2.4
            g.card((x + .4 * math.cos(a) * q.random(), h * .85, -12.95 + .35 * math.sin(a) * q.random()), (math.cos(a), .25, math.sin(a)), .16, .18, "plants", cell(13 if k % 2 else 0), (0, 1, 0))
    m.solid((6.0, .42, -12.9), (2.9, .84, 1.35), tag="compost")
    barrel(m, g, (7.6, 0, -9.0), .28, .88, (101, 138, 153))
    wheelbarrow(m, g, (6.6, 0, -8.2), 35)
    scarecrow(m, g, (3.4, 0, 6.0))
    trough = (12.6, 0, 3.0)
    for s in (-1, 1):
        g.box((trough[0] + s * .27, .30, trough[2]), (.07, .42, 1.9), "stone", (194, 184, 165), .015); g.box((trough[0], .30, trough[2] + s * .92), (.5, .42, .07), "stone", (194, 184, 165), .015)
    g.box((trough[0], .12, trough[2]), (.60, .10, 1.9), "stone", (184, 174, 154), .012); g.panel((trough[0] - .24, .43, trough[2] - .9), (.48, 0, 0), (0, 0, 1.8), (0, 1, 0), "water", None, step=9)
    m.solid((trough[0], .27, trough[2]), (.62, .54, 1.95), tag="trough")
    for i, (x, y, z, yaw) in enumerate(((12.4, .24, 8.2, 4), (12.5, .24, 9.35, -5), (12.45, .72, 8.8, 88))):
        g.pillow((x, y, z), (.52, .46, 1.0) if i < 2 else (.52, .46, 1.0), "weave", (227, 187, 88), yaw=yaw, power=12, nu=20, nv=6)
    m.solid((12.45, .48, 8.8), (.7, .96, 2.2), tag="straw")
    crate(g, (3.2, 0, -3.0), (.52, .27, .36), (204, 155, 90), 12); basket(g, (3.4, 0, -4.1), .22, .24, 20, True)
    m.solid((3.2, .14, -3.0), (.54, .28, .4), tag="crate")


def wheelbarrow(m, g, at, yaw):
    g.push(at, yaw=yaw)
    c = (40, 160, 154)
    pts = [(-.42, .62, .30), (.50, .56, .26), (.22, .30, .18), (-.28, .30, .20)]
    for s in (-1, 1):
        q = [(x, y, z * s) for x, y, z in pts]
        for f in (1, -1):
            g.add(q, [(0, .3 * f, s * f)] * 4, [(0, 0), (1, 0), (.8, .5), (.2, .5)], [[0, 1, 2, 3]], "iron", tint("iron", c))
    for a, b, n in ((0, 3, (-1, .5, 0)), (1, 2, (1, .5, 0)), (3, 2, (0, -1, 0))):
        q = [pts[a], pts[b], (pts[b][0], pts[b][1], -pts[b][2]), (pts[a][0], pts[a][1], -pts[a][2])]
        for f in (1, -1):
            g.add(q, [np.array(n) * f] * 4, [(0, 0), (.5, 0), (.5, .5), (0, .5)], [[0, 1, 2, 3]], "iron", tint("iron", c))
    for s in (-1, 1):
        g.tube([(-1.05, .60, s * .30), (-.45, .42, s * .24), (.30, .27, s * .15), (.68, .20, s * .06)], .018, "wood", (184, 127, 71), n=6)
        g.tube([(-.30, .34, s * .22), (-.38, 0, s * .27)], .015, "iron", (66, 64, 82), n=5)
    g.tube([(.68 + .19 * math.cos(t), .20 + .19 * math.sin(t), 0) for t in np.linspace(0, 6.2832, 19)], .030, "plain", (66, 64, 82), n=6, ends=False)
    g.cyl((.68, .20, -.05), (.68, .20, .05), .10, "iron", (176, 166, 153), n=14)
    g.ball((0, .47, 0), (.36, .13, .19), "soil", (153, 124, 83), 14, 6)
    g.pop()
    m.solid((at[0], .32, at[2]), (1.4, .64, .62), yaw=yaw, tag="barrow")


def scarecrow(m, g, at):
    g.push(at, yaw=-25)
    g.cyl((0, -.1, 0), (0, 1.75, 0), .035, "wood", OLD, n=7); g.cyl((-.72, 1.32, 0), (.72, 1.36, 0), .025, "wood", OLD, n=6)
    g.pillow((0, 1.08, 0), (.46, .66, .24), "cloth", (184, 75, 38), power=3, nu=16, nv=6)
    for s in (-1, 1):
        g.tube([(s * .16, 1.30, 0), (s * .42, 1.33, 0), (s * .66, 1.27, .02)], [.09, .075, .085], "cloth", (184, 75, 38), n=8)
        for k in range(4):
            g.card((s * .66, 1.27, .02), (s, (k - 1.5) * .25, (k % 2 - .5) * .4), .14, .22, "plants", cell(13), (0, .5, 1))
    g.ball((0, 1.62, 0), (.125, .150, .125), "weave", (229, 197, 131), 14, 9)
    g.lathe([(.25, 0), (.14, .02), (.125, .03), (.115, .13), (0, .15)], "weave", (203, 147, 60), at=(0, 1.70, 0), n=16, rot=turn(0, 6, 5)); g.lathe([(.25, -.002), (.12, .016)][::-1], "weave", (160, 113, 48), at=(0, 1.70, 0), n=16, rot=turn(0, 6, 5))
    for s in (-1, 1):
        g.ball((s * .045, 1.64, .112), .014, "gloss", (76, 70, 64), 7, 5)
    g.pop()
    m.solid((at[0], .9, at[2]), (.2, 1.8, .2), tag="scarecrow")


# --- pond ------------------------------------------------------------------------------------

WATER = -.34        # height of the pond's surface


def depth(x, z):
    """Height of the pond's ground: level at the edges, a soft bank, about two metres deep in the middle."""
    a = math.atan2(z, x)
    r = math.hypot(x, z) / (9.6 + .75 * math.sin(2 * a + .6) + .45 * math.sin(3 * a + 2) + .25 * math.sin(5 * a))
    k = min(max((1.13 - r) / .80, 0), 1)
    d = 2.25 * (k * k * (3 - 2 * k)) ** 1.05
    edge = min(1, (12 - max(abs(x), abs(z))) / 1.0)
    lip = .10 * math.exp(-((r - 1.16) / .10) ** 2)
    return -.03 - d + (.05 * _soft((x * .8, 0, z * .9)) + lip) * max(edge, 0)


def pond(m):
    s = m.part("bed")
    n, rings = 84, [0, .22, .42, .58, .70, .80, .88, .95, 1.0, 1.05, 1.12, 1.22, 9]
    shore = lambda a: 9.6 + .75 * math.sin(2 * a + .6) + .45 * math.sin(3 * a + 2) + .25 * math.sin(5 * a)
    slope = lambda x, z: np.array([(depth(x - .2, z) - depth(x + .2, z)) / .4, 1, (depth(x, z - .2) - depth(x, z + .2)) / .4])

    def spot(i, r):
        a = i / n * 2 * math.pi
        box = 12 / max(abs(math.cos(a)), abs(math.sin(a)))
        d = box if r == 9 else min(shore(a) * (r + (.035 * _soft((i * 1.9, 0, 3)) if .9 < r < 1.1 else 0)), box * (.90 + .08 * (r - 1)))
        return d * math.cos(a), d * math.sin(a)
    for mat, lo, hi in (("soil", 0, 9), ("grass", 9, 12), ("trail_gravel", 7, 10)):      # bare earth up to the shore, grass from there out, and sand along the line, thinning into the grass
        P, N, UV, C, F = [], [], [], [], []
        for r in rings[lo:hi + 1]:
            for i in range(n):
                x, z = spot(i, r)
                y = depth(x, z)
                k = 1 - .10 * _soft((x * .5, 0, z * .5))
                if mat == "trail_gravel":
                    s.fade.append((s.count + len(P), np.array([(1, 1, .75, 0)[rings.index(r) - 7]])))
                P.append((x, y + (.012 if mat == "trail_gravel" else 0), z)); N.append(slope(x, z)); UV.append((x / (3.0 if mat == "grass" else 2.4), z / (3.0 if mat == "grass" else 2.4)))
                C.append(tint("gravel", (236, 212, 160)) * (1 if y > WATER else .8) if mat == "trail_gravel" else tone(x - 64, z) * (.84 if r < 1.06 else 1) if mat == "grass" else np.array([.95, .90, .78]) * k * (.60 if y < WATER else .80))
        for r in range(hi - lo):
            F += [[r * n + i, r * n + (i + 1) % n, (r + 1) * n + (i + 1) % n, (r + 1) * n + i] for i in range(n)]
        s.add(P, N, UV, F, mat, np.array(C))
    s.shade = False
    w = m.part("pond_water", (0, WATER, 0), shade=False)
    rows, n2 = (0, .45, .72, .84, .92, .98, 1.05), 56           # finer towards the shore; the colour says how shallow it is there
    P = [(shore(i / n2 * 2 * math.pi) * r * math.cos(i / n2 * 2 * math.pi), WATER, shore(i / n2 * 2 * math.pi) * r * math.sin(i / n2 * 2 * math.pi)) for r in rows for i in range(n2)]
    F = [[r * n2 + i, r * n2 + (i + 1) % n2, (r + 1) * n2 + (i + 1) % n2, (r + 1) * n2 + i] for r in range(len(rows) - 1) for i in range(n2)]
    w.add(P, [(0, 1, 0)] * len(P), [(q_[0] / 3, q_[2] / 3) for q_ in P], F, "pond", np.array([[np.clip(1 - (WATER - depth(q_[0], q_[2])) / .45, 0, 1)] * 3 for q_ in P]))
    jetty(m)
    v = m.part("plants", shade=False)
    q = np.random.default_rng(23)
    edge = lambda a: next(r for r in np.arange(5, 11.5, .05) if depth(r * math.cos(a), r * math.sin(a)) > WATER - .10)
    for lo, hi, k in ((1.2, 2.5, 30), (3.0, 4.2, 26), (4.6, 5.3, 14), (.62, .80, 5)):
        for i in range(k):
            a = lo + (hi - lo) * q.random()
            r = edge(a) - .7 + 1.1 * q.random()
            x, z = r * math.cos(a), r * math.sin(a)
            y, h = depth(x, z), .95 + .75 * q.random()
            for t in range(2):
                b = q.random() * 6.28
                v.card((x, y - .02, z), (.12 * math.cos(b), 1, .12 * math.sin(b)), .70, h + .3, "plants", cell(1), (0, 1, .3), rows=2, bend=.10, up=(-math.sin(b), 0, math.cos(b)), col=np.array([.80, .92, .62]) * (.75 + .3 * q.random()))
            if q.random() < .34:
                b = q.random() * 6.28
                top = np.array([x + .10 * math.cos(b), y + h + .25, z + .10 * math.sin(b)])
                v.tube([(x, y, z), top], .0045, "plain", (154, 180, 74), n=4); v.cyl(top - (0, .02, 0), top + (.004, .13, 0), .026, "cloth", (156, 92, 52), n=8)
    pads(m, q, edge)
    for i in range(16):         # stones along the bank
        a = q.random() * 6.28
        if abs(math.sin(a)) < .28 and math.cos(a) > 0:
            continue
        r = edge(a) + .45 * q.random()
        x, z, k = r * math.cos(a), r * math.sin(a), .12 + .20 * q.random()
        v.ball((x, depth(x, z) + k * .10, z), (k * 1.2, k * .7, k), "stone", (232, 218, 196), 11, 7, shape=lambda t, h, i=i: 1 + .13 * math.sin(2 * t + i) + .10 * math.sin(3 * t + h * 3 + i), rot=turn(q.random() * 360))
    b = m.part("bench_1", (10, 0, -5))
    bench(m, b, (10, depth(10, -5) + .02, -5), -63, 1.6, (184, 141, 94))
    m.note(walk_on=["bed"], ends={"plants": 60.0, "pads": 60.0, "bench": 45.0}, no_shadow=["bed", "pads", "plants", "pond_water"], meta={"water_height": WATER, "deepest": 2.25})
    m.info.setdefault("points", {}).update({"jetty_end": [5.1, .10, 0], "bank_1": [9, round(depth(9, 4), 3), 4], "bench_1_sit": [10, .47, -5], "swim": [0, WATER, 0]})


def jetty(m):
    j = m.part("jetty", (7.6, 0, 0))
    x0, x1, w, y = 4.7, 10.7, 1.35, .10
    q = j.rng
    n = int((x1 - x0) / .24)
    for i in range(n):
        x = x0 + (i + .5) * (x1 - x0) / n
        j.box((x, y - .018 + .006 * q.random(), (q.random() - .5) * .04), (.222, .036, w + .05 * q.random()), "wood", np.array((228, 178, 120)) * (.86 + .22 * q.random()), .010, yaw=(q.random() - .5) * 1.6)
    for s in (-1, 1):
        j.box(((x0 + x1) / 2, y - .10, s * (w / 2 - .14)), (x1 - x0, .13, .07), "wood", (196, 140, 88), 0)
        for x in (4.95, 6.7, 8.45):
            top = y + (.62 if x < 5 else .22)
            j.cyl((x, depth(x, s * .7) - .1, s * (w / 2 + .03)), (x, top, s * (w / 2 + .03)), .060, "wood", (153, 124, 90), n=9)
            m.solid((x, 0, s * (w / 2 + .03)), (.12, 2 * top, .12), tag="Post")
    j.tube([(4.95, y + .52, -.70), (5.0, y + .33, -.2), (5.0, y + .33, .25), (4.95, y + .52, .70)], .012, "weave", (212, 182, 119), n=5)
    m.solid(((x0 + x1) / 2, y - .06, 0), (x1 - x0, .12, w), tag="Deck")


def pads(m, q, edge):
    """Lily pads: round leaves with a notch, a few pale flowers."""
    p = m.part("pads", (0, WATER, 0), shade=False)
    y = WATER + .012
    for cx, cz, n, r0 in ((-4.6, 4.2, 22, 1.7), (-5.2, -3.6, 16, 1.4), (1.2, 6.4, 13, 1.2)):
        for i in range(n):
            a, d = i * 2.4, r0 * math.sqrt((i + .5) / n)
            x, z, r, b = cx + d * math.cos(a), cz + d * math.sin(a) * .8, .17 + .14 * q.random(), q.random() * 6.28
            t = np.linspace(.22, 6.06, 11)
            col = tint("plain", np.array((104, 190, 84)) * (.85 + .25 * q.random()))
            h = y + .004 * (i % 3)
            p.add([(x, h, z)] + [(x + r * math.cos(b + k), h + .006, z + r * math.sin(b + k)) for k in t], [(0, 1, 0)] * 12, [(0, 0)] * 12, [[0, k + 1, k + 2] for k in range(10)], "plain", np.array([col * .72] + [col] * 11))
            if i % 6 == 2:
                for ring, (rr, up) in enumerate(((.120, .45), (.085, 1.0))):
                    for k in range(7):
                        e = k * .8976 + ring * .4
                        o = np.array([math.cos(e), 0, math.sin(e)]); u = np.array([-math.sin(e), 0, math.cos(e)])
                        c = np.array([x + .03, h + .012, z])
                        for f in (1, -1):
                            p.add([c, c + o * rr * .6 + u * .034 + (0, rr * up * .6, 0), c + o * rr + (0, rr * up, 0), c + o * rr * .6 - u * .034 + (0, rr * up * .6, 0)], [(-o + (0, 1, 0)) * f] * 4, [(0, 0)] * 4, [[0, 1, 2, 3]], "plain", tint("plain", (255, 170, 200)))


# --- green -----------------------------------------------------------------------------------

def green(m):
    """A patch of common ground: worn grass, two plain goals, two benches. Its big tree is placed with the others."""
    from ground import turf
    turf(m.part("turf", shade=False), -12, 12, -10, 10, spot=(-22, 32))
    for n, s in ((1, -1), (2, 1)):
        goal(m, n, (s * 9.6, 0, 2.2), 90 * -s)
    for n, x in ((1, -9), (2, 9)):
        b = m.part(f"bench_{n}", (x, 0, -8))
        bench(m, b, (x, 0, -8), 0, 1.7)
        m.info.setdefault("points", {})[f"bench_{n}_sit"] = [x, .46, -7.95]
    m.info["points"].update({"tree": [-6.5, 0, 6.6], "kick_off": [0, 0, 2.2]})
    m.note(ends={"goal": 90.0, "goal_1_net": 45.0, "goal_2_net": 45.0, "bench": 45.0}, no_shadow=["turf", "goal_1_net", "goal_2_net"])


def goal(m, n, at, yaw):
    """Wooden posts, painted and scuffed; a net of thin cords. It opens towards +Z before turning."""
    g = m.part(f"goal_{n}", at)
    g.push(at, yaw=yaw)
    w, h, d = 3.0, 1.95, .95
    for s in (-1, 1):
        g.cyl((s * w / 2, -.05, 0), (s * w / 2, h, 0), .060, "paint", (255, 252, 244), n=12)
        g.cyl((s * w / 2, .02, -d), (s * w / 2, h, -.02), .018, "paint", (255, 247, 232), n=6); g.cyl((s * w / 2, .03, 0), (s * w / 2, .03, -d), .018, "paint", (255, 247, 232), n=6)
    g.cyl((-w / 2 - .045, h, 0), (w / 2 + .045, h, 0), .060, "paint", (255, 252, 244), n=12); g.cyl((-w / 2, .03, -d), (w / 2, .03, -d), .018, "paint", (255, 247, 232), n=6)
    net = m.part(f"goal_{n}_net", at, f"goal_{n}", shade=False)
    net.push(at, yaw=yaw)
    face = lambda u, v: np.array([(u - .5) * w, h * v + .03 * (1 - v), -d * (1 - v) - .10 * math.sin(v * 3.14) * math.sin(u * 3.14)])
    c = (255, 247, 232)
    for i in range(13):
        net.tube([face(i / 12, v) for v in np.linspace(0, 1, 6)], .0055, "plain", c, n=3, ends=False)
    for j in range(1, 9):
        net.tube([face(u, j / 9) for u in np.linspace(0, 1, 7)], .0055, "plain", c, n=3, ends=False)
    for s in (-1, 1):
        for k in range(1, 6):
            z = -d * k / 6
            net.tube([(s * w / 2, .03, z), (s * w / 2, h * (1 + z / d), z)], .005, "plain", c, n=3, ends=False); net.tube([(s * w / 2, h * k / 6, 0), (s * w / 2, h * k / 6, -d * (1 - k / 6))], .005, "plain", c, n=3, ends=False)
    net.pop(); g.pop()
    r = turn(yaw)
    for s in (-1, 1):
        m.solid(r @ np.array([s * w / 2, h / 2, 0]) + at, (.10, h, .10), tag="Post")
    m.solid(r @ np.array([0, h, 0]) + at, (w, .09, .09), yaw=yaw, tag="Bar")
    m.solid(r @ np.array([0, h * .45, -d * .62]) + at, (w, h * 1.05, .06), yaw=yaw, pitch=26, tag="Net")


# --- cemetery --------------------------------------------------------------------------------

def cemetery(m):
    """A quiet walled lawn. Headstones and mounds are separate props, set out by scatter.json."""
    from ground import turf
    x1, zf, zb, h = 7.7, 6.75, -6.75, .85
    s = m.part("wall")
    q = s.rng

    def run(a, b):
        a, b = np.array([a[0], 0, a[1]], float), np.array([b[0], 0, b[1]], float)
        L = np.linalg.norm(b - a)
        yaw = -math.degrees(math.atan2(b[2] - a[2], b[0] - a[0]))
        s.push((a + b) / 2, yaw=yaw)
        for sg in (1, -1):
            s.panel((-L / 2, -.2, sg * .16), (L, 0, 0), (0, h + .2, 0), (0, 0, sg), "stone", (236, 220, 192), step=.7, lines_v=(.2, .35, .6), damp=.45, wear=.10)
        n = round(L / .55)
        for i in range(n):
            s.box((-L / 2 + L * (i + .5) / n, h + .035, 0), (L / n - .006, .08 + .012 * q.random(), .44), "stone", np.array((252, 238, 212)) * (.92 + .12 * q.random()), .026)
        s.pop()
        side = abs(abs(yaw) - 90) < 1
        c = (a + b) / 2
        m.solid((c[0], (h + .08) / 2, c[2]), (.34, h + .08, L) if side else (L, h + .08, .34), tag="Wall")
    run((-x1, zf), (-.95, zf)); run((.95, zf), (x1, zf)); run((x1, zf), (x1, zb)); run((x1, zb), (-x1, zb)); run((-x1, zb), (-x1, zf))
    for x in (-x1, x1, -.95, .95):
        for z in ((zf, zb) if abs(x) > 1 else (zf,)):
            t = 1.35 if abs(x) < 1 else 1.05
            s.box((x, t / 2 - .1, z), (.46, t + .2, .46), "stone", (240, 224, 198), .034); s.box((x, t + .05, z), (.56, .10, .56), "stone", (254, 242, 218), .034)
            m.solid((x, t / 2, z), (.46, t + .1, .46), tag="Pillar")
    for i, sg in enumerate((-1, 1), 1):
        g = m.part(f"gate_{i}", (sg * .72, 0, zf))
        g.push((sg * .72, 0, zf), yaw=0 if sg < 0 else 180)
        g.push((0, 0, 0), yaw=82 * sg * 1.0 if sg < 0 else 82)
        for y in (.14, .55, .98):
            g.box((.345, y, 0), (.67, .030, .016), "iron", (85, 104, 95), 0)
        for k in range(6):
            x = .03 + k * .126
            t = 1.10 + .10 * math.sin(k / 5 * 3.14)
            g.cyl((x, .06, 0), (x, t, 0), .008, "iron", (85, 104, 95), n=6)
            g.ball((x, t + .012, 0), .015, "iron", (85, 104, 95), 6, 4)
        g.pop(); g.pop()
    b = m.part("bench_1", (-6, 0, 5))
    bench(m, b, (-6, 0, 5), 118, 1.5, (184, 154, 114), "stone")
    turf(m.part("turf", shade=False), -x1 - .3, x1 + .3, zb - .25, zf + .25, quiet=True, spot=(44, -26))
    w = m.part("walk", shade=False)
    path_patch(w, [(0, 7.0), (0, 4.5), (.1, 1), (0, -3.6)], 1.25, "gravel", (244, 220, 170), .012, 2, (.2, 1.4))
    m.info.setdefault("points", {}).update({"bench_1_sit": [-5.95, .46, 4.98]})
    r = 0
    for z in (2.2, -1.2, -4.6):         # where graves can go, facing the walk
        for x in (-5.6, -3.9, -2.2, 2.2, 3.9, 5.6):
            r += 1
            m.info["points"][f"grave_{r}"] = [x, 0, z]


def build(name):
    m = Model(name)
    globals()[name](m)
    m.light = {"clinic": dict(near=.9, far=7, rays=40, strength=.85, room=.35, ground=True)}.get(name, dict(near=.7, far=4, rays=32, strength=.8, room=0, ground=True))
    return m
