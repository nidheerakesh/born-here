"""The stand-in hand of the kitchen: a rounded right hand and forearm with a sleeve, in four poses.

The shape is a soft blend of round-ended bones. It is meshed once, relaxed; every other pose bends that mesh and
then pulls it onto the blend of the bent bones, so fingers stay plump at the joints. Poses are shape keys.
Metres. Wrist at the origin, fingers towards -Z, palm down (-Y), thumb on the left (-X), forearm towards +Z.
Vertex colours: red marks the sleeve, green the nails, blue where blood shows through.

Run:  ~/.local/opt/born-here/bpy/bin/python art/blender/kitchen/hands.py
"""
import json
import os

import bpy
import numpy as np

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../export/kitchen/hands.glb")
CELL = 0.0026
TRIS = 4800
SOFT = 0.006

FINGERS = [  # x of the knuckle, z of the knuckle, lengths, radius, how far it spreads
    (-0.030, -0.082, (0.036, 0.024, 0.019), 0.0108, 0.10),
    (-0.010, -0.088, (0.040, 0.026, 0.020), 0.0112, 0.02),
    (0.011, -0.085, (0.037, 0.025, 0.019), 0.0108, -0.06),
    (0.030, -0.076, (0.029, 0.019, 0.017), 0.0098, -0.16),
]
THUMB = ((-0.026, -0.006, -0.022), (0.036, 0.031, 0.024), 0.0128)

# Bend of the three joints of each finger in degrees, then the three directions of the thumb.
POSES = {
    "rest": ([(14, 16, 10)] * 4, ((-0.62, -0.28, -0.72), (-0.42, -0.16, -0.90), (-0.26, -0.10, -0.96))),
    "grip": ([(66, 84, 50), (70, 86, 52), (72, 86, 52), (74, 84, 50)], ((-0.36, -0.74, -0.56), (0.46, -0.62, -0.62), (0.80, -0.32, -0.50))),
    "pinch": ([(56, 44, 22), (58, 48, 26), (48, 52, 30), (40, 50, 30)], ((-0.42, -0.70, -0.58), (0.10, -0.74, -0.66), (0.20, -0.70, -0.68))),
    "cup": ([(38, 40, 30), (40, 42, 30), (42, 42, 30), (44, 42, 30)], ((-0.62, -0.66, -0.42), (-0.10, -0.90, -0.42), (0.14, -0.88, -0.45))),
}


def unit(v):
    v = np.asarray(v, float)
    return v / np.linalg.norm(v)


def frame(d):
    """A turned set of axes whose -Z looks along d."""
    z = -unit(d)
    x = np.cross((0, 1, 0), z)
    x = unit(x) if np.linalg.norm(x) > 1e-4 else np.array((1.0, 0, 0))
    return np.stack((x, np.cross(z, x), z), 1)


def bones(pose):
    """[(start, end, radius at start, radius at end, axes)] : arm, palm, fingers, thumb."""
    bend, thumb = POSES[pose]
    still = np.eye(3)
    rows = [
        ((0, 0.002, 0.95), (0, 0.001, 0.14), 0.054, 0.034, still),
        ((0, 0.001, 0.14), (0, 0, -0.004), 0.034, 0.0255, still),
    ]
    for x, r0 in ((-0.022, 0.0165), (-0.004, 0.0170), (0.014, 0.0165), (0.0265, 0.0145)):
        z1 = -0.080 if x < 0.02 else -0.070
        rows.append(((x * 0.72, 0, -0.014), (x * 1.06, 0.001, z1), r0, r0 * 0.86, still))
    rows.append(((-0.016, -0.007, -0.012), (-0.026, -0.008, -0.034), 0.0170, 0.0150, still))
    for (x, z, long, r, out), bends in zip(FINGERS, bend):
        at = np.array((x, 0.002, z))
        down = 0.0
        side = np.array((-np.sin(out), 0, -np.cos(out)))
        if pose == "grip":
            side = np.array((-np.sin(out) * 0.2, 0, -np.cos(out * 0.2)))
        for n in range(3):
            down += np.radians(bends[n])
            d = side * np.cos(down) + np.array((0, -1.0, 0)) * np.sin(down)
            right = unit(np.cross(side, (0, 1, 0)))
            axes = np.stack((right, np.cross(-d, right), -d), 1)
            end = at + d * long[n]
            rows.append((at, end, r * (1.0 - 0.05 * n), r * (0.95 - 0.05 * n), axes))
            at = end
    at = np.array(THUMB[0])
    for n in range(3):
        end = at + unit(thumb[n]) * THUMB[1][n]
        rows.append((at, end, THUMB[2] * (1.12 - 0.08 * n), THUMB[2] * (1.02 - 0.07 * n), frame(thumb[n])))
        at = end
    return [(np.asarray(a, float), np.asarray(b, float), r, q, m) for a, b, r, q, m in rows]


