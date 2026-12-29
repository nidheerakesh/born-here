"""Where things go."""
import os

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", "..", ".."))
OUT = os.path.join(ROOT, "art", "export", "town")
TEX = os.path.join(OUT, "tex")
MAT = os.path.join(OUT, "mat")
DATA = os.path.join(ROOT, "data")
