"""Bakes soft shade into the colours and writes a Model as .glb through Blender."""
import json
import os
import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from kit import lin, tint
from materials import BARE, LAYERS
from paths import OUT

CHROME = lin((.86, .87, .88))
AXES = np.array([[1, 0, 0], [0, 0, -1], [0, 1, 0]], float)      # Godot to Blender
SEE_THROUGH = ("glass", "jar", "flame", "leaves", "plants", "water", "pond")


def _rays(n):
    """Even directions over a half ball about +Z, more of them near the pole."""
    i = np.arange(n) + 0.5
    r, a = np.sqrt(i / n), i * 2.399963
    return np.stack([r * np.cos(a), r * np.sin(a), np.sqrt(1 - i / n)], 1)


WARM = np.array([.88, 1.01, 1.05])       # corners go warm and rich, not grey


def shade(model, near=0.9, far=7.0, rays=40, strength=0.70, room=0.28, ground=True):
    """Darkens corners, contacts and the inside of things. `room` adds a slow fall-off far from openings."""
    verts, tris, base = [], [], 0
    for part in model.parts.values():
        if not part.count or not part.shade or part.name.endswith("_far"):
            continue
        p = np.concatenate(part.p)
        verts.append(p)
        tris += [[i + base for i in f] for f, m in zip(part.f, part.m) if m not in SEE_THROUGH]
        base += len(p)
    if not verts:
        return
    tree = BVHTree.FromPolygons([Vector(v) for v in np.concatenate(verts)], tris)
    dirs = _rays(rays)
    for part in model.parts.values():
        if not part.count or not part.shade or part.name.endswith("_far"):
            continue
        skip = np.zeros(part.count, bool)
        for f, m in zip(part.f, part.m):
            if m in SEE_THROUGH or m == "glow":
                skip[f] = True
        shiny = np.zeros(part.count, bool)
        for f, m in zip(part.f, part.m):
            if m in ("metal", "chrome"):
                shiny[f] = True
        P, N, C = np.concatenate(part.p), np.concatenate(part.n), np.concatenate(part.c)
        seen = {}
        tiles = {i for f, m in zip(part.f, part.m) if m in ("roof", "decor") for i in f}        # a chimney must not stain the whole roof, nor a frame its picture
        for i in np.nonzero(~skip)[0]:
            n = N[i]
            key = (*np.round(P[i], 3), *np.round(n, 1))
            k = seen.get(key)
            if k is None:
                x = np.cross(n, (0, 1, 0) if abs(n[1]) < 0.9 else (1, 0, 0)); x /= np.linalg.norm(x)
                D = dirs @ np.stack([x, np.cross(n, x), n])
                at = Vector(P[i] + n * min(0.004, near * 0.03))
                a = b = 0.0
                for d in D:
                    hit = tree.ray_cast(at, Vector(d), far)[3]
                    if ground and d[1] < -0.02:         # the earth round the model also blocks light
                        g = (at[1] + 0.02) / -d[1]
                        hit = g if 0 < g and (hit is None or g < hit) and at[1] > 0 else hit
                    if hit is not None:
                        b += 1
                        if hit < near:
                            a += (1 - hit / near) ** 1.3
                k = (1 - (strength if not shiny[i] else strength * .5) * a / rays) * (1 - room * max(0.0, b / rays - 0.45) / 0.55)
                seen[key] = k
            C[i] = C[i] * (max(k, .90) if i in tiles else k) ** WARM
        part.c = [C]


def back_faces(P, faces):
    """Open sheets of cloth are seen from both sides, closed cushions are not: returns the faces that need a back."""
    key, ids, up = {}, [], {}
    for q in np.round(P, 4):
        ids.append(key.setdefault(tuple(q), len(key)))

    def top(i):
        while up.setdefault(i, i) != i:
            i = up[i]
        return i
    edges = {}
    for f in faces:
        for a, b in zip(f, f[1:] + f[:1]):
            a, b = ids[a], ids[b]
            if a != b:
                up[top(a)] = top(b)
                edges[min(a, b), max(a, b)] = edges.get((min(a, b), max(a, b)), 0) + 1
    loose = {top(a) for (a, _), n in edges.items() if n == 1}
    high = {}
    for i, q in zip(ids, P):
        lo, hi = high.get(top(i), (9e9, -9e9))
        high[top(i)] = min(lo, q[1]), max(hi, q[1])
    loose = {k for k in loose if high[k][1] - high[k][0] > .02}        # nobody looks under a mat
    return [f for f in faces if top(ids[f[0]]) in loose]


def to_sheet(part):
    """Gives a part's solid surfaces the one shared material, and returns for each point its texture layer."""
    layer = np.zeros((part.count, 2))
    cloth = [f for f, m in zip(part.f, part.m) if m == "cloth"]
    if cloth and not part.name.startswith("bed"):         # bedding lies on its mattress
        used = sorted({i for f in cloth for i in f})
        P, N, UV, C = (np.concatenate(q) for q in (part.p, part.n, part.uv, part.c))
        back = back_faces(P, cloth)
        if back:
            new = {i: part.count + k for k, i in enumerate(sorted({i for f in back for i in f}))}
            pick = list(new)
            part.p, part.n, part.uv, part.c = [P, P[pick]], [N, -N[pick]], [UV, UV[pick]], [C, C[pick]]
            part.f += [[new[i] for i in f][::-1] for f in back]
            part.m += ["cloth"] * len(back)
            part.count += len(pick)
            layer = np.zeros((part.count, 2))
    c = np.concatenate(part.c)
    for k, (f, m) in enumerate(zip(part.f, part.m)):
        m = "cloth" if m == "padding" else m
        if m.startswith("trail_"):
            layer[f, 0] = LAYERS.index(m[6:])
            part.m[k] = "trail"
            continue
        if m in LAYERS:
            layer[f] = LAYERS.index(m), 0
        elif m in BARE:
            layer[f] = -1 - BARE[m][1], BARE[m][0]
        else:
            continue
        part.m[k] = "sheet"
    c[layer[:, 0] < -1.5] *= CHROME
    part.c = [c]
    for start, a in part.fade:
        layer[start:start + len(a), 1] = a
    return layer


