"""The shared materials: writes the texture files, one Godot material for each, and their mean colours."""
import json
import os
import numpy as np
import atlases
import textures
from image_out import save
from noise import normal
from paths import MAT, OUT, TEX

# Textures that models tint are brightened so that a pale tint stays pale.
PALE = {"plaster": 1.10, "paint": 1.09, "tile": 1.09, "glaze": 1.10, "cloth": 1.14, "metal": 1.05, "iron": 1.09, "roof": 1.14}
BUMP = {"brick": 0.7, "stone": 0.5, "roof": 0.5, "gravel": 0.6, "soil": 0.5, "bark": 0.6, "weave": 0.5, "food": 0.7, "foliage": 0.35, "grass": 0.35, "asphalt": 0.6}

# Materials without their own textures, or that reuse some. Values are Godot StandardMaterial3D settings.
EXTRA = {
    "glass": {"transparency": 1, "albedo_color": "Color(0.72, 0.8, 0.8, 0.16)", "roughness": 0.04, "metallic_specular": 0.8, "cull_mode": 2},
    "jar": {"transparency": 1, "albedo_color": "Color(0.82, 0.93, 0.92, 0.16)", "roughness": 0.05, "metallic_specular": 0.7},
    "water": {"transparency": 1, "albedo_color": "Color(0.35, 0.68, 0.78, 0.62)", "roughness": 0.03, "metallic_specular": 0.6},
    "flame": {"transparency": 1, "blend_mode": 1, "shading_mode": 0, "cull_mode": 2, "albedo_color": "Color(0.25, 0.5, 1, 0.55)"},
    "glow": {"albedo_color": "Color(1, 0.93, 0.8, 1)", "emission_enabled": "true", "emission": "Color(1, 0.82, 0.55, 1)", "emission_energy_multiplier": 1.0, "roughness": 0.4},
    "plain": {"roughness": 0.55},
    "gloss": {"roughness": 0.14},
    "chrome": {"roughness": 0.13, "metallic": 1.0, "albedo_color": "Color(0.86, 0.87, 0.88, 1)"},
}
RAW = {"glass": (.72, .8, .8), "jar": (.8, .88, .85), "water": (.35, .68, .78), "flame": (.4, .6, 1), "glow": (1, .9, .7), "plain": (1, 1, 1), "gloss": (1, 1, 1), "chrome": (.86, .87, .88)}
CUT = ("leaves", "plants")


def pond_water():
    """Clear blue-green water with small ripples; the normal map can be slid along to make it move."""
    from noise import cloud
    h = cloud(512, 901, 3, 26, 1.1) * .004 + cloud(512, 902, 12, 60, .8, (1, .5)) * .0015
    save(f"{TEX}/ripple_n.jpg", normal(h, 512 / 3.0), 92)
    _import(f"{TEX}/ripple_n.jpg", True)
    _tres("pond", ['normal_enabled = true', 'normal_texture = ExtResource("1")', "normal_scale = 0.5", "transparency = 1", "albedo_color = Color(0.07, 0.30, 0.34, 0.80)",
                   "roughness = 0.06", "metallic_specular = 0.55"], ["ripple_n.jpg"])


def lin(c):
    c = np.asarray(c, float)
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def _import(path, normal_map=False):
    """How Godot should read a texture: compressed for the graphics card, with mipmaps."""
    p = path + ".import"
    if os.path.exists(p):
        return
    with open(p, "w") as f:
        f.write('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\ncompress/mode=2\ncompress/high_quality=false\n'
                f'compress/normal_map={1 if normal_map else 2}\nmipmaps/generate=true\ndetect_3d/compress_to=0\n')


def _tres(name, lines, tex):
    os.makedirs(MAT, exist_ok=True)
    out = [f'[gd_resource type="StandardMaterial3D" load_steps={len(tex) + 1} format=3]\n']
    out += [f'[ext_resource type="Texture2D" path="res://art/export/town/tex/{f}" id="{i}"]' for i, f in enumerate(tex, 1)]
    out += ["\n[resource]", f'resource_name = "{name}"', "vertex_color_use_as_albedo = true"] + lines
    with open(os.path.join(MAT, name + ".tres"), "w") as f:
        f.write("\n".join(out) + "\n")


