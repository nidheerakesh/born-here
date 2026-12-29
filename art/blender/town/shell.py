"""Walls, windows, doors, roofs and gutters: reusable pieces for every building in town."""
import math
import numpy as np
from furniture import BLACK, DARK, curtain, rod
from kit import SIZE, _soft, tint, turn

SILL, INNER = (232, 218, 194), (255, 246, 228)
FACE = {"+z": 0, "+x": 90, "-z": 180, "-x": -90}


class Wall:
    """One straight wall. Along it: a from -length/2 to length/2, z = 0 outside, z = -t inside."""

    def __init__(self, m, side, at, length, height, t=.22, top=None):
        self.m, self.side, self.at, self.L, self.H, self.t, self.top = m, side, np.asarray(at, float), length, height, t, top
        self.yaw, self.holes = FACE[side], []

    def on(self, part):
        return part.push(self.at, yaw=self.yaw)

    def world(self, a, y, z=0.0):
        return turn(self.yaw) @ np.array([a, y, z]) + self.at

    def cut(self, a, w, y0, y1):
        self.holes.append((a - w / 2, a + w / 2, y0, y1))
        return self.holes[-1]

    def build(self, out, inn, mat, colour, mat_in="plaster", colour_in=(226, 218, 200), wear=.07, damp=.55, base=None, step=.6, inside=True, skirting=INNER):
        """`base` = (material, colour, height, stick-out) for a plinth."""
        L, H, t = self.L, self.H, self.t
        hs = [(a + L / 2, b + L / 2, c + .3, d + .3) for a, b, c, d in self.holes]
        self.on(out)
        near = [.06, .3, L - .3, L - .06] + self.beside(L)
        out.panel((-L / 2, -.3, 0), (L, 0, 0), (0, (H if self.top is None else self.top_max()) + .3, 0), (0, 0, 1), mat, colour, hs, step * 1.4, near, [.3, .36, .55, .95] + self.above(.3),
                  None if self.top is None else (lambda a: self.top(a - L / 2) + .3), wear, damp)
        rm, rc = ("brick", None) if mat == "brick" else (mat, colour)
        for a, b, c, d in self.holes:       # the depth of the opening
            for x, s in ((a, 1), (b, -1)):
                out.panel((x, c, -t), (0, 0, t), (0, d - c, 0), (s, 0, 0), rm, rc, step=2)
            out.panel((a, d, -t), (b - a, 0, 0), (0, 0, t), (0, -1, 0), rm, rc, step=2)
            if c > .1:
                out.panel((a, c, -t), (b - a, 0, 0), (0, 0, t), (0, 1, 0), "concrete", SILL, step=2)
        if base:
            bm, bc, bh, bd = base
            x = -L / 2 - bd
            for a, b in self.doorways() + [(L / 2 + bd, None)]:
                if a - x > .05:
                    out.panel((x, -.3, bd), (a - x, 0, 0), (0, bh + .3, 0), (0, 0, 1), bm, bc, step=.6, lines_v=(.3, .4), damp=.45, wear=.06)
                    out.panel((x, bh, -.01), (a - x, 0, 0), (0, 0, bd + .01), (0, 1, 0), bm, bc, step=.9)
                    for e, s in ((x, -1), (a, 1)):
                        out.panel((e, -.3, 0), (0, 0, bd), (0, bh + .3, 0), (s, 0, 0), bm, bc, step=.9)
                x = b
        out.pop()
        if inside:
            self.on(inn)
            li = L - 2 * t
            inn.panel((-li / 2, 0, -t), (li, 0, 0), (0, H, 0), (0, 0, -1), mat_in, colour_in, [(a + li / 2, b + li / 2, c, d) for a, b, c, d in self.holes], step * 1.25,
                      [.12, .4, li - .4, li - .12] + self.beside(li), [.10, .35, H - .25] + self.above(0), wear=.04)
            x = -li / 2
            for a, b in self.doorways() + [(li / 2, None)]:
                if skirting and a - x > .05:
                    inn.box(((x + a) / 2, .05, -t - .008), (a - x, .13, .030), "paint", skirting, .010, skip=("-y", "+z", "-x", "+x"))
                x = b
            inn.pop()

    def beside(self, length):
        """Places just outside each opening's trim, where wall shading should be light again."""
        spots = [e + length / 2 for a, b, c, d in self.holes for e in (a - .17, b + .17)]
        inside = lambda q: any(a - .02 < q - length / 2 < b + .02 for a, b, c, d in self.holes)
        return [q for q in spots if .1 < q < length - .1 and not inside(q)]

    def above(self, up):
        """The same just over each opening's head."""
        return sorted({round(d + up + .20, 2) for a, b, c, d in self.holes if d + .3 < self.H})

    def doorways(self):
        return sorted((a, b) for a, b, c, d in self.holes if c < .05)

    def top_max(self):
        return max(self.top(a) for a in np.linspace(-self.L / 2, self.L / 2, 41))

    def window(self, part, glass, a, w, y0, y1, colour, panes=(2, 2), sill="stone", trim=None, shutters=None, drapes=None, inn=None, lintel=None):
        """Cuts the hole and fills it with a real window. `drapes` = (colour, how far closed 0-1)."""
        self.cut(a, w, y0, y1)
        t, z, f = self.t, -self.t + .10, .075
        h, cy = y1 - y0, (y0 + y1) / 2
        self.on(part); self.on(glass)
        for s in (-1, 1):
            part.box((a + s * (w / 2 - f / 2), cy, z), (f, h, .10), "paint", colour, 0, vary=.02)
            part.box((a, cy + s * (h / 2 - f / 2), z), (w - 2 * f, f, .10), "paint", colour, 0, vary=.02)
        nx, ny = min(panes[0], 3 if w > 1.35 else 2), panes[1]
        iw, ih = w - 2 * f, h - 2 * f
        for i in range(1, nx):
            part.box((a - iw / 2 + iw * i / nx, cy, z), (.052 if i * 2 == nx else .042, ih, .060), "paint", colour, 0, vary=.02)
        for j in range(1, ny):
            part.box((a, cy - ih / 2 + ih * j / ny, z), (iw, .042, .052), "paint", colour, 0, vary=.02)
        glass.add([(a - iw / 2, cy - ih / 2, z), (a + iw / 2, cy - ih / 2, z), (a + iw / 2, cy + ih / 2, z), (a - iw / 2, cy + ih / 2, z)], [(0, 0, 1)] * 4, [(0, 0), (1, 0), (1, 1), (0, 1)], [[0, 1, 2, 3]], "glass")
        if sill:
            part.box((a, y0 - .040, .045), (w + .26, .085, .17), sill, SILL if sill != "paint" else colour, .02, pitch=4, skip=("-z",))
        if trim:
            for s in (-1, 1):
                part.box((a + s * (w / 2 + .055), cy, .016), (.13, h + .04, .055), "paint", trim, .012, vary=.03, roll=.5 * s, skip=("-z", "+y", "-y"))
            part.box((a, y1 + .075, .024), (w + .32, .16, .075), "paint", trim, .016, vary=.03, roll=(part.rng.random() - .5) * 1.6, skip=("-z",))
        if lintel:
            part.box((a, y1 + .085, .020), (w + .34, .18, .075), lintel[0], lintel[1], .016, roll=(part.rng.random() - .5) * 1.6)
        if shutters:
            sw = min(w / 2 + .02, .50)
            for s in (-1, 1):
                part.push((a + s * (w / 2 + sw / 2 + (.11 if trim else .04)), cy, .036), roll=(part.rng.random() - .5) * 2.4)
                for i in range(2):
                    part.box(((i - .5) * sw / 2, 0, 0), (sw / 2 - .008, h + .05, .042), "paint", shutters, .012, vary=.04, skip=("-z",))
                for q in (-.33, 0, .33):
                    part.box((0, q * h, .034), (sw - .03, .11, .036), "paint", [c * 1.06 for c in shutters], .010, skip=("-z", "+x", "-x"))
                part.pop()
        part.pop(); glass.pop()
        if inn is None:
            return
        self.on(inn)
        inn.box((a, y0 - .014, -t - .035), (w + .22, .045, .13), "paint", INNER, .012, skip=("+z",))
        for s in (-1, 1):
            inn.box((a + s * (w / 2 + .03), cy, -t - .007), (.09, h, .032), "paint", INNER, skip=("+z", "+y", "-y"))
        inn.box((a, y1 + .03, -t - .007), (w + .20, .09, .032), "paint", INNER, skip=("+z",))
        if drapes:
            c, shut = drapes
            rod(inn, a - w / 2 - .14, a + w / 2 + .14, y1 + .12, -t - .085)
            q = .16 + shut * (w / 2 - .14)
            for s in (-1, 1):
                e = a + s * (w / 2 + .10)
                inn.push((0, 0, -t - .085))
                curtain(inn, min(e, e - s * q), max(e, e - s * q), y0 - .12, y1 + .115, c, max(3, int(q / .07)), .045, seed=a + s)
                inn.pop()
        inn.pop()

    def door(self, part, name, a, w, h, colour, frame=(214, 206, 188), hinge=-1, style="boards", window=False, trim=None, handle=(186, 156, 96)):
        """Cuts a doorway `w` metres clear. The leaf is its own part, hinged, and opens inwards."""
        self.cut(a, w + .10, 0, h + .05)
        t = self.t
        self.on(part)
        for s in (-1, 1):
            part.box((a + s * (w / 2 + .026), h / 2, -t / 2 - .01), (.052, h, t + .05), "paint", frame, .005, vary=.02)
        part.box((a, h + .026, -t / 2 - .01), (w + .104, .052, t + .05), "paint", frame, .005, vary=.02)
        part.box((a, .003, -t / 2), (w, .014, t + .06), "stone", SILL, 0)
        if trim:
            for s in (-1, 1):
                part.box((a + s * (w / 2 + .125), h / 2, .018), (.15, h, .060), "paint", trim, .014)
            part.box((a, h + .14, .030), (w + .50, .19, .090), "paint", trim, .02, roll=.6)
        part.pop()
        hx = a + hinge * (w / 2 - .004)
        pivot = self.world(hx, 0, -t + .06)
        leaf = self.m.part(name, pivot)
        self.on(leaf)
        d, lw = -t + .085, w - .010
        if style == "boards":
            for i in range(4):
                leaf.box((a - lw / 2 + lw * (i + .5) / 4, h / 2 + .006, d), (lw / 4 - .004, h - .016, .040), "paint", colour, .012, vary=.05)
            for yy in (.28, h * .52, h - .26):
                leaf.box((a, yy, d - .030), (lw - .04, .15, .032), "paint", colour, .010)
        else:
            leaf.box((a, h / 2 + .006, d), (lw, h - .016, .036), "paint", colour, .010, vary=.02)
            for yy, hh in ((h * .24, h * .36), (h * .73, h * .42)):
                for s in (-1, 1):
                    for face in (.019, -.019):
                        if not (window and yy > h * .5):
                            leaf.box((a + s * lw * .22, yy, d + face), (lw * .33, hh, .034), "paint", [c * 1.05 for c in colour], .014, vary=.03)
        if window:
            leaf.box((a, h * .74, d), (lw * .62, h * .33, .062), "paint", frame, .014)
            leaf.box((a, h * .74, d), (lw * .48, h * .25, .066), "gloss", (150, 200, 214), 0)
            leaf.box((a, h * .74, d), (.045, h * .26, .076), "paint", frame, .010)
            leaf.box((a, h * .74, d), (lw * .50, .045, .072), "paint", frame, .010)
        kx = a - hinge * (w / 2 - .075)
        for s in (1, -1):
            leaf.box((kx, h * .48, d + s * .026), (.062, .21, .016), "metal", handle, 0)
            leaf.ball((kx, h * .50, d + s * .068), (.026, .026, .020), "metal", handle, 9, 6)
            leaf.tube([(kx, h * .50, d + s * .02), (kx, h * .50, d + s * .065), (kx + hinge * .03, h * .50, d + s * .072), (kx + hinge * .115, h * .497, d + s * .068)], .014, "metal", handle, n=8)
        for yy in (.22, h - .22):
            leaf.box((hx - hinge * .06, yy, d + .019), (.17, .055, .012), "iron", (74, 78, 92), 0)
        leaf.pop()
        self.m.info.setdefault("meta", {}).setdefault("doors", {})[name] = {"clear": w, "open_degrees": -100 * hinge}

    def solids(self, tag="Wall"):
        """Boxes for the wall with its doorways left out. Windows stay solid."""
        doors = sorted((a, b, d) for a, b, c, d in self.holes if c < .05)
        x, side = -self.L / 2, abs(self.yaw) == 90
        for a, b, d in doors + [(self.L / 2, None, None)]:
            if a - x > .02:
                w = a - x
                self.m.solid(self.world((x + a) / 2, self.H / 2, -self.t / 2), (self.t, self.H, w) if side else (w, self.H, self.t), tag=tag)
            if b is not None:
                self.m.solid(self.world((a + b) / 2, (d + self.H) / 2, -self.t / 2), (self.t, self.H - d, b - a) if side else (b - a, self.H - d, self.t), tag=tag)
                x = b


