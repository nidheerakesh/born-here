"""Puts parts that never move or hide together into one, so that a room is drawn in one go; and says how far off the rest are drawn."""
import numpy as np

# How far indoor things are drawn, in metres. Small ones stop sooner; the longest name that fits counts.
INDOORS = {"in_": 22.0, "in_walls": 34.0, "goods": 20.0, "stove": 18.0, "stove_knob": 9.0, "stove_flame": 14.0, "tap": 14.0, "tap_handle": 9.0, "bed": 20.0, "table": 20.0,
           "wardrobe": 14.0, "counter": 22.0, "lamp": 22.0, "desk": 20.0, "cabinet": 18.0, "waiting": 20.0}


def join(m, into, *starts):
    """Moves every part whose name begins with one of `starts` into the part `into`. Bulbs and doors stay on their own."""
    home = m.part(into)
    for name in list(m.parts):
        p = m.parts[name]
        if name == into or not name.startswith(starts) or name.endswith("_bulb") or "_door_" in name:
            continue
        home.f += [[i + home.count for i in f] for f in p.f]
        for k in ("p", "n", "uv", "c", "m"):
            getattr(home, k).extend(getattr(p, k))
        home.count += p.count
        for q in m.parts.values():
            if q.parent == name:
                q.parent = None
        del m.parts[name]


def indoors(m, far, *more):
    """The loose furniture of a building becomes one part, `in_rooms`. Nothing indoors casts a sun shadow: the shell and roof do."""
    join(m, "in_rooms", *[k for k in m.parts if k.startswith("in_") and k != "in_walls"], "chair", "lamp", "shelf", "wardrobe", *more)
    keys = [k for k in INDOORS if any(n.startswith(k) for n in m.parts)]
    m.note(far_from=far, ends={**m.info.get("ends", {}), **{k: INDOORS[k] for k in keys}}, no_shadow=[k + "*" for k in keys])
