"""The player's home: warm plaster on a brick foot, a full kitchen, two beds, a small washroom."""
import math
import numpy as np
from decor import *
from furniture import *
from goods import on_shelf
from kit import Model, cell, turn
from merge import indoors
from shell import Wall, ceiling, far_shell, floor, gable_roof, partition

NAMES = ["home"]
X0, X1, Z0, Z1, H, T = -5.6, 5.6, -4.86, 4.58, 2.5, .24      # outside faces of the walls
CREAM, SAGE, OUT, TRIM, ROOF = (255, 226, 184), (47, 150, 144), (255, 208, 118), (47, 143, 138), (226, 98, 62)
FRAME, RED, BLUE, ORANGE = (255, 247, 230), (236, 92, 66), (96, 170, 214), (238, 142, 58)
WASHROOM = (3.0, 1.45)      # its inner corner


def build(_name="home"):
    m = Model("home")
    out, inn, glass = m.part("shell"), m.part("in_walls"), m.part("glass", shade=False)
    ix0, ix1, iz0, iz1 = X0 + T, X1 - T, Z0 + T, Z1 - T
    walls = outer_walls(m, out, inn, glass)
    slopes = gable_roof(m, out, -6, 6, -5, 5, H - .02, 25, "roof", ROOF, FRAME, (206, 82, 54), gutters=((255, 244, 222), .06, .955, .16, .44))
    far = far_shell(m, [(w, "plaster", OUT) for w in walls], slopes)
    top = H + 5 * math.tan(math.radians(25))
    ch = m.part("chimney")        # without a shadow: it made a dark square on the roof
    for p in (ch, far):
        p.box((-3.5, top - .20, -1.35), (.72, 1.62, .66), "brick", None, .03, roll=2.5)
    ch.box((-3.5, top + .60, -1.35), (.90, .16, .84), "concrete", (250, 232, 200), .03, roll=2.5)
    ch.lathe([(.17, 0), (.19, .02), (.155, .28), (.19, .30), (.195, .36), (.15, .37), (.12, .30), (.12, .05)], "plaster", (214, 112, 72), at=(-3.52, top + .66, -1.35), n=16)
    wx, wz = WASHROOM
    floor(inn, ix0, wx, iz0, iz1)
    floor(inn, wx, ix1, iz0, wz)
    floor(inn, wx, ix1, wz, iz1, "tile", (250, 226, 190))
    ceiling(inn, ix0, ix1, iz0, iz1, H, beams=6)
    kitchen(m, iz0)
    living(m, ix0, iz1)
    sleeping(m, ix1, iz0)
    wash(m, ix1, iz1)
    outside(m, out)
    m.wobble(["shell", "chimney", "glass", "home_far"])
    indoors(m, 70.0)
    m.info["no_shadow"].append("chimney")
    m.note(probe={"at": [0, 1.25, -.1], "size": [ix1 - ix0 + .1, H + .1, iz1 - iz0 + .1]})
    return m


def outer_walls(m, out, inn, glass):
    pitch = math.tan(math.radians(25))
    gable = lambda a: H - .04 + (5.0 - abs(a - .14)) * pitch
    gable2 = lambda a: H - .04 + (5.0 - abs(a + .14)) * pitch
    mid = (Z0 + Z1) / 2
    front, back = Wall(m, "+z", (0, 0, Z1), X1 - X0, H, T), Wall(m, "-z", (0, 0, Z0), X1 - X0, H, T)
    right, left = Wall(m, "+x", (X1, 0, mid), Z1 - Z0, H, T, gable2), Wall(m, "-x", (X0, 0, mid), Z1 - Z0, H, T, gable)
    front.door(out, "door", 0, 1.04, 2.06, (234, 90, 50), frame=FRAME, trim=FRAME, style="panel", window=True, handle=(255, 206, 96))
    front.window(out, glass, -2.9, 1.5, .85, 2.05, FRAME, (2, 2), trim=FRAME, shutters=TRIM, drapes=(RED, .12), inn=inn)
    front.window(out, glass, 1.95, .9, .95, 2.05, FRAME, (2, 2), trim=FRAME, shutters=TRIM, drapes=(RED, .12), inn=inn)
    front.window(out, glass, 4.2, .6, 1.45, 2.05, FRAME, (1, 1), trim=FRAME, inn=inn)
    back.window(out, glass, -.5, 1.15, 1.22, 2.04, FRAME, (2, 2), trim=FRAME, inn=inn)       # over the sink
    for a, shut in ((mid + 3.5 - 2 * mid - .0, .3), (mid - 2 * mid + .02 + .0, .1)):       # over the beds
        right.window(out, glass, a, .8, 1.25, 2.05, FRAME, (2, 2), trim=FRAME, shutters=TRIM, drapes=(BLUE, shut), inn=inn)
    left.window(out, glass, 1.5, 1.3, .9, 2.05, FRAME, (2, 2), trim=FRAME, shutters=TRIM, drapes=(RED, .15), inn=inn)
    walls = (front, back, right, left)
    for w in walls:
        w.build(out, inn, "plaster", OUT, colour_in=CREAM, base=("brick", None, .44, .06), step=.80)
        w.solids()
    return walls