def each(p, rows):
    """Distance from points to every bone."""
    out = np.empty((len(rows), len(p)))
    for n, (a, b, r, q, _) in enumerate(rows):
        ab = b - a
        t = np.clip((p - a) @ ab / (ab @ ab), 0, 1)
        near = p - (a + t[:, None] * ab)
        if n == 1:  # the wrist is wider than it is thick
            near = near * np.array((0.94, 1.12, 1.0))
        out[n] = np.linalg.norm(near, axis=1) - (r + (q - r) * t)
    return out


def blend(p, rows):
    """One soft surface, but a finger never melts into its neighbour or into the palm it closes on."""
    d = each(p, rows)
    def soft(some, k):
        m = d[some].min(0)
        return m - k * np.log(np.exp(-(d[some] - m) / k).sum(0))
    body = soft(list(range(0, 7)), SOFT)
    whole = body
    for f in range(5):
        i = 7 + f * 3
        finger = soft([i, i + 1, i + 2], 0.0016)
        k = 0.0045
        root = np.exp(-np.clip(np.linalg.norm(p - rows[i][0], axis=1) / 0.024, 0, 9) ** 2)
        kk = 0.0006 + k * root
        m = np.minimum(whole, finger)
        whole = m - kk * np.log(np.exp(-(whole - m) / kk) + np.exp(-(finger - m) / kk))
    return whole


def slope(p, rows):
    e = 0.0004
    g = np.empty_like(p)
    for n in range(3):
        s = np.zeros(3)
        s[n] = e
        g[:, n] = blend(p + s, rows) - blend(p - s, rows)
    return g / np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-9)


def pull(p, rows, steps, most):
    for _ in range(steps):
        d = np.clip(blend(p, rows), -most, most)
        p = p - slope(p, rows) * d[:, None]
    return p


def surface(rows):
    """Surface nets: one point in every cell the surface passes through."""
    low, high = np.array((-0.10, -0.075, -0.20)), np.array((0.07, 0.075, 0.93))
    n = np.ceil((high - low) / CELL).astype(int)
    ax = [low[i] + CELL * np.arange(n[i]) for i in range(3)]
    grid = np.stack(np.meshgrid(*ax, indexing="ij"), -1)
    v = blend(grid.reshape(-1, 3), rows).reshape(n)
    v[:, :, -2:] = np.maximum(v[:, :, -2:], 0.001)  # the end of the forearm is closed
    inside = v < 0
    c = [slice(None, -1), slice(1, None)]
    corners = np.stack([inside[c[a], c[b], c[d]] for a in (0, 1) for b in (0, 1) for d in (0, 1)])
    cut = corners.any(0) & ~corners.all(0)
    where = np.argwhere(cut)
    number = -np.ones(cut.shape, int)
    number[cut] = np.arange(len(where))
    points = low + (where + 0.5) * CELL
    faces = []
    for axis in range(3):
        a, b = [slice(None)] * 3, [slice(None)] * 3
        a[axis], b[axis] = slice(None, -1), slice(1, None)
        edge = np.argwhere(inside[tuple(a)] != inside[tuple(b)])
        u, w = np.eye(3, dtype=int)[(axis + 1) % 3], np.eye(3, dtype=int)[(axis + 2) % 3]
        for e in edge:
            if (e[[(axis + 1) % 3, (axis + 2) % 3]] < 1).any() or (e >= np.array(cut.shape)).any():
                continue
            q = [number[tuple(e - u - w)], number[tuple(e - w)], number[tuple(e)], number[tuple(e - u)]]
            if min(q) < 0:
                continue
            faces.append(q if inside[tuple(e)] else q[::-1])
    return points, faces


def bend(p, hold, rest, rows):
    """Moves points with the bones they belong to."""
    out = np.zeros_like(p)
    for n, ((a, _, _, _, m), (c, _, _, _, k)) in enumerate(zip(rest, rows)):
        out += hold[n][:, None] * (((p - a) @ m) @ k.T + c)
    return out


def weights(p, rows):
    d = np.maximum(each(p, rows), 0)
    w = 1.0 / (d + 0.0022) ** 4
    return w / w.sum(0)


def nails(rows):
    """Small shiny shells on the ends of the fingers. Returns points and faces, per bone."""
    points, faces, bone = [], [], []
    for f in range(5):
        i = 9 + f * 3
        a, b, _, r, m = rows[i]
        wide, long = r * 0.74, r * 0.92
        top = np.array((0, 1.0, 0)) if f < 4 else unit((-0.55, 0.83, 0))
        ring = 12
        base = len(points)
        for k, (s, up) in enumerate(((0.0, 1.0), (0.55, 0.97), (0.92, 0.80), (1.0, 0.62))):
            for j in range(ring if k else 1):
                t = 2 * np.pi * j / ring
                x, z = np.cos(t) * s * wide, np.sin(t) * s * long
                lift = np.sqrt(max(r * r - x * x, 0)) * 1.0 + 0.0011 * (up - 0.55)
                side = np.cross(top, (0, 0, 1.0))
                local = side * x + top * lift + np.array((0, 0, z - 0.0016))
                points.append(b + m @ local)
                bone.append(i)
        for j in range(ring):
            faces.append((base, base + 1 + (j + 1) % ring, base + 1 + j))
            for k in range(2):
                o, q = base + 1 + k * ring, base + 1 + (k + 1) * ring
                faces.append((o + j, o + (j + 1) % ring, q + (j + 1) % ring, q + j))
    return np.array(points), faces, bone