def weatherboards(p, w, y0, y1, colour, step=.215):
    """Shadow lines and lips of lapped boards on a wall, leaving out its openings."""
    w.on(p)
    for i in range(int((y1 - y0) / step) + 1):
        y = y0 + i * step
        if w.top is None and y > w.H - .05:
            break
        cuts = [(-9e9, -w.L / 2)] + sorted((a - .10, b + .10) for a, b, c, d in w.holes if c - .06 < y < d + .12) + [(w.L / 2, 9e9)]
        for (_, a), (b, _) in zip(cuts, cuts[1:]):
            if w.top is not None and w.top_max() > w.H < y:         # up in the gable the boards get shorter
                on = [q for q in np.linspace(-w.L / 2, w.L / 2, 60) if w.top(q) > y + .02]
                if not on:
                    continue
                a, b = max(a, on[0]), min(b, on[-1])
            if b - a > .05:
                p.box(((a + b) / 2, y, .006), (b - a, .026, .026), "paint", colour, 0, skip=("-z", "-x", "+x", "-y"))      # no underside: a lamp indoors would light it
    p.pop()


def gable_top(side, at, eave, half, mid, pitch):
    """How high an end wall goes at each place along it, to meet a roof whose ridge is at `mid`."""
    k = math.tan(math.radians(pitch))
    s, c = {"+z": (1, at[0]), "-z": (-1, at[0]), "+x": (-1, at[2]), "-x": (1, at[2])}[side]
    return lambda a: eave - .03 + (half - abs(s * a + c - mid)) * k