def kitchen(m, iz0):
    z = iz0 + .33                       # middle of the units
    k, c = m.part("in_kitchen"), m.part("counter", (-1.5, 0, z))
    stove(m, -3.5, z + .02, colour=(255, 246, 228))
    cupboard(c, -4.75, -3.82, z, SAGE, 2, 1, colour2=ORANGE)
    cupboard(c, -3.18, -.02, z, SAGE, 4, 1, colour2=ORANGE)
    cupboard(k, -.02, 1.02, z, SAGE, 2, 0, colour2=ORANGE)
    cupboard(k, 1.02, 1.62, z, SAGE, 1, 3, colour2=ORANGE)
    worktop(c, -4.77, -3.815, iz0, iz0 + .64)
    worktop(c, -3.185, .10, iz0, iz0 + .64)
    worktop(c, .10, 1.65, iz0, iz0 + .64, hole=(.12, .88, iz0 + .16, iz0 + .56))
    sink(m, .5, z + .015, w=.72, d=.36)
    m.solid((-4.29, .45, z), (.95, .9, .62), tag="counter")
    m.solid((-.77, .45, z), (4.83, .9, .62), tag="counter")
    # tiles behind: mostly white, some mustard, a green top row
    for i, x in enumerate(np.arange(-4.725, 1.62, .15)):
        for j in range(3):
            col = SAGE if j == 2 else (250, 190, 74) if (i * 7 + j * 5) % 11 == 0 else (255, 249, 236)
            if not (-.02 < x < 1.06 and j == 2):
                glazed(k, (x, .975 + j * .15, iz0 + .010), col)
    s = m.part("shelf", (-3.0, 1.66, iz0))
    shelf(s, (-2.55, 1.66, iz0), 1.75, .26, WOOD)
    shelf(s, (-2.55, 2.06, iz0), 1.75, .22, WOOD)
    shelf(k, (-4.55, 1.66, iz0), .62, .18, WOOD)
    pts = m.info.setdefault("points", {})
    for i in range(6):
        pts[f"shelf_slot_{i + 1}"] = [-3.25 + (i % 3) * .55, 1.66 if i < 3 else 2.06, iz0 + .12]
    pts["counter_top"] = [-1.5, .90, z]
    on_shelf(m, [f"shelf_slot_{i}" for i in range(1, 7)], ("pot", "bowls", "jars", "jars", "pot", "bottles"))
    for i, (x, col, lv) in enumerate([(-4.76, (255, 240, 206), .8), (-4.64, (240, 150, 60), .7), (-4.52, (150, 80, 48), .8), (-4.41, (250, 206, 90), .6)]):
        jar(m.part("goods_shelf"), (x, 1.66, iz0 + .09), .054, .13 + .02 * (i % 2), col, level=lv)
    k.cyl((-1.40, 1.50, iz0 + .05), (-.25, 1.50, iz0 + .05), .006, "chrome", n=8)      # rail with utensils
    for i, x in enumerate((-1.3, -1.16, -1.0)):
        k.tube([(x, 1.515, iz0 + .05), (x, 1.50, iz0 + .058), (x, 1.33 - .02 * i, iz0 + .052)], .005, "metal", STEEL, n=6)
        if i == 0:
            k.ball((x, 1.27, iz0 + .055), (.036, .045, .012), "metal", STEEL, 12, 6)
        elif i == 1:
            k.box((x, 1.24, iz0 + .052), (.07, .10, .003), "metal", STEEL, .001)
        else:
            for q in range(5):
                k.tube([(x, 1.30, iz0 + .052), (x + (q - 2) * .012, 1.25, iz0 + .052 + .01 * (q % 2)), (x + (q - 2) * .008, 1.20, iz0 + .052), (x, 1.185, iz0 + .052)], .0014, "chrome", n=3)
    towel(k, (-.55, 1.50, iz0 + .05), .30, .42, None, pattern="stripes")
    pot_plant(k, (1.42, .90, iz0 + .17), .07, .12, 11, .26, n=10)
    bottle(k, (-3.04, .90, iz0 + .10), .032, .27, (240, 196, 60), "gloss", cap=(206, 190, 150))
    k.lathe([(0, 0), (.045, 0), (.052, .06), (.050, .13), (.044, .13), (.046, .06), (.040, .01)], "glaze", (64, 140, 214), at=(-2.88, .90, iz0 + .12), n=18)
    for a, b in ((8, 3), (-7, -5), (2, -9)):
        k.push((-2.88, .91, iz0 + .12), roll=a, pitch=b)
        k.cyl((0, 0, 0), (0, .22, 0), .0055, "wood", WOOD, n=6)
        k.ball((0, .25, 0), (.024, .036, .007), "wood", WOOD, 10, 6)
        k.pop()
    dish_rack(k, (1.16, .90, iz0 + .29))
    calendar(k, (1.35, 1.62, iz0 + .012))
    pendant(m, "lamp_kitchen", (-2.0, H - .001, -2.9), .62, .15, (47, 150, 144))


