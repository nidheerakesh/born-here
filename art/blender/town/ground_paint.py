"""Open ground: mown lawns with wear, and the town's roads, paths, kerbs and puddles."""
import math
import numpy as np
from kit import SIZE, _soft


def patchy(x, z):
    """0 to 1: where feet have worn the grass thin."""
    return min(max(.5 + .8 * _soft((x * .55 + 4, 0, z * .60)) + .35 * _soft((x * 1.7, 2, z * 1.5)), 0), 1)


def turf(p, x0, x1, z0, z1, quiet=False, y=-.012, step=1.0):
    """Short grass; stripes from mowing, and bare soil in front of the goals unless `quiet`."""
    nx, nz = round((x1 - x0) / step), round((z1 - z0) / step)

    def col(u, v):
        x, z = x0 + (x1 - x0) * u, z0 + (z1 - z0) * v
        k = 1.02 + .05 * math.sin(z * 2.1) - .10 * patchy(x, z)
        c = np.array([1.0, 1.02, .92]) * k
        if not quiet:
            w = max(math.exp(-(((abs(x) - 8.6) / 1.3) ** 2 + ((z - 2.2) / 1.5) ** 2)), .6 * math.exp(-((x / 1.6) ** 2 + ((z - 2.2) / 1.4) ** 2)), .5 * math.exp(-((x / .9) ** 2 + ((z + 8.8) / 1.8) ** 2)))
            c = c * (1 - w) + np.array([.80, .62, .52]) * w
        return np.clip(c, 0, 1)
    edge = lambda u, v: min(u, 1 - u, v, 1 - v) < 1e-6
    p.grid(lambda u, v: (x0 + (x1 - x0) * u, y - (.02 if edge(u, v) else 0), z0 + (z1 - z0) * v), nx, nz, "grass", None, uv=lambda u, v: ((x0 + (x1 - x0) * u) / SIZE["grass"], (z0 + (z1 - z0) * v) / SIZE["grass"]), flip=True, col=col)
