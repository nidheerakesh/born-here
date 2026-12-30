"""Building blocks for models. Everything is in Godot's axes: metres, X right, Y up, Z towards the viewer.

A Model holds named Parts. A Part collects shapes; every shape gives points, normals, texture
coordinates and colour, so walls, pots and leaves all go through the same few functions.
"""
import json
import math
import os
import numpy as np
from noise import rich
from paths import OUT

SIZE = dict(plaster=2.4, brick=1.8, wood=1.0, paint=1.6, floor=2.0, tile=1.2, roof=2.0, stone=2.0, concrete=2.5,
            asphalt=3.0, gravel=2.0, soil=2.4, grass=3.0, cloth=0.25, metal=0.4, iron=0.8, glaze=0.3, weave=0.4, bark=1.0,
            food=0.32, decor=1.0, pond=3.0, foliage=1.9)
GRAIN = ("wood", "paint", "metal")          # the texture runs along the longest side
FIXED = ("plaster", "brick", "floor", "tile", "roof", "stone", "concrete", "asphalt", "gravel", "grass", "soil")   # keep courses lined up
_mean = None
PLUMP = ("wood", "paint", "iron", "chrome", "metal", "weave", "plain", "gloss")
THIN = 0.029         # boards thinner than this get no rounding
TALLY = {} if os.environ.get("PARTS") else None     # triangles by the line that drew them, for trimming


def lin(c):
    c = np.asarray(c, float)
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def tint(mat, colour):
    """Vertex colour that makes `mat` look like `colour` (0-255 sRGB) on average."""
    global _mean
    if colour is None:
        return np.ones(3)
    mat = mat.removeprefix("trail_")
    _mean = _mean or json.load(open(os.path.join(OUT, "mat", "means.json")))
    return np.clip(lin(rich(np.asarray(colour, float) / 255)) / np.array(_mean.get(mat, [1, 1, 1])), 0, 1)


def plump(r, mat):
    """Bars, legs and handles are drawn a third thicker than real ones, so they read from across a room."""
    return np.where(np.asarray(r) < .032, np.maximum(np.asarray(r) * 1.34, np.minimum(np.asarray(r) * 2.2, .003)), r) if mat in PLUMP else r


def turn(yaw=0.0, pitch=0.0, roll=0.0):
    """Rotation matrix from degrees: roll about Z, then pitch about X, then yaw about Y."""
    y, p, r = (math.radians(v) for v in (yaw, pitch, roll))
    cy, sy, cp, sp, cr, sr = math.cos(y), math.sin(y), math.cos(p), math.sin(p), math.cos(r), math.sin(r)
    return np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]]) @ np.array([[1, 0, 0], [0, cp, -sp], [0, sp, cp]]) @ np.array([[cr, -sr, 0], [sr, cr, 0], [0, 0, 1]])


def aim(d, up=(0, 1, 0)):
    """Rotation whose Y axis points along d."""
    y = np.asarray(d, float) / np.linalg.norm(d)
    x = np.cross(up if abs(np.dot(y, up)) < 0.98 else (1, 0, 0), y)
    x = x / np.linalg.norm(x)
    return np.stack([x, y, np.cross(x, y)], 1)