def dish_rack(k, at):
    k.push(at)
    for q in range(5):
        x = -.12 + q * .058
        k.tube([(x, .012, -.07), (x, .09, -.07), (x, .09, .07), (x, .012, .07)], .002, "chrome", n=5)
    for s in (-1, 1):
        k.cyl((-.14, .012, s * .07), (.14, .012, s * .07), .003, "chrome", n=6)
    for q in (-.09, -.055):
        k.lathe([(0, 0), (.05, 0), (.095, .013), (.098, .016), (.05, .006), (0, .005)], "glaze", (226, 222, 208), at=(q, .112, 0), n=14, rot=turn(0, 0, 82))
    k.pop()


def living(m, ix0, iz1):
    p = m.part("in_living")
    table(m, "table", (-3.3, 0, .15), (1.35, .75, .82), (214, 152, 92), cloth=(255, 236, 200), drawer=True)
    for i, (x, z, yaw, col, soft) in enumerate([(-3.65, .80, 186, WOOD, False), (-2.92, .84, 171, (76, 160, 206), True), (-3.6, -.52, 4, WOOD, False), (-4.30, .15, 90, WOOD, False)], 1):
        chair(m, f"chair_{i}", (x, 0, z), yaw, col, "cloth" if soft else "wood", "sticks" if soft else "slats", paint=soft, fabric=(240, 130, 84))
    m.info["points"]["table_top"] = [-3.3, .754, .15]
    rug(p, (-3.0, 0, 3.05), 1.9, 1.25, "rug", 3)
    rug(p, (-.35, 0, .6), 1.0, 3.6, "rug2", 2)
    sx, sz = -1.05, iz1 - .21        # sideboard by the door
    cupboard(p, sx - .62, sx + .30, sz, (76, 160, 206), 2, 1, top=.80, d=.38, depth_sign=-1)
    p.box((sx - .16, .815, sz), (.98, .03, .42), "wood", WOOD, .005)
    m.solid((sx - .16, .41, sz), (.96, .82, .42), tag="sideboard")
    vase(p, (sx - .45, .83, sz), .05, .17, (255, 236, 196), 2)
    p.lathe([(0, 0), (.055, 0), (.085, .03), (.088, .034), (.055, .008), (0, .007)], "glaze", (232, 110, 66), at=(sx + .10, .83, sz - .02), n=18)
    armchair(m, "in_armchair", (-4.45, 0, 2.75), 62, (72, 160, 132), (250, 186, 72))
    stool(p, (-3.55, 0, 3.85), .46, .19, WOOD)
    radio(p, (-3.55, .46, 3.85), 200)
    basket(p, (-3.72, 0, 2.2), .17, .19)
    for q, c in enumerate([(236, 86, 74), (84, 158, 220), (250, 200, 84)]):
        p.ball((-3.72 + .06 * math.cos(q * 2.1), .16 + .03 * q, 2.2 + .06 * math.sin(q * 2.1)), .062, "cloth", c, 9, 6)
    bookcase(m, p, (ix0, 0, -1.15), (.95, 1.13, .29), 90)
    vase(p, (ix0 + .15, 1.10, -.95))
    pot_plant(p, (ix0 + .15, 1.10, -1.4), .075, .12, 10, .36, (250, 214, 130), n=9)
    picture(p, (ix0 + .01, 1.72, -.95), .34, .34, "portrait", 90, DARK, tilt=.8)
    picture(p, (ix0 + .01, 1.52, 3.35), .28, .28, "sea", 90, WOOD)
    poster(p, (ix0 + .01, 1.45, 3.95), .24, .24, "sun", 90, -2)
    clock(p, (1.28, 1.98, iz1 - .012), .13, 180)
    hooks(p, (.96, 1.60, iz1 - .001), 180)
    coat(p, (1.14, 1.63, iz1 - .06), (64, 118, 184), .86, yaw=180)
    coat(p, (.78, 1.63, iz1 - .06), (240, 170, 62), .72, .36, yaw=180, seed=2)
    shoes(p, (.85, 0, iz1 - .20), (168, 96, 58), 184)
    shoes(p, (1.15, 0, iz1 - .19), (246, 236, 220), 174, .24)
    p.box((0, .008, iz1 - .42), (.92, .014, .52), "weave", (214, 170, 110), .004)
    guitar(p, (2.60, 0, iz1 - .22), 186)
    pendant(m, "lamp_table", (-3.3, H - .001, .15), .78, .19, (240, 104, 64))


