extends Node3D
## A viewing room for the town's models. Nothing in the game uses it.
## shot options: model=home or town, eye=x,y,z  look=x,y,z  fov=60  time=day|morning|noon|dusk|night|rain  lamps=1  figure=x,y,z
## many pictures in one run: out=/path/name  views=ex,ey,ez>lx,ly,lz>fov|...   saves name_1.png, name_2.png ...
## also row=pot,pan;bowl,cup gap=0.4 deep=0.4 for props in rows, open=door for a part turned open, flames=1, hide=name

const DIR: String = "res://art/export/town/"

## How the sun's shadow and the soft corner shade are set. The game's own scene can copy these numbers.
const NORMAL: Dictionary = {shadow_bands = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS, shadow_to = 60.0, corner_shade = true}
const LOW: Dictionary = {shadow_bands = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, shadow_to = 30.0, corner_shade = false}

## Light haze: far hills turn paler and bluer. Colour by time of day, and how thick it is.
const HAZE: Dictionary = {day = Color(0.66, 0.80, 0.94), morning = Color(0.92, 0.84, 0.80), noon = Color(0.64, 0.80, 0.95), dusk = Color(0.80, 0.52, 0.50), night = Color(0.05, 0.08, 0.17)}
const HAZE_DENSITY: float = 0.0017

## How strongly the clouds in tex/clouds.png show, by time of day. They are added to the sky's own colour.
const CLOUDS: Dictionary = {day = Color(0.66, 0.50, 0.20), morning = Color(0.60, 0.40, 0.20), noon = Color(0.70, 0.50, 0.18), dusk = Color(0.55, 0.26, 0.12), night = Color(0.030, 0.036, 0.055), rain = Color(0.10, 0.10, 0.10)}

## Where the cost is measured (option cost=1): from, to and width of view.
const COST_VIEWS: Dictionary = {
	"home, near": "-31.6,2.2,-1.2>-36,1.6,-12>58",
	"street, from home": "-36,1.7,-2.5>10,2,1>65",
	"inside home": "-33.2,1.62,-9.6>-38.6,1.1,-17>65",
	"market, near": "5,2.4,4.6>13,1.5,14>62",
	"market, far": "-25,1.7,1>13,2,14>60",
	"green, near": "-34.5,2.2,18.5>-23,1.2,33>62",
	"green, far": "8,1.7,3>-23,1.2,33>60",
}

var models: Dictionary = {}
var _book: Dictionary = {}


func _ready() -> void:
	if get_tree().current_scene == self:
		shot({})


func shot(o: Dictionary) -> void:
	_book = JSON.parse_string(FileAccess.get_file_as_string(DIR + "models.json"))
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
	_sky(String(o.get("time", "day")), o.get("low", "0") == "1")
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
	if o.get("cost", "0") == "1":
		views = PackedStringArray(COST_VIEWS.values())
	for i: int in views.size():
		var v: PackedStringArray = views[i].split(">")
		cam.look_at_from_position(_vec(v[0]), _vec(v[1]))
		cam.fov = float(v[2]) if v.size() > 2 else 60.0
		for n: int in (8 if i == 0 else 5):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%d.png" % [o.out, i + 1])
		_count(COST_VIEWS.keys()[i] if o.get("cost", "0") == "1" else "view %d" % (i + 1))
		if o.get("who", "0") == "1":
			_who(cam)


## Option who=1: which models are in view and how heavy they are at full detail, heaviest first.
func _who(cam: Camera3D) -> void:
	var sum: Dictionary = {}
	for n: Node in find_children("*", "GeometryInstance3D", true, false):
		var g: GeometryInstance3D = n as GeometryInstance3D
		var box: AABB = g.global_transform * g.get_aabb()
		var mid: Vector3 = box.get_center()
		var away: float = cam.global_position.distance_to(mid)
		if not g.is_visible_in_tree() or away < g.visibility_range_begin or (g.visibility_range_end > 0.0 and away > g.visibility_range_end):
			continue
		var seen: bool = true
		for f: Plane in cam.get_frustum():
			seen = seen and f.distance_to(mid) < box.size.length() * 0.5
		if not seen:
			continue
		var many: bool = g is MultiMeshInstance3D
		var mesh: Mesh = (g as MultiMeshInstance3D).multimesh.mesh if many else (g as MeshInstance3D).mesh
		var row: Array = sum.get_or_add("%s %s%s" % ["many" if many else String(g.owner.scene_file_path.get_file().trim_suffix(".glb")), g.name if not many else mesh.resource_path.get_file(), "" if g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF else " +shadow"], [0, 0, 0])
		row[0] += 1
		row[1] += mesh.get_surface_count()
		for i: int in mesh.get_surface_count():
			row[2] += mesh.surface_get_array_index_len(i) / 3 * ((g as MultiMeshInstance3D).multimesh.instance_count if many else 1)
	var names: Array = sum.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return sum[a][2] > sum[b][2])
	for n: String in names.slice(0, 25):
		print("   %7d triangles %4d surfaces %3d times  %s" % [sum[n][2], sum[n][1], sum[n][0], n])


## The engine's own count for the last picture: everything, and the part of it that is shadows.
func _count(title: String) -> void:
	var port: RID = get_viewport().get_viewport_rid()
	var got: Array[int] = []
	for what: int in [RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME]:
		for kind: int in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]:
			got.append(RenderingServer.viewport_get_render_info(port, kind, what))
	print("%s: %d draws (%d shadow), %d triangles (%d shadow)" % [title, got[0] + got[1], got[1], got[2] + got[3], got[3]])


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
	var step: float = 120.0 if wood else 24.0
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
	var q: Dictionary = LOW if low else NORMAL
	sun.shadow_enabled = true
	sun.directional_shadow_mode = q.shadow_bands
	sun.directional_shadow_max_distance = q.shadow_to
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
	sky.sky_cover = load(DIR + "tex/clouds.png") as Texture2D
	sky.sky_cover_modulate = CLOUDS.get(time, CLOUDS.day)
	if HAZE.has(time):
		env.fog_enabled = true
		env.fog_density = HAZE_DENSITY
		env.fog_light_color = HAZE[time]
		env.fog_sky_affect = 0.0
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
	env.ssao_enabled = q.corner_shade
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
