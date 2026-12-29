extends Node3D
## A viewing room for the town's models. Nothing in the game uses it.
## shot options: model=home or town, eye=x,y,z  look=x,y,z  fov=60  time=day|morning|noon|dusk|night|rain  lamps=1  figure=x,y,z
## many pictures in one run: out=/path/name  views=ex,ey,ez>lx,ly,lz>fov|...   saves name_1.png, name_2.png ...
## also row=pot,pan;bowl,cup gap=0.4 deep=0.4 for props in rows, open=door for a part turned open, flames=1, hide=name

const DIR: String = "res://art/export/town/"

var models: Dictionary = {}
var _book: Dictionary = {}


func _ready() -> void:
	if get_tree().current_scene == self:
		shot({})


func shot(o: Dictionary) -> void:
	_book = JSON.parse_string(FileAccess.get_file_as_string(DIR + "models.json"))
	_sky(String(o.get("time", "day")), o.get("low", "0") == "1")
	if o.has("row"):
		var rows: PackedStringArray = String(o.row).split(";")
		for i: int in rows.size():
			_row(rows[i].split(","), float(o.get("gap", "0.4")), i * float(o.get("deep", "0.4")))
	elif o.get("model", "town") == "town":
		_town()
	else:
		for n: String in String(o.model).split(","):
			_place(n, Vector3.ZERO)
	if o.get("ground", "1") == "1" and (o.has("row") or o.get("model", "town") != "town"):
		_floor(String(o.get("floor", "grass")))
	if o.has("figure"):
		_figure(_vec(o.figure))
	for l: Node in find_children("*", "OmniLight3D", true, false):
		(l as OmniLight3D).visible = o.get("lamps", "0") == "1"
	for f: Node in find_children("*_flame_*", "MeshInstance3D", true, false):
		(f as MeshInstance3D).visible = o.get("flames", "0") == "1"
	if o.has("open"):
		for d: String in String(o.open).split(","):
			for n: Node in find_children(d, "MeshInstance3D", true, false):
				(n as Node3D).rotation_degrees.y = float(o.get("angle", "-95"))
	for h: String in String(o.get("hide", "")).split(",", false):
		for n: Node in find_children(h, "", true, false):
			(n as Node3D).visible = false
	var cam: Camera3D = Camera3D.new()
	add_child(cam)
	cam.fov = float(o.get("fov", "60"))
	cam.near = 0.03
	cam.far = 400.0
	var eye: Vector3 = _vec(o.get("eye", "8,3,12"))
	cam.look_at_from_position(eye, _vec(o.get("look", "0,1.2,0")))
	cam.make_current()
	var views: PackedStringArray = String(o.get("views", "")).split("|", false)
	for i: int in views.size():
		var v: PackedStringArray = views[i].split(">")
		cam.look_at_from_position(_vec(v[0]), _vec(v[1]))
		cam.fov = float(v[2]) if v.size() > 2 else 60.0
		for n: int in (8 if i == 0 else 5):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%d.png" % [o.out, i + 1])
		print("view %d: draw calls %d, triangles %d" % [i + 1, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])


func _town() -> void:
	var places: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/places.json")).places
	for id: String in places:
		if _book.has(id):
			_place(id, _vec3(places[id].pos))
	if _book.has("ground"):
		_place("ground", Vector3.ZERO)
	if FileAccess.file_exists(DIR + "scatter.json"):
		var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "scatter.json"))
		for n: String in plan.models:
			for t: Array in plan.models[n]:
				var one: Node3D = _place(n, Vector3(t[0], t[1], t[2]))
				if one != null:
					one.rotation_degrees.y = t[3]
					one.scale = Vector3.ONE * float(t[4])
		for n: String in plan.get("instanced", {}):
			_many(n, plan.instanced[n])


func _place(n: String, at: Vector3) -> Node3D:
	if not _book.has(n):
		push_warning("no model " + n)
		return null
	var node: Node3D = (load(DIR + _book[n].file) as PackedScene).instantiate()
	add_child(node)
	node.position = at
	models[n] = node
	return node


func _many(n: String, spots: Array) -> void:
	var src: Node = (load(DIR + _book[n].file) as PackedScene).instantiate()
	var mesh: MeshInstance3D = src.find_children("*", "MeshInstance3D", true, false)[0]
	var wood: bool = n.begins_with("wood_")       # trees on the hills: seen from afar, so big groups
	var step: float = 120.0 if wood else 16.0
	var cells: Dictionary = {}
	for t: Array in spots:
		var key: Vector2i = Vector2i(floori(t[0] / step), floori(t[2] / step))
		if not cells.has(key):
			cells[key] = []
		cells[key].append(t)
	for key: Vector2i in cells:
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh.mesh
		mm.instance_count = cells[key].size()
		for i: int in mm.instance_count:
			var t: Array = cells[key][i]
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, deg_to_rad(t[3])).scaled(Vector3.ONE * float(t[4])), Vector3(t[0], t[1], t[2])))
		var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
		node.multimesh = mm
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visibility_range_end = 0.0 if wood else 38.0
		add_child(node)
	src.free()


func _row(names: PackedStringArray, gap: float, back: float) -> void:
	for i: int in names.size():
		_place(names[i], Vector3((i - (names.size() - 1) * 0.5) * gap, 0, -back))