def sleeping(m, ix1, iz0):
    p = m.part("in_sleep")
    bed(m, "bed_1", (4.30, 0, -3.50), 1.05, 0, (196, 124, 76), pattern="quilt", pillows=2, extra=(236, 112, 94))       # Rosa
    bed(m, "bed_2", (4.30, 0, -.02), .95, 0, (250, 246, 236), cover=(66, 138, 206), metal=True, messy=1.0)           # the player
    partition(m, p, 3.62, ix1, -2.05, -1.95, H, CREAM)
    nightstand(m, p, (ix1 - .20, 0, -2.66))
    nx, nz = ix1 - .20, -2.66
    for mat, prof in (("jar", [(.031, 0), (.034, .10)]), ("water", [(0, .006), (.028, .006), (.031, .07), (0, .07)])):
        p.lathe(prof, mat, None, at=(nx - .09, .521, nz + .08), n=14)
    for dx, dz, c in ((-.02, .10, (150, 84, 40)), (.05, .07, (210, 206, 196)), (.03, .12, (90, 120, 150))):
        bottle(p, (nx + dx, .521, nz + dz), .018, .085, c, "gloss", .3, cap=(236, 232, 224))
    p.box((nx - .06, .533, nz - .08), (.13, .022, .19), "plain", (124, 58, 54), .003, yaw=14)
    p.box((nx - .06, .549, nz - .08), (.125, .010, .185), "plain", (72, 92, 84), .003, yaw=9)
    shoes(p, (3.52, 0, -2.75), (230, 100, 130), 96, .23)
    picture(p, (4.6, 1.62, iz0 + .01), .26, .26, "bird", 0, WOOD)
    wardrobe(m, "wardrobe", (2.42, 0, iz0 + .30), (.98, 1.92, .54), (198, 128, 78), mirror=True)
    p.box((2.3, 2.02, iz0 + .28), (.50, .17, .36), "plain", (206, 120, 70), .03, yaw=4)      # suitcase
    p.tube([(2.18, 2.105, iz0 + .28), (2.2, 2.135, iz0 + .28), (2.4, 2.135, iz0 + .29), (2.42, 2.105, iz0 + .29)], .008, "plain", DARK, n=6)
    shelf(p, (4.7, 1.62, -1.95), .75, .16, WOOD)
    books(p, (4.52, 1.62, -1.87), .28, .21, 0, "books2", .13)
    p.ball((4.9, 1.662, -1.87), .042, "cloth", (240, 100, 64), 14, 10)
    poster(p, (4.0, 1.42, -1.944), .36, .36, "abstract", 0, 1.5)
    crate(p, (3.62, 0, .92), (.46, .28, .34), (222, 164, 100), -8)
    for i, (c, dx) in enumerate([((92, 160, 214), -.06), ((255, 232, 190), .05), ((236, 92, 74), -.02)]):
        p.pillow((3.62 + dx, .20 + i * .05, .92), (.30, .08, .26), "cloth", c, yaw=-8 + 14 * i, power=4)
    m.solid((3.62, .15, .92), (.46, .3, .34), yaw=-8, tag="crate")
    rug(p, (2.45, 0, -1.6), 1.0, 1.9, "rug2", 0)
    pendant(m, "lamp_bed", (3.1, H - .001, -1.45), .50, .16, (255, 226, 164), "cone")