def surface(name, make, mean):
    colour, orm, ppm = textures.finish(make())
    colour = np.clip(colour * PALE.get(name, 1.0), 0, 1)
    mean[name] = [round(float(v), 4) for v in lin(colour).mean((0, 1))]
    t = make()
    save(f"{TEX}/{name}.jpg", colour, 90)
    save(f"{TEX}/{name}_n.jpg", normal(t["height"], ppm * BUMP.get(name, 1.0)), 92)
    save(f"{TEX}/{name}_r.jpg", orm, 86)
    for s, n in (("", 0), ("_n", 1), ("_r", 0)):
        _import(f"{TEX}/{name}{s}.jpg", n)
    lines = ['albedo_texture = ExtResource("1")', "normal_enabled = true", 'normal_texture = ExtResource("2")',
             'roughness_texture = ExtResource("3")', "roughness_texture_channel = 1",
             "ao_enabled = true", "ao_light_affect = 0.35", 'ao_texture = ExtResource("3")', "ao_texture_channel = 0"]
    if "metal" in t:
        lines += ["metallic = 1.0", 'metallic_texture = ExtResource("3")', "metallic_texture_channel = 2"]
    if name == "cloth":
        lines += ["cull_mode = 2"]
    _tres(name, lines, [f"{name}.jpg", f"{name}_n.jpg", f"{name}_r.jpg"])


def cutout(name, make, mean):
    a = make()
    k = a[..., 3] > 0.5
    mean[name] = [round(float(v), 4) for v in lin(a[..., :3])[k].mean(0)]
    save(f"{TEX}/{name}.png", a)
    _import(f"{TEX}/{name}.png")
    os.makedirs(MAT, exist_ok=True)
    with open(os.path.join(MAT, "leaf.gdshader"), "w") as f:
        f.write(LEAF)
    with open(os.path.join(MAT, name + ".tres"), "w") as f:
        f.write(f'''[gd_resource type="ShaderMaterial" load_steps=3 format=3]

[ext_resource type="Shader" path="res://art/export/town/mat/leaf.gdshader" id="1"]
[ext_resource type="Texture2D" path="res://art/export/town/tex/{name}.png" id="2"]

[resource]
resource_name = "{name}"
shader = ExtResource("1")
shader_parameter/sheet = ExtResource("2")
shader_parameter/sway = 0.03
''')


def thicket(name, make, mean):
    """The coat of round leaf masses: lit softly from behind, and swaying with the leaf cards."""
    surface(name, make, mean)
    with open(os.path.join(MAT, "foliage.gdshader"), "w") as f:
        f.write(FOLIAGE)
    with open(os.path.join(MAT, name + ".tres"), "w") as f:
        f.write(f'''[gd_resource type="ShaderMaterial" load_steps=4 format=3]

[ext_resource type="Shader" path="res://art/export/town/mat/foliage.gdshader" id="1"]
[ext_resource type="Texture2D" path="res://art/export/town/tex/{name}.jpg" id="2"]
[ext_resource type="Texture2D" path="res://art/export/town/tex/{name}_n.jpg" id="3"]

[resource]
resource_name = "{name}"
shader = ExtResource("1")
shader_parameter/sheet = ExtResource("2")
shader_parameter/bumps = ExtResource("3")
shader_parameter/sway = 0.03
''')


FOLIAGE = """shader_type spatial;
// Round masses of leaves. They move with the leaf cards that stand on them.

uniform sampler2D sheet : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bumps : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float sway = 0.03;

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float high = smoothstep(0.05, 1.5, VERTEX.y);
	float gust = 0.6 + 0.4 * sin(TIME * 0.5 + at.x * 0.05);
	VERTEX.x += sin(TIME * 1.7 + at.x * 1.3 + at.y * 2.1) * sway * high * gust;
	VERTEX.z += cos(TIME * 1.3 + at.z * 1.5 + at.y * 1.7) * sway * high * gust;
}

void fragment() {
	vec3 leaf = texture(sheet, UV).rgb * COLOR.rgb;
	ALBEDO = leaf;
	NORMAL_MAP = texture(bumps, UV).rgb;
	NORMAL_MAP_DEPTH = 0.9;
	ROUGHNESS = 0.78;
	SPECULAR = 0.25;
	BACKLIGHT = leaf * 0.35;
}
"""