class Part:
    """One mesh node. `pivot` is where it turns; shapes are still given in the model's space."""

    def __init__(self, name, pivot=(0, 0, 0), parent=None, shade=True):
        self.name, self.pivot, self.parent, self.shade = name, np.asarray(pivot, float), parent, shade
        self.p, self.n, self.uv, self.c, self.f, self.m = [], [], [], [], [], []
        self.count, self.fade, self.keep = 0, [], set()          # fade: how solid the edge of a path is, see places.path_patch
        self.rng = np.random.default_rng(sum(ord(ch) * (i + 7) for i, ch in enumerate(name)))
        self.stack = [(np.eye(3), np.zeros(3))]

    # -- placing: shapes added between push and pop are moved and turned together --
    def push(self, at=(0, 0, 0), yaw=0.0, pitch=0.0, roll=0.0, rot=None):
        r0, t0 = self.stack[-1]
        r = turn(yaw, pitch, roll) if rot is None else rot
        self.stack.append((r0 @ r, r0 @ np.asarray(at, float) + t0))
        return self

    def pop(self):
        self.stack.pop()
        return self

    def add(self, p, n, uv, faces, mat, col=None):
        """Raw points. `col` is one linear colour or one for each point."""
        p, n, uv = np.asarray(p, float), np.asarray(n, float), np.asarray(uv, float)
        n = n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
        c = np.ones((len(p), 3)) * (np.ones(3) if col is None else np.asarray(col, float))
        r, t = self.stack[-1]
        self.p.append(p @ r.T + t); self.n.append(n @ r.T); self.uv.append(uv); self.c.append(c)
        for f in faces:
            self.f.append([i + self.count for i in f]); self.m.append(mat)
        self.count += len(p)
        if TALLY is not None:
            import sys
            fr = sys._getframe(1)
            while fr.f_code.co_filename.endswith('kit.py'):
                fr = fr.f_back
            k = (self.name, fr.f_code.co_name, fr.f_lineno)
            TALLY[k] = TALLY.get(k, 0) + sum(len(f) - 2 for f in faces)
        return self

    def shut(self, first):
        """Cloth shapes with an inside of their own need no back faces; glb.py adds those to open cloth."""
        self.m[first:] = ["padding" if m == "cloth" else m for m in self.m[first:]]
        return self

    # -- shapes --
    def box(self, c, s, mat, colour=None, bevel=None, yaw=0.0, pitch=0.0, roll=0.0, vary=0.06, skip=(), tex=None, rot=None):
        """A box with round edges: the thicker it is, the rounder. `skip` leaves out hidden sides: any of -x +x -y +y -z +z.
        `bevel` 0 keeps it sharp; a number is the least radius. Very thin boards stay plain."""
        s, c = np.asarray(s, float), np.asarray(c, float)
        h = s / 2
        thin = min(s)
        b = 0.0 if bevel == 0 or thin < THIN else min(max(bevel or 0, thin * .24, .007), .034, thin * .45)
        room = lambda a, sg: 0.0 if "-+"[sg > 0] + "xyz"[a] in skip else b           # no rounding towards a side that is left out
        size = SIZE.get(mat, 1.0) if tex is None else tex
        long = int(np.argmax(s))
        off = self.rng.random(2) * (0 if mat in FIXED else 7)
        R, T = (turn(yaw, pitch, roll) if rot is None else rot), self.stack[-1]
        p, n, uv, faces, idx = [], [], [], [], {}
        for ax in range(3):
            u, v = [a for a in range(3) if a != ax]
            for sg in (-1, 1):
                if "-+"[sg > 0] + "xyz"[ax] in skip:
                    continue
                base = len(p)
                for su, sv in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                    q = np.zeros(3); q[ax], q[u], q[v] = sg * h[ax], su * (h[u] - room(u, su)), sv * (h[v] - room(v, sv))
                    nn = np.zeros(3); nn[ax] = sg
                    key = (su if u == 0 else sv if v == 0 else sg, su if u == 1 else sv if v == 1 else sg, su if u == 2 else sv if v == 2 else sg)
                    idx[(ax, key)] = len(p)
                    p.append(q); n.append(nn)
                    if mat in FIXED:
                        w = T[0] @ (R @ q + c) + T[1]
                        wn = T[0] @ R @ nn
                        a = int(np.argmax(np.abs(wn)))
                        uv.append([(w[2] if a == 0 else w[0]) / size, (w[1] if a != 1 else w[2]) / size])
                    else:
                        a, d = (u, v)
                        if mat in GRAIN and (long == v or (long != u and s[v] > s[u])):
                            a, d = v, u
                        uv.append([(q[a]) / size + off[0], (q[d] + ax * 0.31) / size + off[1]])
                faces.append([base, base + 1, base + 2, base + 3])
        if b > 1e-5:
            for ax in range(3):         # the twelve edges
                u, v = [a for a in range(3) if a != ax]
                for su in (-1, 1):
                    for sv in (-1, 1):
                        k = [None] * 3; k[u], k[v] = su, sv
                        lo, hi = list(k), list(k); lo[ax], hi[ax] = -1, 1
                        e = [(u, tuple(lo)), (u, tuple(hi)), (v, tuple(hi)), (v, tuple(lo))]
                        if all(q in idx for q in e):
                            faces.append([idx[q] for q in e])
            for key in [(x, y, z) for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]:
                e = [(a, key) for a in range(3)]
                if all(q in idx for q in e):
                    faces.append([idx[q] for q in e])
        col = tint(mat, colour) * (1 + (self.rng.random() - 0.5) * 2 * vary)
        return self.add(np.array(p) @ R.T + c, np.array(n) @ R.T, uv, faces, mat, np.clip(col, 0, 1))

    def lathe(self, prof, mat, colour=None, at=(0, 0, 0), n=24, crease=35, cell=None, rot=None, squash=None, arc=360, cap=False):
        """Spins a list of (radius, height) round Y. Sharp bends in the outline stay sharp."""
        prof = [np.asarray(q, float) for q in prof]
        runs, run = [], [prof[0]]
        for i in range(1, len(prof)):
            run.append(prof[i])
            if i < len(prof) - 1:
                a, b = prof[i] - prof[i - 1], prof[i + 1] - prof[i]
                ang = abs(math.degrees(math.atan2(a[0] * b[1] - a[1] * b[0], a @ b)))
                if ang > crease:
                    runs.append(run); run = [prof[i]]
        runs.append(run)
        col, size = tint(mat, colour), SIZE.get(mat, 1.0)
        total = sum(np.hypot(*(prof[i + 1] - prof[i])) for i in range(len(prof) - 1))
        big = max(q[0] for q in prof)
        around = max(1, round(2 * math.pi * big / size)) if cell is None else 1
        th = np.radians(np.linspace(0, arc, n + 1))
        done, off = 0.0, 0.0 if cell is not None else self.rng.random()
        R = np.eye(3) if rot is None else rot
        for run in runs:
            run = np.array(run)
            d = np.gradient(run, axis=0) if len(run) > 2 else np.repeat(run[1:] - run[:1], 2, 0)
            nr = np.stack([d[:, 1], -d[:, 0]], 1)
            ln = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(run, axis=0).T))]) + done
            done = ln[-1]
            p, nn, uv, faces = [], [], [], []
            for i, (r, y) in enumerate(run):
                for j, t in enumerate(th):
                    p.append([r * math.cos(t), y, r * math.sin(t)])
                    nn.append([nr[i, 0] * math.cos(t), nr[i, 1], nr[i, 0] * math.sin(t)])
                    if cell is None:
                        uv.append([j / n * around + off, ln[i] / size + off])
                    else:
                        uv.append(cell(j / n, ln[i] / total))
            k = n + 1
            for i in range(len(run) - 1):
                for j in range(n):
                    a, b, c_, e = i * k + j, i * k + j + 1, (i + 1) * k + j + 1, (i + 1) * k + j
                    if run[i][0] < 1e-6:
                        faces.append([a, c_, e])
                    elif run[i + 1][0] < 1e-6:
                        faces.append([a, b, e])
                    else:
                        faces.append([a, b, c_, e])
            p, nn = np.array(p), np.array(nn)
            if squash is not None:
                p, nn = p * squash, nn / squash
            self.add(p @ R.T + at, nn @ R.T, uv, faces, mat, col)
        return self

    def cyl(self, a, b, r, mat, colour=None, n=16, r2=None, bevel=0.004, ends=True):
        """A round bar from a to b."""
        a, b = np.asarray(a, float), np.asarray(b, float)
        r, r2 = float(plump(r, mat)), None if r2 is None else float(plump(r2, mat))
        L, r2 = np.linalg.norm(b - a), r if r2 is None else r2
        e = min(bevel, r * 0.4, L * 0.3)
        prof = [(0, 0), (r - e, 0), (r, e), (r2, L - e), (r2 - e, L), (0, L)] if ends else [(r, 0), (r2, L)]
        return self.lathe(prof, mat, colour, a, n, crease=50, rot=aim(b - a))

    def tube(self, pts, r, mat, colour=None, n=8, ends=True, cell=None, twist=0.0):
        """A round pipe or branch through points. `r` is one radius or one for each point."""
        pts = np.asarray(pts, float)
        rs = np.ones(len(pts)) * plump(np.asarray(r, float), mat)
        d = np.gradient(pts, axis=0); d /= np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-9)
        x = np.cross(d[0], (0, 1, 0) if abs(d[0][1]) < 0.9 else (1, 0, 0)); x /= np.linalg.norm(x)
        col, size = tint(mat, colour), SIZE.get(mat, 1.0)
        around = max(1, round(2 * math.pi * rs.max() / size))
        ln = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))])
        p, nn, uv, faces, off = [], [], [], [], self.rng.random()
        for i in range(len(pts)):
            x = x - d[i] * (x @ d[i]); x /= np.linalg.norm(x)
            y = np.cross(d[i], x)
            for j in range(n + 1):
                t = 2 * math.pi * j / n + twist * i
                v = x * math.cos(t) + y * math.sin(t)
                p.append(pts[i] + v * rs[i]); nn.append(v)
                if cell is not None:
                    uv.append(cell(j / n, ln[i] / ln[-1]))
                elif mat in GRAIN:
                    uv.append([ln[i] / size + off, j / n * 2 * math.pi * rs.max() / size])
                else:
                    uv.append([j / n * around, ln[i] / size + off])
        k = n + 1
        for i in range(len(pts) - 1):
            for j in range(n):
                faces.append([i * k + j, i * k + j + 1, (i + 1) * k + j + 1, (i + 1) * k + j])
        self.add(p, nn, uv, faces, mat, col)
        if ends:
            for i, s in ((0, -1), (len(pts) - 1, 1)):
                if rs[i] > 0.0005:
                    ring = [p[i * k + j] for j in range(n)]
                    q = [(0.5 + .4 * math.cos(6.283 * j / n), 0.5 + .4 * math.sin(6.283 * j / n)) for j in range(n)]
                    self.add(ring, [d[i] * s] * n, [cell(*u) for u in q] if cell else np.array(q) * rs[i] / size, [list(range(n))], mat, col)
        return self

    def grid(self, fn, nu, nv, mat, colour=None, uv=None, flip=False, col=None, two=False):
        """A sheet from fn(u, v) -> point, with smooth normals. `col(u, v)` may shade it."""
        u, v = np.linspace(0, 1, nu + 1), np.linspace(0, 1, nv + 1)
        P = np.array([[fn(a, b) for a in u] for b in v], float)
        du, dv = np.gradient(P, axis=1), np.gradient(P, axis=0)
        N = np.cross(du, dv)
        N = -N if flip else N
        size = SIZE.get(mat, 1.0)
        if uv is None:
            lu = np.linalg.norm(np.diff(P, axis=1), axis=2).sum(1).max()
            lv = np.linalg.norm(np.diff(P, axis=0), axis=2).sum(0).max()
            uv = lambda a, b: (a * lu / size, b * lv / size)
        k = nu + 1
        faces = [[j * k + i, j * k + i + 1, (j + 1) * k + i + 1, (j + 1) * k + i] for j in range(nv) for i in range(nu)]
        base = tint(mat, colour)
        c = np.array([base * (col(a, b) if col else 1.0) for b in v for a in u])
        UV = [uv(a, b) for b in v for a in u]
        self.add(P.reshape(-1, 3), N.reshape(-1, 3), UV, faces, mat, np.clip(c, 0, 1))
        if two:
            self.add(P.reshape(-1, 3), -N.reshape(-1, 3), UV, faces, mat, np.clip(c, 0, 1))
        return self

    def ball(self, c, r, mat, colour=None, nu=16, nv=10, cell=None, shape=None, rot=None, uv_turn=0.0):
        """A sphere or egg. `r` may be three radii; `shape(theta, h)` scales the radius, h from -1 to 1."""
        r = np.ones(3) * np.asarray(r, float)
        R = np.eye(3) if rot is None else rot

        def fn(u, v):
            t, h = u * 2 * math.pi, -math.cos(v * math.pi)
            w = math.sqrt(max(0, 1 - h * h))
            q = np.array([w * math.cos(t), h, w * math.sin(t)]) * r
            return R @ (q * (shape(t, h) if shape else 1.0)) + c
        size = SIZE.get(mat, 1.0)
        uv = cell or (lambda u, v: (u * max(1, round(6.28 * r[0] / size)) + uv_turn, v * 3.14 * r[1] / size + uv_turn))
        first = len(self.n)
        self.grid(fn, nu, nv, mat, colour, uv=uv, flip=True)
        # The grid cannot see across its seam or poles, so mend the normals there.
        N = self.n[first].reshape(nv + 1, nu + 1, 3)
        s = N[:, 0] + N[:, -1]; N[:, 0] = N[:, -1] = s / np.maximum(np.linalg.norm(s, axis=1, keepdims=True), 1e-9)
        for j, k in ((0, 1), (nv, nv - 1)):
            N[j] = N[k].mean(0) / max(np.linalg.norm(N[k].mean(0)), 1e-9)
        return self

    def pillow(self, c, s, mat, colour=None, yaw=0.0, power=3.2, nu=14, nv=6, pitch=0.0, sag=0.0, uv=None):
        """A soft rounded block: cushions, mattresses, sacks, loaves."""
        h, R = np.asarray(s, float) / 2, turn(yaw, pitch)
        sg = lambda a, e: math.copysign(abs(a) ** e, a)

        def fn(u, v):
            t, q = u * 2 * math.pi, (v - 0.5) * math.pi
            e = 2 / power
            w = max(math.cos(q), 0) ** e
            p = np.array([w * sg(math.cos(t), e), sg(math.sin(q), min(1.0, e * 1.5)), w * sg(math.sin(t), e)]) * h
            p[1] -= sag * (1 - (p[0] / h[0]) ** 2) * (1 - (p[2] / h[2]) ** 2) * (p[1] > 0)
            return R @ p + c
        size = SIZE.get(mat, 1.0)
        first = len(self.n)
        k = nu + 1
        self.grid(fn, nu, nv, mat, colour, uv=uv, flip=True)
        if uv is None:      # flat projection keeps the weave straight
            q = (self.p[first] - c)
            self.uv[first] = np.stack([q[:, 0] + q[:, 1] * 0.7, q[:, 2] + q[:, 1] * 0.7], 1) / size
        N = self.n[first].reshape(nv + 1, k, 3)
        s2 = N[:, 0] + N[:, -1]; N[:, 0] = N[:, -1] = s2 / np.maximum(np.linalg.norm(s2, axis=1, keepdims=True), 1e-9)
        N[0], N[-1] = (0, -1, 0), (0, 1, 0)
        return self

    def card(self, at, d, w, h, mat, cell, normal=None, col=None, bend=0.0, up=None, rows=1):
        """A leaf card standing on `at`, growing along d, width across `up`."""
        d = np.asarray(d, float) / np.linalg.norm(d)
        x = np.cross(d, up if up is not None else (0.3, 0.2, 0.9)); x /= np.linalg.norm(x)
        z = np.cross(x, d)
        p, uv, n = [], [], []
        for i in range(rows + 1):
            t = i / rows
            q = np.asarray(at) + d * h * t + z * bend * h * t * t
            for s in (-1, 1):
                p.append(q + x * s * w / 2); uv.append(cell((s + 1) / 2, t)); n.append(z if normal is None else normal)
        f = [[2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2] for i in range(rows)]
        return self.add(p, n, uv, f, mat, col)

    def panel(self, o, u, v, nrm, mat, colour=None, holes=(), step=0.6, lines_u=(), lines_v=(), top=None, wear=0.0, damp=0.0, uvo=None):
        """A flat sheet with rectangular holes, cut into a grid so shade and stains can vary.

        `o` corner, `u`, `v` side vectors in metres, holes = (u0, u1, v0, v1). `top(a)` gives the height at a
        for gables. `damp` darkens the lowest part, `wear` adds large soft stains.
        """
        o, u, v = (np.asarray(q, float) for q in (o, u, v))
        lu, lv = np.linalg.norm(u), np.linalg.norm(v)
        eu, ev = u / lu, v / lv

        def cuts(length, own, extra):
            must = sorted({0.0, round(length, 5)} | {round(q, 5) for q in own if 0 < q < length} | {round(q, 5) for q in extra if 0 < q < length})
            out = [must[0]]
            for q in must[1:]:
                k = max(1, int(math.ceil((q - out[-1]) / step - 0.2)))
                a = out[-1]
                out += [a + (q - a) * (i + 1) / k for i in range(k)]
            return np.array(out)
        us = cuts(lu, [q for h in holes for q in h[:2]], lines_u)
        vs = cuts(lv, [q for h in holes for q in h[2:]], lines_v)
        pts, uv, col, faces, at = [], [], [], [], {}
        base, size = tint(mat, colour), SIZE.get(mat, 1.0)

        def point(i, j):
            if (i, j) in at:
                return at[(i, j)]
            a, b = us[i], vs[j]
            if top is not None:
                b = min(b, top(a))
            q = o + eu * a + ev * b
            pts.append(q)
            if uvo is not None:
                uv.append(((a + uvo[0]) / size, (b + uvo[1]) / size))
            elif abs(ev[1]) > 0.5:
                w = q @ np.abs(eu)
                uv.append((w / size, (q[1]) / size))
            else:
                uv.append((q[0] / size, q[2] / size))
            k = 1.0
            if wear:
                k -= .6 * wear * max(0.0, _soft(q * 0.9)) + wear * 0.4 * _soft(q * 0.35 + 9)
            c = base * k
            if damp:
                g = math.exp(-max(b, 0) / (0.28 + 0.16 * _soft(q * 1.7))) * damp
                c = c * (1 - g) + c * np.array([0.72, 0.62, 0.56]) * g
            col.append(np.clip(c, 0, 1))
            at[(i, j)] = len(pts) - 1
            return at[(i, j)]
        for i in range(len(us) - 1):
            for j in range(len(vs) - 1):
                mu, mv = (us[i] + us[i + 1]) / 2, (vs[j] + vs[j + 1]) / 2
                if any(h[0] < mu < h[1] and h[2] < mv < h[3] for h in holes):
                    continue
                if top is not None and min(vs[j + 1], top(us[i])) - vs[j] < 1e-4 and min(vs[j + 1], top(us[i + 1])) - vs[j] < 1e-4:
                    continue
                faces.append([point(i, j), point(i + 1, j), point(i + 1, j + 1), point(i, j + 1)])
        return self.add(pts, [nrm] * len(pts), uv, faces, mat, np.array(col))


