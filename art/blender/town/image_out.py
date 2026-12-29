"""Writes numpy images as jpg or png through Blender."""
import os
import bpy
import numpy as np


def save(path, a, quality=90):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    h, w = a.shape[:2]
    has_alpha = a.shape[2] == 4
    px = np.ones((h, w, 4), np.float32)
    px[..., :a.shape[2]] = np.clip(a, 0, 1)
    img = bpy.data.images.new("out", w, h, alpha=has_alpha)
    img.colorspace_settings.name = "Non-Color"
    img.alpha_mode = "CHANNEL_PACKED"
    img.pixels.foreach_set(px[::-1].ravel())
    img.file_format = "PNG" if path.endswith("png") else "JPEG"
    img.filepath_raw = path
    img.save(quality=quality) if path.endswith("jpg") else img.save()
    bpy.data.images.remove(img)
