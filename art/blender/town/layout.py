"""Where trees, bushes, fences, lamps and grass stand. Writes art/export/town/scatter.json; same input, same plan."""
import json
import math
import os
import numpy as np
from ground import SPURS, TRACKS, hill
from kit import _soft
from paths import OUT, ROOT


def places():
    return json.load(open(os.path.join(ROOT, "data", "places.json")))


def write():
    data = places()
    boxes = [(p["pos"][0], p["pos"][2], p["size"][0] / 2, p["size"][2] / 2) for p in data["places"].values()]
    nodes = data["paths"]["nodes"]
    lanes = [(nodes[a], nodes[b]) for a, b in data["paths"]["edges"]]

    def lane(x, z):
        """Distance to the nearest line that people walk along."""
        best = 99.0
        for a, b in lanes:
            d = np.array([b[0] - a[0], b[2] - a[2]], float)
            t = np.clip(((x - a[0]) * d[0] + (z - a[2]) * d[1]) / (d @ d), 0, 1)
            best = min(best, math.hypot(x - a[0] - d[0] * t, z - a[2] - d[1] * t))
        return best

    def inside(x, z, gap=0.0, skip=()):
        return any(abs(x - b[0]) < b[2] + gap and abs(z - b[1]) < b[3] + gap for i, b in enumerate(boxes) if i not in skip)

    def paved(x, z):
        if abs(x) < 47.4 and -3.9 < z < 2.6:
            return True
        for pts, wide, *_ in TRACKS:
            for a, b in zip(pts, pts[1:]):
                a, d = np.array(a, float), np.subtract(b, a)
                t = np.clip((np.array((x, z)) - a) @ d / (d @ d), 0, 1)
                if np.linalg.norm(a + d * t - (x, z)) < wide / 2 + .3:
                    return True
        return any(abs(x - s[0]) < s[2] / 2 + .25 and min(0, s[1]) - .3 < z < max(0, s[1]) + .3 for s in SPURS.values())
    M = {}
    put = lambda n, x, z, yaw=0.0, s=1.0, y=0.0: M.setdefault(n, []).append([round(float(v), 3) for v in (x, y, z, yaw, s)])
    G = -.03

    def run(n, a, b, length, y=G):
        """Fence or hedge pieces end to end from a to b."""
        d = math.dist(a, b)
        k = max(1, round(d / length))
        yaw = -math.degrees(math.atan2(b[1] - a[1], b[0] - a[0]))
        for i in range(k):
            t = (i + .5) / k
            put(n, a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, yaw, d / k / length, y)
    # street lamps, both sides in turn, clear of every path
    for i, x in enumerate((-45, -29, -8.5, 9, 21, 32, 41.5)):
        put("lamp", x, 3.0 if i % 2 == 0 else -4.15, 0)
    put("lamp", -20.0, 13.5); put("lamp", 45.6, -12); put("lamp", -50.6, -2.3)
    put("bench", 21, 4.0, 180); put("bench", -5.5, 4.2, 180); put("bench", 41, -5.0, 0); put("bench", -25.4, -5.0, 0)
    put("bin", 22.4, 3.9); put("bin", -24.0, -4.9); put("bin", 31.6, 8.4); put("bin", 2.4, 6.4)
    put("public_well", -3.0, 7.6, 0, 1, 0)
    for x, z in ((23.2, -7.9), (28.8, -7.9), (39.6, 8.3), (3.0, 5.0)):
        put("planter", x, z)
    # front gardens: every household fences in its own way
    run("fence_picket", (-42, -5.0), (-37.2, -5.0), 2); run("fence_picket", (-34.8, -5.0), (-30, -5.0), 2)
    run("fence_picket", (-42, -5.0), (-42, -9.0), 2); run("fence_picket", (-30, -9.0), (-30, -5.0), 2)
    run("hedge", (-21, -5.2), (-17.2, -5.2), 2); run("hedge", (-14.8, -5.2), (-11, -5.2), 2)
    run("fence_rail", (-1, -5.2), (2.8, -5.2), 2.4); run("fence_rail", (5.2, -5.2), (9, -5.2), 2.4)
    run("hedge", (-37, 5.0), (-33.2, 5.0), 2); run("fence_rail", (-30.8, 5.0), (-27, 5.0), 2.4)
    run("fence_picket", (-17, 5.0), (-13.2, 5.0), 2); run("fence_picket", (-10.8, 5.0), (-7, 5.0), 2)
    for x, z in ((-37.7, -4.6), (-17.7, -4.6), (2.3, -4.6), (-30.3, 4.5), (-13.7, 4.5)):
        put("letter_box", x, z, 180 if z < 0 else 0)
    for n, x, z, s in (("bush_lavender", -37.8, -5.9, 1), ("bush_lavender", -38.7, -6.0, .9), ("bush_flower", -41, -6.2, .9), ("bush_round", -31, -6.2, .9), ("bush_fern", -40.9, -8.2, 1), ("bush_lavender", -34.0, -5.8, 1), ("bush_flower", -31.2, -8.0, .8),
                       ("bush_flower", -20.2, -7.6, 1), ("bush_fern", -19.2, -8.3, .9), ("bush_round", -11.9, -7.6, .9), ("bush_lavender", -13.9, -6.4, 1), ("bush_lavender", -18.0, -6.5, .9),
                       ("bush_round", 0, -7.4, 1), ("bush_tall", 8.6, -7.8, .9), ("bush_fern", 6.0, -8.0, .9), ("bush_flower", 7.6, -6.4, .8),
                       ("bush_tall", -36.6, 8.2, .9), ("bush_flower", -28.2, 7.6, .9), ("bush_fern", -30.0, 8.2, .9), ("bush_lavender", -34.2, 6.3, 1), ("bush_lavender", -35.1, 6.2, .9),
                       ("bush_round", -16.2, 7.7, .9), ("bush_flower", -7.8, 7.3, 1), ("bush_lavender", -10.2, 6.2, .9), ("bush_fern", -14.6, 8.4, .8),
                       ("bush_round", 19.6, -7.8, .8), ("bush_round", 32.6, -7.8, .9), ("bush_flower", 31.0, -7.7, .8), ("bush_tall", 41.2, 14.2, 1), ("bush_round", 41, 12.4, .9), ("bush_flower", 28, 9.8, .9)):
        put(n, x, z, (x * 37 + z * 11) % 360, s, G)
    # back gardens
    put("washing_line", -4.6, -21.5, 20); put("washing_line", -37, -21.8, -8); put("washing_line", -16.5, 21.4, 84)
    for a, b in (((-43.5, -24), (-9.5, -24)), ((-9.5, -24), (10, -24))):
        run("fence_rail", a, b, 2.4)
    run("hedge", (-25.8, -9.6), (-25.8, -23.4), 2); run("hedge", (-43.5, -9.6), (-43.5, -23.6), 2); run("hedge", (10.6, -9.6), (10.6, -23.6), 2)
    # graves
    for i, (x, z, k) in enumerate(((-5.6, -4.6, 1), (-3.9, -4.6, 3), (2.2, -4.6, 2), (3.9, -4.6, 1), (-5.6, -1.2, 2), (2.2, -1.2, 3), (5.6, -1.2, 1))):
        put(f"headstone_{k}", 44 + x, -26 + z, (i * 7) % 5 - 2)
    put("grave_mound", 44 + 2.2, -26 - 1.2)
    # trees by hand where they matter
    trees = [("tree_oak", -28.5, 38.6, 1.12), ("tree_willow", -73.2, 7.6, 1.0), ("tree_willow", -70.5, -9.2, .85), ("tree_birch", -56.5, -13.8, 1), ("tree_aspen", -58.8, -15.2, .95), ("tree_apple", -33.4, -21.4, 1), ("tree_apple", -13.2, -21.2, .95), ("tree_apple", 1.6, -21.4, 1.05),
             ("tree_apple", -27.6, 21.2, 1), ("tree_oak", -47.4, -9.6, 1), ("tree_birch", -21.8, -20.4, 1), ("tree_birch", 13.6, -8.4, 1), ("tree_aspen", 15.8, -12.0, .9), ("tree_pine", 14.6, -19.4, .95), ("tree_oak", 28.6, 28.8, 1.1), ("tree_oak", 36, -8.8, .92), ("tree_birch", -4.0, 13.4, .95),
             ("tree_pine", 53.6, -30.8, 1.05), ("tree_pine", 50.6, -34.6, .9), ("tree_maple", 35.0, -34.0, 1), ("tree_oak", 42.5, 19.5, .95), ("tree_poplar", 47.6, 18.2, 1), ("tree_poplar", 47.8, 22.8, .95), ("tree_poplar", 47.4, 27.6, 1.05), ("tree_maple", -8.6, 25.6, .95), ("tree_oak", -44, 15.5, 1.05), ("tree_pine", -46.8, 21.5, 1), ("tree_birch", -41.6, 25, .9)]
    for n, x, z, s in trees:
        put(n, x, z, (x * 53 + z * 29) % 360, s, G)
    # and a belt of them round the edge of town
    q = np.random.default_rng(12)
    spots = [(t[1], t[2]) for t in trees]
    kinds = ["tree_oak", "tree_pine", "tree_birch", "tree_poplar", "tree_oak", "tree_birch"]
    for _ in range(4000):
        if len(spots) >= 108:
            break
        x, z = (q.random() - .5) * 220, (q.random() - .5) * 148
        if abs(x + 4) < 82 and abs(z - 3) < 46 or inside(x, z, 4) or min(math.dist((x, z), s) for s in spots) < 6 or _soft((x * .06, 5, z * .06)) < -.1:
            continue
        spots.append((x, z))
        put(kinds[int(q.random() * 6)] if q.random() > .09 else ("tree_maple", "tree_aspen")[len(spots) % 2], x, z, q.random() * 360, .85 + .4 * q.random(), G)
    # grass and flowers, drawn many at once
    I = {}
    solid = [(t[1], t[2]) for t in trees]
    farm = 8
    green = [i for i, k in enumerate(data["places"]) if k in ("green", "farm", "pond", "cemetery")]
    q = np.random.default_rng(3)
    count = 0
    while count < 5400:
        x, z = -78 + 158 * q.random(), -36 + 82 * q.random()
        if paved(x, z) or inside(x, z, .25):
            continue
        near = lane(x, z)
        n = _soft((x * .21, 0, z * .23))
        edge = inside(x, z, 1.1) or near < 1.6
        if not edge and q.random() > .35 + .5 * n:
            continue
        f = _soft((x * .16 + 9, 2, z * .17))
        kind = "grass_tall" if (n > .30 or edge and q.random() < .3) and near > 2 else "grass_short"
        if f > .16 and q.random() < .35 + 1.6 * f:
            kind = ("flowers_white", "flowers_yellow", "flowers_blue", "flowers_pink")[int((_soft((x * .07, 7, z * .08)) + 1) * 2) % 4]
        I.setdefault(kind, []).append([round(x, 2), G, round(z, 2), round(q.random() * 360), round(.7 + .6 * q.random(), 2)])
        count += 1
    # woods on the hills
    def clump(a, r, kind, s):
        x, y, z = hill(a, r)
        I.setdefault(kind, []).append([round(x, 1), round(y - .3, 2), round(z, 1), round(q.random() * 360), round(s, 2)])
    for g in range(19):                     # close woods on the hilltops, one kind each with a few strangers
        a0, r0 = (g + .6 * q.random()) / 19 * 2 * math.pi, 4.3 + 1.0 * q.random()
        kind = ("wood_oak", "wood_pine", "wood_oak", "wood_birch", "wood_pine")[g % 5]
        for i in range(4 + int(4 * q.random())):
            odd = q.random()
            clump(a0 + (q.random() - .5) * .16, min(r0 + (q.random() - .5) * .8, 5.7), "wood_gold" if odd < .08 else "wood_pine" if odd < .16 else kind, 1.0 + .5 * q.random())
    for _ in range(150):                    # and thin ones on the slopes
        a, r = q.random() * 2 * math.pi, .5 + 3.2 * q.random()
        if _soft((math.cos(a) * 4 + r, 3, math.sin(a) * 4 + r * .6)) > .22:
            clump(a, r, ("wood_oak", "wood_birch", "wood_pine", "wood_oak")[int(q.random() * 4)], .85 + .35 * q.random())
    # long grass where nobody mows: along the farm fence, round the pond, against the cemetery wall
    for bx, bz, w, d in ((64, 0, 15.1, 15.0), (44, -26, 8.2, 7.2)):
        for i in range(260):
            t = q.random() * 4
            x = bx + (w * (2 * (t % 1) - 1) if int(t) % 2 == 0 else w * (1 if t > 2 else -1)) + (q.random() - .5) * .5
            z = bz + (d * (1 if t > 2 else -1) if int(t) % 2 == 0 else d * (2 * (t % 1) - 1)) + (q.random() - .5) * .5
            if lane(x, z) > 1.7:
                I["grass_tall"].append([round(x, 2), G, round(z, 2), round(q.random() * 360), round(.6 + .6 * q.random(), 2)])
    with open(os.path.join(OUT, "scatter.json"), "w") as f:
        f.write(json.dumps({"models": M, "instanced": I}, separators=(",", ":")).replace("]],", "]],\n") + "\n")
    print("layout:", sum(map(len, M.values())), "models,", sum(map(len, I.values())), "tufts")


if __name__ == "__main__":
    write()