def wash(m, ix1, iz1):
    """Basin, mirror, tub and towels in the front corner."""
    p, (x0, z0) = m.part("in_wash"), WASHROOM
    side = Wall(m, "-x", (x0, 0, (z0 + iz1) / 2), iz1 - z0, H, .10)
    side.door(p, "in_wash_door", -.72, 1.0, 2.02, (255, 246, 230), hinge=-1, style="panel", frame=(255, 246, 230))
    L = iz1 - z0
    hs = [(a + L / 2, b + L / 2, c, d) for a, b, c, d in side.holes]
    for nz, off, col in ((1, 0, CREAM), (-1, -.10, (206, 238, 230))):
        side.on(p).panel((-L / 2, 0, off), (L, 0, 0), (0, H, 0), (0, 0, nz), "plaster", col, hs, .6, (.1, L - .1), (.1, .35))
        p.pop()
    side.solids()
    for off, n, col in ((0, -1, CREAM), (.10, 1, (206, 238, 230))):
        p.panel((x0, 0, z0 + off), (ix1 - x0, 0, 0), (0, H, 0), (0, 0, n), "plaster", col, step=.6, lines_v=(.1, .35))
    m.solid(((x0 + ix1) / 2, H / 2, z0 + .05), (ix1 - x0, H, .10), tag="Wall")
    teal = (120, 206, 200)
    p.panel((ix1 - .012, 0, z0 + .1), (0, 0, iz1 - z0 - .1), (0, 1.35, 0), (-1, 0, 0), "tile", teal, step=.6)
    p.panel((x0 + .1, 0, iz1 - .012), (ix1 - x0 - .1, 0, 0), (0, 1.35, 0), (0, 0, -1), "tile", teal, step=.6)
    p.box((ix1 - .014, 1.365, (z0 + iz1) / 2 + .05), (.028, .03, iz1 - z0 - .1), "glaze", (47, 150, 144), .006)
    p.box(((x0 + ix1) / 2 + .05, 1.365, iz1 - .014), (ix1 - x0 - .1, .03, .028), "glaze", (47, 150, 144), .006)
    tx, tz, tw, td, th = ix1 - .84, iz1 - .40, 1.62, .70, .56
    for s in (-1, 1):
        p.box((tx, th / 2 + .03, tz + s * (td / 2 - .03)), (tw, th - .06, .06), "glaze", (255, 252, 244), .025)
        p.box((tx + s * (tw / 2 - .03), th / 2 + .03, tz), (.06, th - .06, td - .06), "glaze", (255, 252, 244), .025)
    p.box((tx, .13, tz), (tw - .08, .04, td - .08), "glaze", (255, 252, 244), .01)
    sx = tx + .55
    p.tube([(sx, 1.0, iz1 - .02), (sx, 1.0, iz1 - .12), (sx, .93, iz1 - .15)], .014, "chrome", n=8)
    p.tube([(sx, 1.05, iz1 - .03), (sx, 2.02, iz1 - .03), (sx, 2.06, iz1 - .10), (sx, 2.04, iz1 - .22)], .008, "chrome", n=8)
    p.lathe([(0, .04), (.055, .036), (.055, .03), (.01, 0)][::-1], "chrome", at=(sx, 2.0, iz1 - .24), n=16)
    m.solid((tx, .29, tz), (tw, .58, td), tag="tub")
    b, white = z0 + .10, (255, 252, 244)
    p.push((4.65, 0, b))
    p.lathe([(.05, 0), (.10, 0), (.07, .1), (.06, .6), (.09, .68)], "glaze", white, at=(0, 0, .20), n=18)
    p.lathe([(.08, .66), (.21, .74), (.24, .82), (.235, .835), (.21, .83), (.17, .75), (.03, .71), (0, .71)], "glaze", white, at=(0, 0, .22), n=26, squash=np.array([1.1, 1, .85]))
    p.tube([(0, .82, .05), (0, .92, .055), (0, .95, .10), (0, .925, .15)], .010, "chrome", n=8)
    p.box((0, 1.45, .006), (.47, .61, .010), "wood", WOOD, .004)
    p.box((0, 1.45, .012), (.42, .56, .012), "chrome", None, .004)
    p.pop()
    m.solid((4.65, .42, b + .2), (.5, .84, .42), tag="basin")
    shelf(p, (3.80, 1.40, b), .45, .13, WOOD)
    bottle(p, (3.68, 1.40, b + .06), .026, .17, (84, 190, 150), "gloss", .25)
    bottle(p, (3.78, 1.40, b + .06), .022, .14, (255, 190, 110), "gloss", .25)
    p.cyl((3.53, 1.12, b + .05), (4.08, 1.12, b + .05), .007, "chrome", n=8)
    towel(p, (3.70, 1.12, b + .05), .26, .50, (255, 226, 150))
    towel(p, (3.94, 1.12, b + .05), .18, .36, (240, 112, 88))
    pendant(m, "lamp_wash", (4.1, H - .001, 2.8), .22, .11, (255, 250, 238))


