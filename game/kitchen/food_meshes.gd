class_name FoodMeshes extends RefCounted
## The shape and paint of every kind of piece. Models of the town are used where there are any; eggs, grains,
## crumbs and rounds are made here. Each is made once.

const DIR: String = "res://art/export/town/"

static var _k: Dictionary = Data.dict("kitchen")
static var _made: Dictionary = {}
static var _paint: Dictionary = {}
static var _book: Dictionary = {}


## Drops everything, for the end of the program.
static func forget() -> void:
	_made.clear()
	_paint.clear()


## {mesh, paint: Material, centre: Vector3, scale: Vector3} for a piece. The key tells which pieces share one.
static func key_of(p: FoodPieces.Piece) -> String:
	match p.form:
		"body", "egg": return "%s %d" % [p.kind, FoodPieces.size_step(p.size)]
		"loose": return "loose " + p.kind
	return p.form + " " + p.kind


static func of(p: FoodPieces.Piece) -> Dictionary:
	var key: String = key_of(p)
	if not _made.has(key):
		_made[key] = _make(p)
	return _made[key]


static func _make(p: FoodPieces.Piece) -> Dictionary:
	match p.form:
		"fried": return {"mesh": fried_egg(), "paint": egg_paint(), "centre": Vector3(0, 0.0028, 0), "scale": Vector3.ONE}
		"curd": return {"mesh": blob(0.0095, 3), "paint": plain_paint("curd", Color(1.0, 0.83, 0.36), Color(1, 0.97, 0.9), 0.14), "centre": Vector3.ZERO, "scale": Vector3(1.0, 0.68, 1.0)}
		"omelette", "flat": return {"mesh": round_flat(), "paint": round_paint(p.form), "centre": Vector3.ZERO, "scale": Vector3.ONE}
		"ball": return {"mesh": blob(1.0, 5, 0.05), "paint": plain_paint("dough", Color(0.95, 0.88, 0.74), Color(1, 0.96, 0.88), 0.10), "centre": Vector3.ZERO, "scale": Vector3.ONE}
		"loose":
			var d: Dictionary = _k.loose[p.kind]
			var s: Vector3 = Vector3(d.s[0], d.s[1], d.s[2]) * 0.001
			var c: Array = d.get("col", Ingredients.kinds[p.kind].col)
			var col: Color = Color8(int(c[0]), int(c[1]), int(c[2]))
			return {"mesh": grain() if d.shape == "grain" else crumb(), "paint": plain_paint(p.kind, col, Color.WHITE, 0.10), "centre": Vector3.ZERO, "scale": s}
	var row: Dictionary = _k.pieces[p.kind]
	var step: int = FoodPieces.size_step(p.size)
	var model: String = row.m[step]
	if model == "leaf":
		return {"mesh": leaf(), "paint": plain_paint("leaf", Color(0.20, 0.42, 0.13), Color(0.8, 0.85, 0.5), 0.05), "centre": Vector3.ZERO, "scale": Vector3.ONE * float(row.at[step][1]) * 0.01}
	var m: Mesh = model_mesh("food/" + model)
	var box: AABB = m.get_aabb()
	var first: int = (row.m as Array).find(model)
	var by: float = float(row.at[step][1]) / float(row.at[first][1]) if step > 0 else 1.0
	if first > 0 or step > 0:
		by = float(row.at[step][1]) * 0.02 / maxf(maxf(box.size.x, box.size.z), 0.001) * (1.0 if row.at[step][0] == "disc" else 1.08)
	return {"mesh": m, "paint": food_paint(p.kind), "centre": box.get_center(), "scale": Vector3.ONE * by}


## The first mesh of one of the town's models, and where it sits, without its colliders.
static func parts(file: String) -> Array:
	var key: String = "parts " + file
	if not _made.has(key):
		var rows: Array = []
		var src: Node3D = (load(DIR + file + ".glb") as PackedScene).instantiate()
		for n: Node in src.find_children("*", "MeshInstance3D", true, false):
			var m: MeshInstance3D = n as MeshInstance3D
			if m.name == "lid" or String(m.name).ends_with("_far"):
				continue
			rows.append([m.mesh, m.transform])
		src.free()
		_made[key] = rows
	return _made[key]


static func model_mesh(file: String) -> Mesh:
	return parts(file)[0][0]


