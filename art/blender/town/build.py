"""Rebuilds the town's models.

  bpy/bin/python art/blender/town/build.py              everything
  bpy/bin/python art/blender/town/build.py textures     only the textures
  bpy/bin/python art/blender/town/build.py home pot     only these models
"""
import importlib
import json
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import glb          # noqa: E402
import materials    # noqa: E402
from paths import OUT   # noqa: E402

MODULES = ["home", "props", "food", "market", "houses", "places", "trees", "street", "ground"]      # each has NAMES and build(name)


def main(args):
    if not args or "textures" in args:
        materials.build()
    path = os.path.join(OUT, "models.json")
    book = json.load(open(path)) if os.path.exists(path) else {}
    for module in MODULES:
        mod = importlib.import_module(module)
        for name in mod.NAMES:
            if args and name not in args and module not in args:
                continue
            t = time.time()
            m = mod.build(name)
            m.sheet = module != "trees"         # leaves and bark keep their own materials; the rest share one
            glb.shade(m, **getattr(m, "light", {}))
            folder = getattr(m, "folder", "")
            book[name] = {"file": f"{folder}/{name}.glb".lstrip("/"), **glb.write(m, folder)}
            print(f"  {time.time() - t:.1f} s", flush=True)
            json.dump(dict(sorted(book.items())), open(path, "w"), indent=1)
            sizes = getattr(mod, "VESSELS", None)
            if sizes:
                p = os.path.join(OUT, "vessels.json")
                old = json.load(open(p)) if os.path.exists(p) else {}
                json.dump(dict(sorted({**old, **sizes}.items())), open(p, "w"), indent=1)

    if not args or "layout" in args:
        importlib.import_module("layout").write()


if __name__ == "__main__":
    main(sys.argv[1:])