func _floor(kind: String) -> void:
	var m: MeshInstance3D = MeshInstance3D.new()
	var p: PlaneMesh = PlaneMesh.new()
	p.size = Vector2(120, 120)
	var mat: StandardMaterial3D = (load(DIR + "mat/%s.tres" % kind) as StandardMaterial3D).duplicate()
	mat.uv1_scale = Vector3(40, 40, 40) if kind == "grass" else Vector3(120, 120, 120)
	mat.vertex_color_use_as_albedo = false
	p.material = mat
	m.mesh = p
	m.position.y = -0.03 if kind == "grass" else -0.001
	add_child(m)


func _figure(at: Vector3) -> void:
	for part: Array in [[0.0, 0.85, 0.11, 0.85], [0.80, 1.45, 0.17, 0.65], [1.47, 1.70, 0.09, 0.23]]:
		var m: MeshInstance3D = MeshInstance3D.new()
		var c: CapsuleMesh = CapsuleMesh.new()
		c.radius = part[2]
		c.height = maxf(part[3], part[2] * 2.0)
		m.mesh = c
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.albedo_color = Color(0.4, 0.42, 0.5)
		m.material_override = mat
		m.position = at + Vector3.UP * (float(part[0]) + float(part[1])) * 0.5
		add_child(m)


func _sky(time: String, low: bool) -> void:
	var env: Environment = Environment.new()
	var sky: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	sun.light_angular_distance = 0.5
	var ambient: float = 1.0
	match time:
		"dusk":
			sun.rotation_degrees = Vector3(-9, 128, 0)
			sun.light_color = Color(1.0, 0.62, 0.36)
			sun.light_energy = 0.9
			sky.sky_top_color = Color(0.24, 0.28, 0.56)
			sky.sky_horizon_color = Color(1.0, 0.60, 0.42)
			sky.ground_horizon_color = Color(0.50, 0.36, 0.38)
			ambient = 0.60
		"night":
			sun.rotation_degrees = Vector3(-38, 40, 0)
			sun.light_color = Color(0.55, 0.66, 0.9)
			sun.light_energy = 0.20
			sky.sky_top_color = Color(0.02, 0.035, 0.11)
			sky.sky_horizon_color = Color(0.07, 0.11, 0.24)
			sky.ground_horizon_color = Color(0.04, 0.06, 0.11)
			ambient = 0.9
		"rain":
			sun.light_energy = 0.25
			sun.rotation_degrees = Vector3(-55, 30, 0)
			sky.sky_top_color = Color(0.45, 0.48, 0.52)
			sky.sky_horizon_color = Color(0.62, 0.64, 0.66)
			sky.ground_horizon_color = Color(0.4, 0.41, 0.4)
		"morning":
			sun.rotation_degrees = Vector3(-24, -52, 0)
			sun.light_color = Color(1.0, 0.84, 0.62)
			sun.light_energy = 1.15
			sky.sky_top_color = Color(0.36, 0.60, 0.88)
			sky.sky_horizon_color = Color(1.0, 0.88, 0.74)
			sky.ground_horizon_color = Color(0.62, 0.62, 0.46)
			ambient = 0.82
		"noon":
			sun.rotation_degrees = Vector3(-66, 24, 0)
			sun.light_color = Color(1.0, 0.97, 0.90)
			sun.light_energy = 1.25
			sky.sky_top_color = Color(0.22, 0.52, 0.90)
			sky.sky_horizon_color = Color(0.74, 0.89, 1.0)
			sky.ground_horizon_color = Color(0.56, 0.66, 0.46)
			ambient = 0.82
		_:
			sun.rotation_degrees = Vector3(-46, 32, 0)
			sun.light_color = Color(1.0, 0.94, 0.82)
			sun.light_energy = 1.2
			sky.sky_top_color = Color(0.25, 0.53, 0.88)
			sky.sky_horizon_color = Color(0.80, 0.90, 0.97)
			sky.ground_horizon_color = Color(0.56, 0.64, 0.46)
			ambient = 0.82
	sky.ground_bottom_color = Color(0.22, 0.21, 0.17)
	sky.sun_angle_max = 3.0
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = ambient
	# Half of the fill light is a warm cream, so shade stays rich instead of turning blue.
	env.ambient_light_color = Color(1.0, 0.90, 0.78) if time != "night" else Color(0.30, 0.38, 0.62)
	env.ambient_light_sky_contribution = 0.45
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.tonemap_white = 3.0
	env.ssao_enabled = not low
	env.ssao_intensity = 1.0
	if time == "rain":
		for p: Node in find_children("puddles", "MeshInstance3D", true, false):
			(p as MeshInstance3D).visible = true
		env.fog_enabled = true
		env.fog_density = 0.006
		env.fog_light_color = Color(0.6, 0.63, 0.66)
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	add_child(we)
	add_child(sun)
	# Rooms take their own soft light; it follows the time of day.
	for p: Node in find_children("RoomProbe", "ReflectionProbe", true, false):
		(p as ReflectionProbe).ambient_color_energy *= {"day": 1.0, "morning": 0.8, "noon": 1.0, "rain": 0.6, "dusk": 0.35, "night": 0.12}.get(time, 1.0)


func _vec(s: String) -> Vector3:
	var a: PackedStringArray = s.split(",")
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


func _vec3(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])