LEAF = """shader_type spatial;
// Leaves and grass: both sides are lit the same way, light shines through, and the wind moves them a little.
render_mode cull_disabled;

uniform sampler2D sheet : source_color, filter_linear_mipmap_anisotropic;
uniform float sway = 0.03;
uniform float cut = 0.42;

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float high = smoothstep(0.05, 1.5, VERTEX.y);
	float gust = 0.6 + 0.4 * sin(TIME * 0.5 + at.x * 0.05);
	VERTEX.x += sin(TIME * 1.7 + at.x * 1.3 + at.y * 2.1) * sway * high * gust;
	VERTEX.z += cos(TIME * 1.3 + at.z * 1.5 + at.y * 1.7) * sway * high * gust;
}

void fragment() {
	vec4 leaf = UV.x < -0.5 ? vec4(1.0) : texture(sheet, UV);		// petals have no picture, only their own colour
	if (leaf.a < cut) {
		discard;
	}
	ALBEDO = leaf.rgb * COLOR.rgb;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ROUGHNESS = 0.75;
	SPECULAR = 0.25;
	BACKLIGHT = leaf.rgb * COLOR.rgb * 0.55;
}
"""


# One material for almost everything solid. Its textures lie in layers, one for each surface here; a face's second
# texture coordinate says which layer it uses. So a whole house wall, roof, wood and all, is drawn in one go.
LAYERS = ["plaster", "brick", "wood", "paint", "floor", "tile", "roof", "stone", "concrete", "gravel", "soil", "cloth", "metal", "iron",
          "glaze", "weave", "food", "decor", "bark"]
BARE = {"plain": (0.55, 0), "gloss": (0.14, 0), "chrome": (0.13, 1)}        # no texture: roughness, metal
ACROSS = 4

SHEET = """shader_type spatial;
// The town's shared material. UV2.x is the texture layer; below 0 there is no texture: -1 painted, -2 bare metal, and UV2.y is the roughness.

uniform sampler2DArray colours : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2DArray bumps : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2DArray finish : filter_linear_mipmap, repeat_enable;		// red: hollows, green: roughness, blue: metal
varying flat vec2 kind;

void vertex() {
	kind = vec2(round(UV2.x), UV2.y);
}

void fragment() {
	vec3 at = vec3(UV, max(kind.x, 0.0));
	vec3 f = texture(finish, at).rgb;
	if (kind.x < 0.0) {
		ALBEDO = COLOR.rgb;
		ROUGHNESS = kind.y;
		METALLIC = kind.x < -1.5 ? 1.0 : 0.0;
	} else {
		ALBEDO = COLOR.rgb * texture(colours, at).rgb;
		NORMAL_MAP = vec3(texture(bumps, at).rg, 1.0);
		ROUGHNESS = f.g;
		METALLIC = f.b;
		AO = f.r;
		AO_LIGHT_AFFECT = 0.35;
	}
}
"""


TRAIL = """shader_type spatial;
// Worn ground laid over the grass. UV2.x is the texture layer; UV2.y runs from 0 at the rim to 1 on the path, and small stones and hollows break up the line between.
render_mode depth_draw_never;

uniform sampler2DArray colours : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2DArray bumps : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2DArray finish : filter_linear_mipmap, repeat_enable;
varying flat float layer;

void vertex() {
	layer = round(UV2.x);
}

void fragment() {
	vec3 at = vec3(UV, layer);
	vec3 f = texture(finish, at).rgb;
	float broad = texture(finish, vec3(UV * 0.23, layer)).g;
	float edge = UV2.y + (f.r - 0.8) * 0.5 + (broad - 0.85) * 1.2;
	ALBEDO = COLOR.rgb * texture(colours, at).rgb;
	NORMAL_MAP = vec3(texture(bumps, at).rg, 1.0);
	ROUGHNESS = f.g;
	ALPHA = smoothstep(0.12, 0.85, edge) * smoothstep(0.0, 0.12, UV2.y);
}
"""


