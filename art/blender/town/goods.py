"""Goods on show: food on the stalls, jars and pots on the shelves. Each lot is a part of its own whose name begins with `goods_`,
so that the game can hide it when it draws the real stock. models.json lists them."""
import math
import numpy as np
from atlases import FOOD
from furniture import bottle, jar
from kit import cell, tint, turn

SLOT = (.62, .20)       # the inside of one bay of a stall

# name: picture, colour, radii, how many below and on top
LOTS = {
    "tomato": ("tomato", None, (.082, .070, .082)), "onion": ("onion", None, (.080, .072, .080)), "potato": ("potato", None, (.096, .064, .072)),
    "garlic": ("garlic", None, (.070, .064, .070)), "banana": ("banana", None, (.130, .040, .044)), "chilli": ("chilli", None, (.120, .032, .034)), "ginger": ("ginger", None, (.105, .046, .058)),
    "greens": ("greens", None, (.096, .078, .088)), "coconut": ("coconut", None, (.092, .088, .092)), "bread": ("bread", None, (.135, .066, .072)), "bun": ("bread", (255, 226, 180), (.084, .058, .084)),
    "fish": ("fish", None, (.185, .040, .060)), "fillet": ("fish_flesh", None, (.115, .030, .058)), "lemon": (None, (252, 214, 66), (.074, .062, .062)), "orange": (None, (250, 142, 40), (.078, .074, .078)),
    "plum": (None, (150, 66, 140), (.070, .066, .070)), "egg": (None, (250, 224, 190), (.062, .070, .062)),
}
STALLS = {1: ("tomato", "greens", "orange", "onion", "lemon", "potato", "garlic", "plum", "coconut"),
          2: ("bread", "egg", "jars", "bun", "jars", "banana", "jars", "ginger", "bread"),
          3: ("fish", "lemon", "fish", "fillet", "fish", "greens", "fish", "chilli", "fillet")}


def lot(p, at, kind, q, tilt=-14):
    """A generous heap in one bay: a row or two with a few on top."""
    p.push(at, pitch=tilt)
    if kind == "jars":
        for i in range(3):
            jar(p, (-.20 + i * .20, 0, -.02 + .03 * (i % 2)), .074, .13 + .02 * (i % 2), ((240, 150, 60), (190, 60, 70), (250, 206, 90))[i], level=.8)
        p.pop()
        return
    name, colour, r = LOTS[kind]
    skin = cell(FOOD.index(name), inset=.03) if name else None
    r = np.array(r)
    if kind in ("fish", "fillet"):          # bed of ice
        p.box((0, .012, 0), (SLOT[0], .030, SLOT[1]), "gloss", (214, 238, 246), 0, skip=("-y",))
    n = min(6, max(3, round(SLOT[0] / (r[0] * 1.30))))
    gx = (SLOT[0] - r[0] * 1.7) / (n - 1)
    for layer in range(2):
        for i in range(n - layer * 2 - (n > 4) * layer):
            x = -SLOT[0] / 2 + r[0] * .85 + gx * (i + layer * (1.5 if n > 4 else .9)) + (q.random() - .5) * .014
            z = (-1) ** i * max(.095 - r[2], .012) * (1 - .6 * layer)
            y = .012 + r[1] * (.80 + 1.25 * layer)
            piece(p, (x, y, z), r * (.94 + .14 * q.random()), "food" if skin else "gloss", colour if colour is None else np.array(colour) * (.94 + .06 * q.random()), skin,
                  turn((q.random() - .5) * (26 if r[0] > r[2] * 1.3 else 340), (q.random() - .5) * 22, (q.random() - .5) * 22))
    p.pop()


def piece(p, c, r, mat, colour, skin, rot, n=7):
    """One fruit in a heap: a smooth ball without its hidden underside, thirty-odd triangles."""
    rings = ((-.55, .835), (.12, .993), (.72, .694), (1.0, 0))
    P, UV = [], []
    for h, w in rings:
        for k in range(n + 1):
            a = k / n * 2 * math.pi
            P.append((w * math.cos(a), h, w * math.sin(a))); UV.append(skin(k / n, (h + 1) / 2) if skin else (k / n, h))
    P = np.array(P)
    k = n + 1
    F = [[j * k + i, (j + 1) * k + i, (j + 1) * k + i + 1, j * k + i + 1] for j in range(2) for i in range(n)] + [[2 * k + i, 3 * k + i, 2 * k + i + 1] for i in range(n)]
    p.add((P * r) @ rot.T + c, (P / r) @ rot.T, UV, F, mat, tint(mat, colour))


def on_stall(m, n):
    """Fills the nine bays of stall n."""
    p, q = m.part(f"goods_stall_{n}"), np.random.default_rng(40 + n)
    for i, kind in enumerate(STALLS[n], 1):
        lot(p, m.info["points"][f"stall_{n}_slot_{i}"], kind, q)


def pot(p, at, r=.10, h=.12, colour=(214, 84, 58), lid=True):
    """A cooking pot with two ears."""
    x, y, z = at
    prof = [(0, 0), (r * .84, 0), (r * .98, h * .16), (r, h), (r * 1.05, h + .006)]
    prof += [(r * 1.02, h + .014), (r * .60, h + .034), (.016, h + .042), (.016, h + .056), (.028, h + .062), (0, h + .074)] if lid else [(r * .94, h), (r * .92, .02), (0, .012)]
    p.lathe(prof, "glaze", colour, at=at, n=10, crease=50)
    for s in (-1, 1):
        p.tube([(x + s * r * .96, y + h * .78, z - .030), (x + s * (r + .032), y + h * .80, z - .018), (x + s * (r + .032), y + h * .80, z + .018), (x + s * r * .96, y + h * .78, z + .030)], .008, "glaze", colour, n=5, ends=False)


def bowls(p, at, r=.075, n=3, colours=((255, 240, 214), (74, 160, 196), (246, 184, 66))):
    for i in range(n):
        p.lathe([(0, 0), (r * .45, 0), (r * .86, r * .42), (r, r * .74), (r * .94, r * .74), (r * .5, r * .22), (0, r * .18)], "glaze", colours[i % len(colours)], at=(at[0], at[1] + i * r * .34, at[2]), n=10)


def on_shelf(m, names, kinds, name="goods_shelf"):
    """Puts jars, pots and bowls on the marked spots of a shelf. `kinds` runs along the slots."""
    p = m.part(name)
    fills = ((240, 150, 60), (255, 240, 206), (150, 80, 48), (120, 176, 76), (250, 206, 90))
    for i, (slot, kind) in enumerate(zip(names, kinds)):
        x, y, z = m.info["points"][slot]
        if kind == "pot":
            pot(p, (x, y, z), .105, .12, ((214, 84, 58), (56, 140, 160), (240, 176, 70))[i % 3])
        elif kind == "bowls":
            bowls(p, (x, y, z))
        elif kind == "jars":
            for k in range(2):
                jar(p, (x - .07 + .14 * k, y, z - .01 + .02 * k), .052, .13 + .03 * ((i + k) % 2), fills[(i * 2 + k) % 5], level=.7)
        elif kind == "bottles":
            for k in range(2):
                bottle(p, (x - .05 + .10 * k, y, z), .034, .22 + .03 * k, ((106, 156, 84), (222, 150, 60))[k], "gloss")
        elif kind == "bread":
            for k in range(2):
                p.ball((x - .07 + k * .13, y + .052, z), (.062, .050, .105), "food", None, 10, 6, cell=cell(FOOD.index("bread"), inset=.03))