def outside(m, p):
    """Porch, step, pots, logs and the things that gather round a house."""
    z = Z1
    p.box((0, -.10, z + .30), (1.9, .18, .72), "stone", (236, 216, 184), .034)
    for s in (-1, 1):
        p.box((s * .95, 1.18, z + .33), (.14, 2.36, .14), "paint", FRAME, .03)
        p.tube([(s * .95, 1.85, z + .33), (s * .70, 2.20, z + .33)], .034, "paint", FRAME, n=7)
        m.solid((s * .95, 1.2, z + .33), (.09, 2.4, .09), tag="post")
    p.box((0, 2.37, z + .33), (2.3, .15, .15), "paint", FRAME, .03)
    pot_plant(p, (-.78, 0, z + .17), .15, .26, 4, .50, n=10)
    pot_plant(p, (.80, 0, z + .16), .11, .20, 15, .50, (72, 160, 170), n=12)
    p.box((-2.9, .72, z + .10), (1.6, .20, .22), "paint", TRIM, .03)
    p.box((-2.9, .79, z + .10), (1.34, .02, .13), "soil", None, 0)
    flowers_in_box(p, -3.55, -2.25, .78, z + .10)
    logs(p, -4.7, -.02, Z0 - .36, 10, 4)
    m.solid((-3.9, .3, Z0 - .20), (1.9, .62, .34), tag="logs")
    barrel(m, p, (5.28, 0, Z0 - .30))