def partition(m, p, x0, x1, z0, z1, h, colour, colour2=None, post=DARK, mat="plaster"):
    """A thin inner wall along X or Z, whichever is longer, with a timber post at each free end."""
    along_x = x1 - x0 > z1 - z0
    c2 = colour2 or colour
    if along_x:
        p.panel((x0, 0, z1), (x1 - x0, 0, 0), (0, h, 0), (0, 0, 1), mat, colour, step=.6, lines_v=(.1, .35))
        p.panel((x0, 0, z0), (x1 - x0, 0, 0), (0, h, 0), (0, 0, -1), mat, c2, step=.6, lines_v=(.1, .35))
        for x in (x0, x1):
            p.box((x, h / 2, (z0 + z1) / 2), (.09, h, z1 - z0 + .06), "wood", post, .012, skip=("+y",))
    else:
        p.panel((x1, 0, z0), (0, 0, z1 - z0), (0, h, 0), (1, 0, 0), mat, colour, step=.6, lines_v=(.1, .35))
        p.panel((x0, 0, z0), (0, 0, z1 - z0), (0, h, 0), (-1, 0, 0), mat, c2, step=.6, lines_v=(.1, .35))
        for z in (z0, z1):
            p.box(((x0 + x1) / 2, h / 2, z), (x1 - x0 + .06, h, .09), "wood", post, .012, skip=("+y",))
    m.solid(((x0 + x1) / 2, h / 2, (z0 + z1) / 2), (x1 - x0, h, z1 - z0), tag="Wall")