static func has_model(kind: String) -> String:
	for dir: String in ["props/", "food/"]:
		if ResourceLoader.exists(DIR + dir + kind + ".glb"):
			return dir + kind
	return ""


# --- Paint ---

static func shader(name: String) -> Shader:
	return load("res://game/kitchen/%s.gdshader" % name) as Shader


static func food_paint(kind: String) -> ShaderMaterial:
	if not _paint.has(kind):
		var town: ShaderMaterial = load(DIR + "mat/sheet.tres") as ShaderMaterial
		var m: ShaderMaterial = ShaderMaterial.new()
		m.shader = shader("food")
		for u: String in ["colours", "bumps", "finish"]:
			m.set_shader_parameter(u, town.get_shader_parameter(u))
		var c: Array = _k.pieces[kind].cooked
		m.set_shader_parameter("cooked", Color8(int(c[0]), int(c[1]), int(c[2])))
		_paint[kind] = m
	return _paint[kind]


static func plain_paint(name: String, col: Color, cooked: Color, glow: float) -> ShaderMaterial:
	var key: String = "plain " + name
	if not _paint.has(key):
		var m: ShaderMaterial = ShaderMaterial.new()
		m.shader = shader("food")
		m.set_shader_parameter("painted", true)
		m.set_shader_parameter("plain", col)
		m.set_shader_parameter("cooked", cooked)
		m.set_shader_parameter("glow", glow)
		m.set_shader_parameter("grain", 420.0)
		_paint[key] = m
	return _paint[key]


static func egg_paint() -> ShaderMaterial:
	if not _paint.has("egg_white"):
		var m: ShaderMaterial = ShaderMaterial.new()
		m.shader = shader("egg")
		_paint["egg_white"] = m
	return _paint["egg_white"]


static func round_paint(form: String) -> ShaderMaterial:
	var key: String = "round " + form
	if not _paint.has(key):
		var m: ShaderMaterial = ShaderMaterial.new()
		m.shader = shader("round")
		m.set_shader_parameter("colour", Color(1.0, 0.80, 0.33) if form == "omelette" else Color(0.96, 0.88, 0.72))
		m.set_shader_parameter("puffed", 1.0)
		_paint[key] = m
	return _paint[key]


# --- Shapes ---

## Turns a profile round the middle. Points are (radius, height); `mark` colours the vertices.
static func _lathe(st: SurfaceTool, line: Array, turns: int, at: Vector3, mark: Color) -> void:
	var rows: int = line.size()
	var base: int = 0 if not st.has_meta("n") else int(st.get_meta("n"))
	var far: float = 0.0
	for q: Vector2 in line:
		far = maxf(far, q.x)
	for j: int in rows:
		var q: Vector2 = line[j]
		var before: Vector2 = line[maxi(j - 1, 0)]
		var after: Vector2 = line[mini(j + 1, rows - 1)]
		var t: Vector2 = (after - before).normalized()
		for i: int in turns + 1:
			var a: float = TAU * i / turns
			st.set_color(mark)
			st.set_uv(Vector2(q.x / far, float(i) / turns))
			st.set_normal(Vector3(cos(a) * -t.y, t.x, sin(a) * -t.y).normalized())
			st.add_vertex(at + Vector3(cos(a) * q.x, q.y, sin(a) * q.x))
	for j: int in rows - 1:
		for i: int in turns:
			var k: int = base + j * (turns + 1) + i
			for n: int in [k, k + turns + 1, k + 1, k + 1, k + turns + 1, k + turns + 2]:
				st.add_index(n)
	st.set_meta("n", base + rows * (turns + 1))


static func fried_egg() -> Mesh:
	if not _made.has("m egg"):
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var white: Array = [Vector2(0.0, 0.0068), Vector2(0.010, 0.0068), Vector2(0.0165, 0.0058), Vector2(0.022, 0.0044), Vector2(0.029, 0.0036), Vector2(0.036, 0.0036), Vector2(0.0405, 0.0035), Vector2(0.0432, 0.0028), Vector2(0.0445, 0.0014), Vector2(0.0438, 0.0)]
		_lathe(st, white, 44, Vector3.ZERO, Color(0, 0, 0))
		var yolk: Array = []
		for n: int in 11:
			var a: float = PI * 0.56 * n / 10.0
			yolk.append(Vector2(sin(a) * 0.0182, 0.0052 + cos(a) * 0.0118))
		_lathe(st, yolk, 28, Vector3(0.0035, 0, -0.002), Color(1, 0, 0))
		_made["m egg"] = st.commit()
	return _made["m egg"]