def to_blender(p):
    return np.stack((p[:, 0], -p[:, 2], p[:, 1]), 1)


def grips():
    """Where each pose holds: between the finger ends for pinch and cup, in the ring of the fist for grip."""
    out = {}
    for pose in POSES:
        r = bones(pose)
        ends = [r[9 + 3 * f][1] for f in range(5)]
        if pose == "rest":
            at = ends[1]
        elif pose == "grip":
            at = np.mean([r[7 + 3 * f][1] + r[8 + 3 * f][4] @ np.array((0, -0.020, 0.0)) for f in (1, 2)], 0)
        elif pose == "pinch":
            at = (ends[0] + ends[1] + 2 * ends[4]) / 4
        else:
            at = np.mean(ends, 0)
        out[pose] = [round(float(c), 4) for c in at]
    return out


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    rest = bones("rest")
    p, faces = surface(rest)
    p = pull(p, rest, 4, 0.002)
    mesh = bpy.data.meshes.new("raw")
    mesh.from_pydata(p.tolist(), [], faces)
    raw = bpy.data.objects.new("raw", mesh)
    bpy.context.collection.objects.link(raw)
    bpy.context.view_layer.objects.active = raw
    mod = raw.modifiers.new("fewer", "DECIMATE")
    mod.ratio = TRIS / (2.0 * len(faces))
    raw.select_set(True)
    bpy.ops.object.modifier_apply(modifier="fewer")
    p = np.array([v.co[:] for v in raw.data.vertices])
    p = pull(p, rest, 3, 0.002)
    faces = [tuple(f.vertices) for f in raw.data.polygons]
    bpy.data.objects.remove(raw)

    hold = weights(p, rest)
    np_, nf, nb = nails(rest)
    first = len(p)
    everything = np.concatenate((p, np_))
    faces += [tuple(first + i for i in f) for f in nf]

    # The sleeve: a turned-up cuff, thicker than the arm.
    sleeve = np.clip((p[:, 2] - 0.118) / 0.004, 0, 1)
    cuff = np.where((p[:, 2] > 0.118) & (p[:, 2] < 0.150), 0.0085, 0.0055)
    out = slope(p, rest)
    out[:, 2] *= 0.2
    everything[:first] += out * (sleeve * cuff)[:, None]

    colour = np.zeros((len(everything), 4))
    colour[:, 3] = 1.0
    colour[:first, 0] = sleeve
    colour[first:, 1] = 1.0
    tips = np.zeros(first)
    for f in range(5):
        for joint, much in ((7 + f * 3, 0.55), (8 + f * 3, 0.45), (9 + f * 3, 1.0)):
            at = rest[joint][1] if joint % 3 == 0 else rest[joint][0]
            tips = np.maximum(tips, much * np.exp(-(np.linalg.norm(p - at, axis=1) / 0.012) ** 2))
    colour[:first, 2] = tips

    mesh = bpy.data.meshes.new("hand")
    mesh.from_pydata(to_blender(everything).tolist(), [], faces)
    mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    layer = mesh.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    layer.data.foreach_set("color", colour.ravel())
    hand = bpy.data.objects.new("hand", mesh)
    bpy.context.collection.objects.link(hand)
    hand.shape_key_add(name="Basis")
    for name in ("grip", "pinch", "cup"):
        rows = bones(name)
        q = bend(p, hold, rest, rows)
        q = pull(q, rows, 6, 0.0022)
        q = q + out * (sleeve * cuff)[:, None]
        k = np.array([rows[b][0] + rows[b][4] @ (rest[b][4].T @ (v - rest[b][0])) for v, b in zip(np_, nb)])
        key = hand.shape_key_add(name=name)
        key.data.foreach_set("co", to_blender(np.concatenate((q, k))).ravel())
        key.value = 0.0
    mat = bpy.data.materials.new("hand")
    mesh.materials.append(mat)
    bpy.ops.object.select_all(action="DESELECT")
    hand.select_set(True)
    bpy.ops.export_scene.gltf(filepath=OUT, use_selection=True, export_morph=True, export_morph_normal=True, export_vertex_color="ACTIVE", export_all_vertex_colors=True, export_texcoords=False)
    with open(OUT.replace(".glb", ".json"), "w") as f:
        json.dump(grips(), f)
        f.write("\n")
    print(grips())
    print("hand:", len(everything), "points,", sum(len(f) - 2 for f in faces), "triangles,", os.path.getsize(OUT) // 1024, "kB")


main()