def roof_side(p, a, b, c, d, mat, colour, under=(238, 214, 176), thick=.09, sag=.035, nu=None, wear=.10, mat_under="paint", seed=0.0):
    """One slope: eave from a to b, ridge from d to c (same way round). Slightly uneven, as old roofs are."""
    a, b, c, d = (np.asarray(q, float) for q in (a, b, c, d))
    n = np.cross(b - a, d - a)
    up = n / np.linalg.norm(n) * (1 if n[1] > 0 else -1)
    L, S, size = np.linalg.norm(b - a), np.linalg.norm(d - a), SIZE[mat]
    nu, nv = nu or max(4, int(L / .8)), max(3, int(S / .8))
    e = (b - a) / L
    flat = lambda u, v: (a * (1 - u) + b * u) * (1 - v) + (d * (1 - u) + c * u) * v

    def fn(u, v):
        q = flat(u, v)
        return q + up * (thick - sag * math.sin(math.pi * u) * math.sin(math.pi * min(v * .8 + .1, 1)) + .008 * _soft(q * 1.3 + seed))
    p.grid(fn, nu, nv, mat, colour, uv=lambda u, v: (((flat(u, v) - a) @ e + seed) / size, v * S / size + seed), flip=n[1] < 0,
           col=lambda u, v: np.clip((1 - wear * .5 - wear * _soft(flat(u, v) * .8 + seed)) * (1 - .10 * (1 - v) ** 3), 0, 1))
    p.grid(flat, max(3, nu // 2), max(2, nv // 2), mat_under, under, flip=n[1] > 0)
    for q0, q1 in ((a, b), (b, c), (c, d), (d, a)):
        s = np.cross(q1 - q0, up)
        if np.linalg.norm(q1 - q0) > .01:
            p.add([q0, q1, q1 + up * thick, q0 + up * thick], [s if s @ (q0 - (a + c) / 2) > 0 else -s] * 4, [(0, 0), (1, 0), (1, .05), (0, .05)], [[0, 1, 2, 3]], mat, tint(mat, colour) * .6)


def gable_roof(m, p, x0, x1, z0, z1, eave, pitch, mat, colour, trim, ridge_colour=None, axis="x", gutters=((84, 90, 88), .05, .95, .16, .43), thick=.09):
    """A two-sided roof with boards, ridge caps and gutters. The ridge runs along `axis`. Returns its slopes."""
    swap = (lambda q: q) if axis == "x" else (lambda q: (q[2], q[1], q[0]))
    if axis != "x":
        x0, x1, z0, z1 = z0, z1, x0, x1
    mid, half = (z0 + z1) / 2, (z1 - z0) / 2
    top = eave + half * math.tan(math.radians(pitch))
    a = [swap(q) for q in ((x0, eave, z1), (x1, eave, z1), (x1, top, mid), (x0, top, mid))]
    b = [swap(q) for q in ((x1, eave, z0), (x0, eave, z0), (x0, top, mid), (x1, top, mid))]
    roof_side(p, *a, mat, colour, seed=.3, thick=thick)
    roof_side(p, *b, mat, colour, seed=1.7, thick=thick)
    r = top + thick / math.cos(math.radians(pitch)) - .015
    ridge(p, swap((x0 - .04, r, mid)), swap((x1 + .04, r, mid)), ridge_colour or colour, .165, .50)
    for x in (x0 + .015, x1 - .015):
        for z in (z0, z1):
            q0, q1 = np.array(swap((x, eave - .03, z))), np.array(swap((x, top - .03, mid)))
            board(p, q0, q1, .24, .055, "paint", trim, .016)
    for z in (z0 + .02, z1 - .02):
        board(p, np.array(swap((x0, eave - .03, z))), np.array(swap((x1, eave - .03, z))), .20, .050, "paint", trim, .014)
    if gutters:
        col, t0, t1, back, front = gutters
        for s, z in ((-1, z0), (1, z1)):
            q = [swap((x0, eave + .045, z + s * .06)), swap((x1, eave + .045, z + s * .06))]
            gutter(p, q[0], q[1], [(t0 if s < 0 else t1, np.array(swap((0, 0, -s * (back if s < 0 else front)))))], col)
    return [a + [mat, colour], b + [mat, colour]]


def board(p, a, b, h, t, mat, colour, bevel=None, skip=()):
    """A straight board from a to b, standing on edge."""
    d = np.asarray(b, float) - a
    L = np.linalg.norm(d)
    x = d / L
    z = np.cross(x, (0, 1, 0)); z /= np.linalg.norm(z)
    p.box((np.asarray(a) + b) / 2, (L, h, t), mat, colour, bevel, rot=np.stack([x, np.cross(z, x), z], 1), skip=skip)


def ridge(p, a, b, colour, r=.10, seg=.36, mat="plaster"):
    """Overlapping half-round caps along the top."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    L = np.linalg.norm(b - a)
    n, d = int(L / seg), (b - a) / L
    x = np.cross((0, 1, 0), d); x /= np.linalg.norm(x)
    arch = lambda t: x * -math.cos(t) + np.array([0, .8, 0]) * math.sin(t)
    for i in range(n):
        q, j = a + d * L * i / n, p.rng.random(3) - .5
        r0, r1, col = r * (1.04 + .05 * j[0]), r * (.94 + .05 * j[1]), np.clip(np.array(colour) * (1 + .10 * j[2]), 0, 255)
        lift = lambda v: np.array([0, -.03 + .010 * (1 - v) + .003 * j[0], 0])
        p0, p1 = q - d * .02, q + d * (L / n + .02)
        p.grid(lambda u, v: p0 * (1 - v) + p1 * v + arch(u * math.pi) * (r0 * (1 - v) + r1 * v) + lift(v), 6, 1, mat, col, flip=True)
        for s, e, r_ in ((-1, p0, r0), (1, p1, r1)):
            if s < 0 or i == n - 1:
                p.add([e + lift(0)] + [e + arch(t) * r_ + lift(0) for t in np.linspace(0, math.pi, 7)], [d * s] * 8, [(0, 0)] * 8, [[0, k, k + 1] for k in range(1, 7)], mat, tint(mat, col) * .80)


def gutter(p, a, b, down=(), colour=(92, 96, 94), r=.070):
    """A half-round gutter from a to b, and pipes down: (how far along, sideways step to the wall)."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    d = (b - a) / np.linalg.norm(b - a)
    x = np.cross((0, 1, 0), d)
    arch = lambda t: x * math.cos(t) + np.array([0, -1, 0]) * math.sin(t)
    for s, fl in ((1.0, True), (.88, False)):
        p.grid(lambda u, v: a * (1 - v) + b * v + arch(u * math.pi) * r * s, 6, 1, "iron", colour, flip=not fl)
    for q, s in ((a, -1), (b, 1)):
        p.add([q] + [q + arch(t) * r for t in np.linspace(0, math.pi, 7)], [d * s] * 8, [(0, 0)] * 8, [[0, i, i + 1] for i in range(1, 7)], "iron", tint("iron", colour))
    for t, off in down:
        q, off = a * (1 - t) + b * t, np.asarray(off, float)
        w = q + off
        kick = -off / max(np.linalg.norm(off), 1e-6) * .10
        p.tube([q - (0, r * .8, 0), q - (0, .14, 0), (w[0], q[1] - .34, w[2]), (w[0], q[1] - .46, w[2]), (w[0], .20, w[2]), (w[0] + kick[0], .10, w[2] + kick[2])], .044, "iron", colour, n=8)
        for yy in (.6, 1.8):
            p.cyl((w[0], yy, w[2]), (w[0], yy + .025, w[2]), .058, "iron", colour, n=8)


def floor(p, x0, x1, z0, z1, mat="floor", colour=None, y=0.0, step=.58):
    p.panel((x0, y, z0), (x1 - x0, 0, 0), (0, 0, z1 - z0), (0, 1, 0), mat, colour, step=step, lines_u=(.1, x1 - x0 - .1), lines_v=(.1, z1 - z0 - .1), wear=.05)


def ceiling(p, x0, x1, z0, z1, y, mat="plaster", colour=(255, 247, 230), beams=0, beam_colour=DARK):
    p.panel((x0, y, z0), (x1 - x0, 0, 0), (0, 0, z1 - z0), (0, -1, 0), mat, colour, step=.9, wear=.03)
    for i in range(beams):
        x = x0 + (x1 - x0) * (i + .5) / beams
        p.box((x, y - .055, (z0 + z1) / 2), (.16, .15, z1 - z0), "wood", beam_colour, .02, vary=.08, skip=("+y",))


def far_shell(m, walls, roofs):
    """The plain version for far away: flat walls, painted-on windows and the roof planes. walls = [(Wall, material, colour)]."""
    p = m.part(m.name + "_far")
    for w, mat, col in walls:
        w.on(p)
        L = w.L
        p.panel((-L / 2, 0, 0), (L, 0, 0), (0, w.H if w.top is None else w.top_max(), 0), (0, 0, 1), mat, col, step=99, lines_u=(L / 2,) if w.top else (), damp=.4,
                top=None if w.top is None else (lambda a, w=w, L=L: w.top(a - L / 2)))
        for a, b, c, d in w.holes:
            door = c < .05
            p.box(((a + b) / 2, (c + d) / 2, 0), (b - a + .14, d - c + .1, .03), "paint", (255, 244, 220), 0, skip=("-z",))
            p.box(((a + b) / 2, (c + d) / 2, .012), (b - a - .06, d - c - .06, .03), "paint" if door else "gloss", (170, 92, 58) if door else (110, 158, 176), 0, skip=("-z",))
        p.pop()
    for i, (a, b, c, d, rm, rc) in enumerate(roofs):
        roof_side(p, a, b, c, d, rm, rc, nu=2, sag=0, seed=.3 + 1.4 * (i % 2))
    return p