## A round of size 1 with a soft edge, for omelettes, pancakes and flatbread. Thickness 1 as well.
static func round_flat() -> Mesh:
	if not _made.has("m round"):
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var line: Array = []
		for n: int in 8:
			line.append(Vector2(n / 8.0, 1.0))
		for q: Vector2 in [Vector2(0.95, 0.94), Vector2(0.985, 0.72), Vector2(1.0, 0.4), Vector2(0.985, 0.0)]:
			line.append(q)
		_lathe(st, line, 40, Vector3.ZERO, Color.WHITE)
		_made["m round"] = st.commit()
	return _made["m round"]


## The surface of a liquid or a bed of grains: radius 1, flat.
static func surface() -> Mesh:
	if not _made.has("m surface"):
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var line: Array = []
		for n: int in 13:
			line.append(Vector2(n / 12.0, 0.0))
		_lathe(st, line, 40, Vector3.ZERO, Color.WHITE)
		_made["m surface"] = st.commit()
	return _made["m surface"]


## A long smooth grain of size 1.
static func grain() -> Mesh:
	if not _made.has("m grain"):
		var s: SphereMesh = SphereMesh.new()
		s.radius = 1.0
		s.height = 2.0
		s.radial_segments = 8
		s.rings = 4
		_made["m grain"] = _whitened(s)
	return _made["m grain"]


static func crumb() -> Mesh:
	if not _made.has("m crumb"):
		var s: SphereMesh = SphereMesh.new()
		s.radius = 1.0
		s.height = 2.0
		s.radial_segments = 5
		s.rings = 2
		_made["m crumb"] = _whitened(s)
	return _made["m crumb"]


## A lumpy ball. `detail` is how fine it is, `bumps` how lumpy.
static func blob(r: float, detail: int, bumps: float = 0.30) -> Mesh:
	var key: String = "m blob %s %s" % [r, detail]
	if not _made.has(key):
		var s: SphereMesh = SphereMesh.new()
		s.radius = r
		s.height = r * 2.0
		s.radial_segments = detail * 4
		s.rings = detail * 2
		var a: Array = s.get_mesh_arrays()
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var noise: FastNoiseLite = FastNoiseLite.new()
		noise.seed = 4
		noise.frequency = 0.9
		for n: int in v.size():
			var d: Vector3 = v[n].normalized()
			v[n] *= 1.0 + bumps * noise.get_noise_3dv(d * 1.4)
		a[Mesh.ARRAY_VERTEX] = v
		_made[key] = _whitened(s, a)
	return _made[key]


static func leaf() -> Mesh:
	if not _made.has("m leaf"):
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for side: float in [1.0, -1.0]:
			var row: Array = []
			for n: int in 6:
				var t: float = n / 5.0
				var w: float = sin(pow(t, 0.8) * PI) * 0.42
				row.append([Vector3(t * 2.0 - 1.0, 0.10 * sin(t * PI), -w), Vector3(t * 2.0 - 1.0, 0.02, 0.0), Vector3(t * 2.0 - 1.0, 0.10 * sin(t * PI), w)])
			for n: int in 5:
				for q: int in 2:
					var c: Array = [row[n][q], row[n + 1][q], row[n + 1][q + 1], row[n][q + 1]]
					for k: int in ([0, 1, 2, 0, 2, 3] if side > 0.0 else [0, 2, 1, 0, 3, 2]):
						st.set_normal(Vector3(0, side, 0))
						st.set_color(Color.WHITE)
						st.add_vertex(c[k])
		_made["m leaf"] = st.commit()
	return _made["m leaf"]


static func _whitened(s: PrimitiveMesh, arrays: Array = []) -> Mesh:
	var st: SurfaceTool = SurfaceTool.new()
	var a: Array = arrays if not arrays.is_empty() else s.get_mesh_arrays()
	var m: ArrayMesh = ArrayMesh.new()
	var white: PackedColorArray = PackedColorArray()
	white.resize((a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	white.fill(Color.WHITE)
	a[Mesh.ARRAY_COLOR] = white
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	st.create_from(m, 0)
	st.generate_normals()
	return st.commit()


static func quad() -> Mesh:
	if not _made.has("m quad"):
		_made["m quad"] = QuadMesh.new()
	return _made["m quad"]
