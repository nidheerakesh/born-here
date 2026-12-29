"""Hard props with holes and joins are modelled in Sculta. Its scripts and their results are kept in sculta/.

Set SCULTA to the program's path to make the results again; without it the stored ones are used.
  SCULTA=/path/to/sculta python sculta.py
"""
import glob
import json
import os
import struct
import subprocess
import numpy as np
from paths import HERE

DIR = os.path.join(HERE, "sculta")


def rebuild():
    for src in sorted(glob.glob(DIR + "/*.sculta")):
        out = src[:-7] + ".glb"
        r = subprocess.run([os.environ["SCULTA"], "eval", "--strict", "--scene", "--out", out, src], capture_output=True, text=True)
        print(os.path.basename(src), (r.stdout + r.stderr).splitlines()[:2])
        r.check_returncode()


def load(name):
    """Points, normals and triangles of a stored result, in Godot's axes."""
    raw = open(os.path.join(DIR, name + ".glb"), "rb").read()
    n = struct.unpack_from("<I", raw, 12)[0]
    doc, data = json.loads(raw[20:20 + n]), raw[28 + n:]

    def read(i):
        a = doc["accessors"][i]
        v = doc["bufferViews"][a["bufferView"]]
        kind = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}[a["componentType"]]
        wide = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
        at, step, size = v.get("byteOffset", 0) + a.get("byteOffset", 0), v.get("byteStride"), wide * kind().itemsize
        if step and step != size:
            return np.stack([np.frombuffer(data, kind, wide, at + step * k) for k in range(a["count"])])
        return np.frombuffer(data, kind, a["count"] * wide, at).reshape(-1, wide)
    P, N, F = [], [], []
    for mesh in doc["meshes"]:
        for prim in mesh["primitives"]:
            q = read(prim["indices"]).ravel().astype(int)
            P.append(read(prim["attributes"]["POSITION"])[q].astype(float)); N.append(read(prim["attributes"]["NORMAL"])[q].astype(float))
    P, N = np.concatenate(P), np.concatenate(N)
    F = np.arange(len(P)).reshape(-1, 3)
    # Corners that share place and direction become one point again.
    key = np.round(np.hstack([P * 2e4, N * 40])).astype(int)
    _, first, back = np.unique(key, axis=0, return_index=True, return_inverse=True)
    F = np.asarray(back).ravel()[F]
    F = F[(F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 0] != F[:, 2])]        # slivers that closed up
    return P[first], N[first], np.unique(F, axis=0)


def draw(part, name, mat, colour=None):
    """Adds a stored result to a part, with texture laid on from the nearest side."""
    from kit import SIZE, tint
    P, N, F = load(name)
    P2, N2, UV, F2, at = [], [], [], [], {}
    size = SIZE.get(mat, 1.0)
    for f in F:
        a = int(np.argmax(np.abs(N[f].mean(0))))
        q = []
        for i in f:
            if (i, a) not in at:
                at[(i, a)] = len(P2)
                P2.append(P[i]); N2.append(N[i])
                UV.append([P[i][2 if a == 0 else 0] / size, P[i][1 if a != 1 else 2] / size])
            q.append(at[(i, a)])
        F2.append(q)
    return part.add(P2, N2, UV, F2, mat, tint(mat, colour))


if __name__ == "__main__":
    rebuild()