def sheet():
    """Lays the finished textures side by side in three big pictures, which Godot cuts into layers."""
    import bpy
    down = -(-len(LAYERS) // ACROSS)
    for end, q in (("", 90), ("_n", 93), ("_r", 86)):
        big = np.zeros((down * 1024, ACROSS * 1024, 3), np.float32)
        for i, name in enumerate(LAYERS):
            img = bpy.data.images.load(f"{TEX}/{name}{end}.jpg")
            img.colorspace_settings.name = "Non-Color"
            w, h = img.size
            a = np.empty(w * h * 4, np.float32); img.pixels.foreach_get(a)
            a = a.reshape(h, w, 4)[::-1, :, :3]
            bpy.data.images.remove(img)
            while len(a) < 1024:            # small ones are stretched smoothly; they repeat, so the far side is the neighbour
                for ax in (0, 1):
                    n, p = np.roll(a, -1, ax), np.roll(a, 1, ax)
                    a = np.stack([a * .75 + p * .25, a * .75 + n * .25], ax + 1).reshape([k * (2 if j == ax else 1) for j, k in enumerate(a.shape)])
            r, c = divmod(i, ACROSS)
            big[r * 1024:(r + 1) * 1024, c * 1024:(c + 1) * 1024] = a
        path = f"{TEX}/sheet{end}.jpg"
        save(path, big, q)
        if not os.path.exists(path + ".import"):
            with open(path + ".import", "w") as f:
                f.write('[remap]\n\nimporter="2d_array_texture"\ntype="CompressedTexture2DArray"\n\n[params]\n\ncompress/mode=2\n'
                        f'compress/high_quality={"true" if end == "_n" else "false"}\ncompress/channel_pack={0 if end == "" else 1}\nmipmaps/generate=true\nslices/horizontal={ACROSS}\nslices/vertical={down}\n')
    for name, code in (("sheet", SHEET), ("trail", TRAIL)):
        with open(os.path.join(MAT, name + ".gdshader"), "w") as f:
            f.write(code)
        with open(os.path.join(MAT, name + ".tres"), "w") as f:
            f.write("""[gd_resource type="ShaderMaterial" load_steps=5 format=3]

[ext_resource type="Shader" path="res://art/export/town/mat/NAME.gdshader" id="1"]
[ext_resource type="Texture2DArray" path="res://art/export/town/tex/sheet.jpg" id="2"]
[ext_resource type="Texture2DArray" path="res://art/export/town/tex/sheet_n.jpg" id="3"]
[ext_resource type="Texture2DArray" path="res://art/export/town/tex/sheet_r.jpg" id="4"]

[resource]
resource_name = "NAME"
shader = ExtResource("1")
shader_parameter/colours = ExtResource("2")
shader_parameter/bumps = ExtResource("3")
shader_parameter/finish = ExtResource("4")
""".replace("NAME", name))


JOBS = {**{k: (surface, f) for k, f in textures.ALL.items()}, "food": (surface, atlases.food), "decor": (surface, atlases.decor),
        "leaves": (cutout, atlases.leaves), "plants": (cutout, atlases.plants), "foliage": (thicket, atlases.foliage)}


def build(only=None):
    path = os.path.join(OUT, "mat", "means.json")
    mean = json.load(open(path)) if os.path.exists(path) else {}
    for name, (kind, make) in JOBS.items():
        if not only or name in only:
            kind(name, make, mean)
            print("texture", name, flush=True)
    if not only or "pond" in only:
        pond_water()
    if not only or "sheet" in only or set(only) & set(LAYERS):
        sheet()
    mean["pond"] = [.07, .30, .34]
    for name, keys in EXTRA.items():
        _tres(name, [f"{k} = {v}" for k, v in keys.items()], [])
        mean[name] = list(RAW[name]) if name not in ("plain", "gloss") else [1, 1, 1]
    json.dump(dict(sorted(mean.items())), open(path, "w"), indent=1)


if __name__ == "__main__":
    import sys
    build(sys.argv[1:])