def write(model, folder="", colour_floor=0.012):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mats, made, tally = {}, {}, {}
    for part in model.parts.values():
        if not part.count:
            ob = bpy.data.objects.new(part.name, None)
        else:
            layer = to_sheet(part) if getattr(model, "sheet", True) else None
            P = np.concatenate(part.p)
            N, UV, C = np.concatenate(part.n), np.concatenate(part.uv), np.clip(np.concatenate(part.c), colour_floor, 1)
            faces = []
            for f in part.f:            # face the way the normals point
                a, b, c = P[f[0]], P[f[1]], P[f[2]]
                g = np.cross(b - a, c - a)
                if len(f) > 3:
                    g = g + np.cross(c - a, P[f[3]] - a)
                faces.append(f if g @ N[f].mean(0) >= 0 else f[::-1])
            q = (P - part.pivot) @ AXES.T
            me = bpy.data.meshes.new(part.name)
            me.from_pydata(q.tolist(), [], faces)
            names = sorted(set(part.m))
            for m in names:
                if m not in mats:
                    mats[m] = bpy.data.materials.new(m)
                    mats[m].use_nodes = True
                    mats[m].node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.7, 0.7, 0.7, 1)
                me.materials.append(mats[m])
            me.polygons.foreach_set("material_index", [names.index(m) for m in part.m])
            me.polygons.foreach_set("use_smooth", [True] * len(faces))
            vi = np.empty(len(me.loops), int); me.loops.foreach_get("vertex_index", vi)
            me.uv_layers.new(name="UVMap").data.foreach_set("uv", UV[vi].astype(np.float32).ravel())
            if {"sheet", "trail"} & set(names):
                me.uv_layers.new(name="Layer").data.foreach_set("uv", (layer * (1, -1) + (0, 1))[vi].astype(np.float32).ravel())     # glTF turns v over
            attr = me.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
            hue, own = getattr(model, "hue", 0.0), np.ones((len(C), 1))          # see turn_hue in leaf.gdshader
            if hue:
                own[sorted({i for f, m in zip(part.f, part.m) if m in ("foliage", "leaves") for i in f} - part.keep)] = 1 + hue / 2 if hue < 0 else .5 - hue / 2
            attr.data.foreach_set("color", np.concatenate([C, own], 1).astype(np.float32).ravel())
            me.normals_split_custom_set((N[vi] @ AXES.T).tolist())
            me.validate(); me.update()
            ob = bpy.data.objects.new(part.name, me)
            tally[part.name] = {"triangles": int(sum(len(f) - 2 for f in faces)), "materials": names}
        made[part.name] = ob
        bpy.context.scene.collection.objects.link(ob)
    for part in model.parts.values():
        at = part.pivot - (model.parts[part.parent].pivot if part.parent else 0)
        made[part.name].location = AXES @ at
        if part.parent:
            made[part.name].parent = made[part.parent]
    info = bpy.data.objects.new("info", None)
    info["town"] = json.dumps({**model.info, "boxes": model.boxes})
    bpy.context.scene.collection.objects.link(info)
    os.makedirs(os.path.join(OUT, folder), exist_ok=True)
    path = os.path.join(OUT, folder, model.name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_apply=False, export_extras=True,
                              export_normals=True, export_tangents=False, export_texcoords=True, export_vertex_color="ACTIVE",
                              export_all_vertex_colors=False, export_active_vertex_color_when_no_material=True,
                              export_materials="EXPORT", export_animations=False, export_skins=False, export_morph=False)
    _import(path, model.info.get("body", "Node3D"))
    far = sum(t["triangles"] for k, t in tally.items() if k.endswith("_far"))
    total = sum(t["triangles"] for t in tally.values()) - far
    names = sorted({m for t in tally.values() for m in t["materials"]})
    print(f"{model.name}: {total} triangles, {far} far, {len(names)} materials, {len(model.boxes)} boxes, {os.path.getsize(path) // 1024} KB", flush=True)
    if os.environ.get("PARTS"):
        import kit
        for k, t in sorted(kit.TALLY.items(), key=lambda q: -q[1])[:45]:
            print(f"   {t:6d} {k}", flush=True)
        for k, t in sorted(tally.items(), key=lambda q: -q[1]["triangles"])[:30]:
            print(f"   {k:28s}{t['triangles']:7d}", flush=True)
    goods = [k for k in model.parts if k.startswith("goods")]
    return {"triangles": total, "far_triangles": far, "materials": names, "parts": len(model.parts), "kb": os.path.getsize(path) // 1024, **({"goods": goods} if goods else {})}


def _import(path, root):
    """Tells Godot to finish the model with post_import.gd."""
    p = path + ".import"
    if os.path.exists(p):
        return
    with open(p, "w") as f:
        f.write(f'[remap]\n\nimporter="scene"\nimporter_version=1\ntype="PackedScene"\n\n[params]\n\nnodes/root_type="{root}"\nnodes/apply_root_scale=true\n'
                'meshes/ensure_tangents=true\nmeshes/generate_lods=true\nmeshes/create_shadow_meshes=true\nmeshes/light_baking=0\n'
                'animation/import=false\nimport_script/path="res://art/blender/town/post_import.gd"\n')
