"""The shared materials: writes the texture files, one Godot material for each, and their mean colours."""
import json
import os
import numpy as np
import atlases
import textures
from image_out import save
from noise import blur, cloud, normal, smooth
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


POND = """shader_type spatial;
// Still water: two sets of ripples drift across each other, and a pale line laps along the shore. COLOR.r is 0 where it is deep, 1 at the bank.

uniform sampler2D ripples : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float speed = 1.0;

void fragment() {
	float t = TIME * speed;
	vec2 a = texture(ripples, UV * 1.3 + vec2(0.017, 0.011) * t).rg;
	vec2 b = texture(ripples, UV.yx * 0.7 + vec2(-0.012, 0.015) * t).rg;
	float broken = (a.x + b.y - 1.0) * 0.55;
	float shallow = COLOR.r;
	float line = smoothstep(0.80, 0.88, shallow + broken + 0.035 * sin(t * 0.9 + UV.x * 5.0)) * 0.75;
	float second = smoothstep(0.05, 0.0, abs(shallow + broken * 1.4 - 0.62 - 0.05 * sin(t * 0.6 + UV.y * 4.0))) * 0.28;
	float pale = max(line, second);
	vec3 water = mix(vec3(0.045, 0.27, 0.34), vec3(0.15, 0.47, 0.44), smoothstep(0.0, 0.9, shallow));
	ALBEDO = mix(water, vec3(0.86, 0.95, 0.92), pale);
	NORMAL_MAP = vec3((a + b) * 0.5, 1.0);
	NORMAL_MAP_DEPTH = 0.7;
	ROUGHNESS = mix(0.07, 0.5, pale);
	SPECULAR = 0.55;
	ALPHA = mix(mix(0.88, 0.55, shallow), 0.9, pale);
}
"""


def clouds():
    """A few soft, flat-bottomed clouds for the sky's cover picture: white, with the shape in alpha."""
    h, w = 512, 1024
    y, x = np.mgrid[0:h, 0:w].astype(float)
    az, el = x / w * 360, 90 - (y + .5) / h * 180
    r = np.random.default_rng(17)
    bend = cloud(1024, 41, 3, 26, 1.2)[:h]
    thick, light = np.zeros((h, w)), np.zeros((h, w))
    for i in range(17):
        a0, e0, big = (i + .7 * r.random()) * 360 / 17, 8 + 20 * r.random() ** 1.4, 3.2 + 3.6 * r.random()
        far = 1 / max(np.cos(np.radians(e0)), .3)
        t = np.zeros((h, w))
        for k in range(8):
            u = (k + .5) / 8 * 2 - 1
            rad = big * (.30 + .34 * (1 - u * u)) * (.8 + .4 * r.random())
            dx = ((az - a0 - u * big * 1.5 * far + 180) % 360 - 180) / far + bend * .30
            dy = el - e0 - rad * .55 + bend[::-1] * .30
            t = np.maximum(t, np.clip(1.25 - np.hypot(dx / 1.15, dy) / rad, 0, 1))
        t = np.clip(t * 2.4, 0, 1) * smooth(-.8, .8, el - e0 + .35 * bend)      # flat below
        top = np.clip((el - e0) / (big * .8), 0, 1)
        light = np.where(t > thick, .72 + .28 * top, light)
        thick = np.maximum(thick, t)
    a = np.clip(blur(thick, 1.7), 0, 1)
    light = np.where(thick > .02, light, .9)
    out = np.concatenate([np.repeat(np.clip(blur(light, 3), 0, 1)[..., None], 3, -1), a[..., None]], -1)
    save(f"{TEX}/clouds.png", out)
    if not os.path.exists(f"{TEX}/clouds.png.import"):
        with open(f"{TEX}/clouds.png.import", "w") as f:
            f.write('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\ncompress/mode=0\nmipmaps/generate=true\ndetect_3d/compress_to=0\n')


def pond_water():
    """Clear blue-green water with small moving ripples."""
    h = cloud(512, 901, 3, 26, 1.1) * .004 + cloud(512, 902, 12, 60, .8, (1, .5)) * .0015
    save(f"{TEX}/ripple_n.jpg", normal(h, 512 / 3.0), 92)
    _import(f"{TEX}/ripple_n.jpg", True)
    with open(os.path.join(MAT, "pond.gdshader"), "w") as f:
        f.write(POND)
    with open(os.path.join(MAT, "pond.tres"), "w") as f:
        f.write("""[gd_resource type="ShaderMaterial" load_steps=3 format=3]

[ext_resource type="Shader" path="res://art/export/town/mat/pond.gdshader" id="1"]
[ext_resource type="Texture2D" path="res://art/export/town/tex/ripple_n.jpg" id="2"]

[resource]
resource_name = "pond"
shader = ExtResource("1")
shader_parameter/ripples = ExtResource("2")
""")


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

// COLOR.a turns the green: 1 as painted, down to 0.5 towards blue-green, from there to 0 towards gold and then rust.
vec3 turn_hue(vec3 leaf, float a) {
	float cool = a >= 0.5 ? (1.0 - a) * 2.0 : 0.0;
	float warm = a < 0.5 ? (0.5 - a) * 2.0 : 0.0;
	leaf = mix(leaf, leaf.g * vec3(0.17, 0.70, 0.42), cool);
	vec3 autumn = mix(vec3(1.10, 0.80, 0.09), vec3(1.25, 0.40, 0.12), smoothstep(0.5, 1.0, warm));
	return mix(leaf, leaf.g * autumn, min(warm * 1.7, 1.0));
}

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float high = smoothstep(0.05, 1.5, VERTEX.y);
	float gust = 0.6 + 0.4 * sin(TIME * 0.5 + at.x * 0.05);
	VERTEX.x += sin(TIME * 1.7 + at.x * 1.3 + at.y * 2.1) * sway * high * gust;
	VERTEX.z += cos(TIME * 1.3 + at.z * 1.5 + at.y * 1.7) * sway * high * gust;
}

void fragment() {
	vec3 leaf = turn_hue(texture(sheet, UV).rgb, COLOR.a) * COLOR.rgb;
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

// COLOR.a turns the green: 1 as painted, down to 0.5 towards blue-green, from there to 0 towards gold and then rust.
vec3 turn_hue(vec3 leaf, float a) {
	float cool = a >= 0.5 ? (1.0 - a) * 2.0 : 0.0;
	float warm = a < 0.5 ? (0.5 - a) * 2.0 : 0.0;
	leaf = mix(leaf, leaf.g * vec3(0.17, 0.70, 0.42), cool);
	vec3 autumn = mix(vec3(1.10, 0.80, 0.09), vec3(1.25, 0.40, 0.12), smoothstep(0.5, 1.0, warm));
	return mix(leaf, leaf.g * autumn, min(warm * 1.7, 1.0));
}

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
	leaf.rgb = UV.x < -0.5 ? leaf.rgb : turn_hue(leaf.rgb, COLOR.a);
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
    if not only or "clouds" in only:
        clouds()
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