def _soft(q):
    """Cheap smooth variation in space, about -1 to 1."""
    x, y, z = q
    return (math.sin(x * 1.9 + 1.3 * math.sin(z * 1.1 + y)) + math.sin(y * 2.3 + 1.7 * math.sin(x * 0.7) + 2) + math.sin(z * 1.7 + 1.1 * math.sin(y * 1.3 + x))) / 3


def _shut(shape):
    def made(self, *a, **k):
        first = len(self.m)
        shape(self, *a, **k)
        return self.shut(first)
    made.__doc__ = shape.__doc__
    return made


for _n in ("box", "lathe", "tube", "ball", "pillow"):
    setattr(Part, _n, _shut(getattr(Part, _n)))


class Model:
    """A set of named parts, solid boxes, and notes for the importer."""

    def __init__(self, name):
        self.name, self.parts, self.boxes, self.info = name, {}, [], {}

    def part(self, name, pivot=(0, 0, 0), parent=None, shade=True):
        if name not in self.parts:
            self.parts[name] = Part(name, pivot, parent, shade)
        return self.parts[name]

    def solid(self, c, s, yaw=0.0, pitch=0.0, roll=0.0, tag=""):
        """An unseen box that people and things bump into."""
        b = {"at": [round(float(v), 4) for v in c], "size": [round(float(v), 4) for v in s]}
        if yaw or pitch or roll:
            b["turn"] = [pitch, yaw, roll]
        if tag:
            b["tag"] = tag
        self.boxes.append(b)

    def mark(self):
        """Remembers what exists now, for spin()."""
        return set(self.parts), len(self.boxes), set(self.info.get("points", {})), len(self.info.get("lights", []))

    def spin(self, mark, at, yaw):
        """Turns every part, box, point and light made since `mark` about a point."""
        r, at = turn(yaw), np.asarray(at, float)
        go = lambda q: r @ (np.asarray(q, float) - at) + at
        for k, p in self.parts.items():
            if k not in mark[0]:
                p.p, p.n, p.pivot = [(q - at) @ r.T + at for q in p.p], [q @ r.T for q in p.n], go(p.pivot)
        for b in self.boxes[mark[1]:]:
            b["at"] = [round(float(v), 4) for v in go(b["at"])]
            if yaw % 180:
                t = b.get("turn", [0, 0, 0])
                b["turn"] = [t[0], t[1] + yaw, t[2]]
            elif yaw % 360 and "turn" in b:
                b["turn"] = [-b["turn"][0], b["turn"][1], -b["turn"][2]]
        for k, q in self.info.get("points", {}).items():
            if k not in mark[2]:
                self.info["points"][k] = [round(float(v), 4) for v in go(q)]
        for q in self.info.get("lights", [])[mark[3]:]:
            q["at"] = [float(v) for v in go(q["at"])]

    def wobble(self, names, side=.020, up=.026):
        """Bends the named parts a little, all by the same slow wave, so nothing big is quite straight. The ground and doorways stay true."""
        for n in names:
            p = self.parts.get(n)
            for q in (p.p if p else []):
                x, y, z = q.T
                k = np.clip(y / 1.2, 0, 1)
                near = np.clip(np.abs(x) / 1.0 - .7, 0, 1)
                q += np.stack([side * np.sin(y * 1.3 + z * .55 + 1) * k * near, up * np.sin(x * .85 + z * .6 + .5) * np.clip((y - 1) / 1.4, 0, 1) * (.3 + .7 * near), side * np.sin(x * .7 + y * 1.1) * k * near], 1)

    def note(self, **k):
        self.info.update(k)


def cell(atlas_index, n=4, inset=0.012):
    """Maps 0..1 into one cell of an atlas. Row 0 is the top row; v = 1 is the top of the cell."""
    r, c = divmod(atlas_index, n)
    return lambda u, v: ((c + inset + u * (1 - 2 * inset)) / n, 1 - (r + 1 - inset - v * (1 - 2 * inset)) / n)
