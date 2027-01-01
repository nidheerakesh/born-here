class_name ThingView extends Node3D
## One thing from the simulation, lying somewhere. Made by TownThings, which also puts it in place.

const PILE_MOST: int = 9

var id: int
var _sign: String = ""
var _food: MeshInstance3D
var _size: Vector3 = Vector3.ONE * 0.1
var _lit: bool = false

static var _line: StandardMaterial3D
static var _models: Dictionary = {}
static var _vessels: Dictionary = {}


func show_item(i: Item) -> void:
	id = i.id
	var pieces: int = pieces_of(i)
	var now: String = "%s %d" % [i.kind, pieces]
	if now != _sign:
		_sign = now
		for c: Node in get_children():
			remove_child(c)
			c.queue_free()
		_food = null
		_make(i, pieces)
		mark(_lit)
	if i.state.has("vessel"):
		_fill(i)


## A soft line round it while it is what the eye points at.
func mark(on: bool) -> void:
	_lit = on
	for g: Node in get_children():
		if g is GeometryInstance3D:
			(g as GeometryInstance3D).material_overlay = _outline() if on else null


## The line is as wide on the screen from afar as from near.
static func outline_from(metres: float) -> void:
	_outline().grow_amount = float(Data.dict("play").outline.wide_per_m) * metres


func is_marked() -> bool:
	return _lit


## The same shape a little larger, seen only from behind.
static func _outline() -> StandardMaterial3D:
	if _line == null:
		var o: Dictionary = Data.dict("play").outline
		_line = StandardMaterial3D.new()
		_line.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_line.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_line.cull_mode = BaseMaterial3D.CULL_FRONT
		_line.grow = true
		_line.albedo_color = Color(o.colour[0], o.colour[1], o.colour[2], o.colour[3])
		var wash: StandardMaterial3D = StandardMaterial3D.new()  # a little light on the thing itself
		wash.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		wash.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		wash.albedo_color = Color(o.wash[0], o.wash[1], o.wash[2], o.wash[3])
		_line.next_pass = wash
	return _line


## Middle of the thing, for aiming at.
func middle() -> Vector3:
	return global_position + Vector3.UP * _size.y * 0.5


func size() -> Vector3:
	return _size


static func pieces_of(i: Item) -> int:
	var one: float = i.def().get("piece_g", 0.0)
	return clampi(ceili(i.amount / one - 0.05), 1, PILE_MOST) if one > 0.0 else 1


## {parts: [[mesh, where in the model, casts a shadow]], size: Vector3} of a model, read once.
static func model(kind: String) -> Dictionary:
	if not _models.has(kind):
		var parts: Array = []
		var box: AABB = AABB()
		if Town.models_once().has(kind):
			var src: Node3D = Town.scene(kind).instantiate()
			for m: MeshInstance3D in src.find_children("*", "MeshInstance3D", true, false):
				if not m.visible or m.name == "lid" and kind != "crop_store":
					continue
				var at: Transform3D = TownScatter._within(m, src)
				parts.append([m.mesh, at])
				box = at * m.get_aabb() if box.size == Vector3.ZERO else box.merge(at * m.get_aabb())
			src.free()
		_models[kind] = {"parts": parts, "size": box.size}
	return _models[kind]


func _make(i: Item, pieces: int) -> void:
	var m: Dictionary = model(i.kind)
	_size = m.size
	var grow: float = 1.0
	if i.def().get("unit", "g") != "count" and not i.def().has("piece_g"):  # a bigger bag for more of it
		grow = clampf(pow(i.amount / 800.0, 0.16), 0.72, 1.25)
	_size *= grow
	for part: Array in m.parts:
		if pieces == 1:
			var one: MeshInstance3D = MeshInstance3D.new()
			one.mesh = part[0]
			one.transform = Transform3D(Basis().scaled(Vector3.ONE * grow), Vector3.ZERO) * (part[1] as Transform3D)
			_plain(one)
			continue
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = part[0]
		mm.instance_count = pieces
		for n: int in pieces:
			mm.set_instance_transform(n, _heap(n, m.size) * (part[1] as Transform3D))
		var many: MultiMeshInstance3D = MultiMeshInstance3D.new()
		many.multimesh = mm
		_plain(many)


func _plain(g: GeometryInstance3D) -> void:
	g.visibility_range_end = 22.0
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(g)


## Where the n-th piece of a heap lies: a middle with a ring round it, then one more layer.
func _heap(n: int, s: Vector3) -> Transform3D:
	var flat: float = maxf(s.x, s.z)
	var layer: int = 0 if n < 6 else 1
	var k: int = n if layer == 0 else n - 6
	var turn: float = float(k) * TAU / (5.0 if layer == 0 else 3.0) + layer * 0.6
	var off: float = 0.0 if layer == 0 and k == 5 else flat * (0.92 if layer == 0 else 0.5)
	return Transform3D(Basis(Vector3.UP, float((n * 97) % 63) * 0.1), Vector3(cos(turn) * off, s.y * 0.8 * layer, sin(turn) * off))


## The food in a pot or bowl: a disc as high as it is full and coloured by what is in it.
func _fill(i: Item) -> void:
	var v: Dictionary = i.state.vessel
	var shape: Dictionary = vessels().get(i.kind, {})
	var g: float = float(v.get("water", 0.0)) + float(v.get("oil", 0.0)) + float(v.get("milk", 0.0))
	var colour: Color = Color(0.66, 0.78, 0.84) * float(v.get("water", 0.0)) + Color(0.98, 0.97, 0.92) * float(v.get("milk", 0.0)) * 4.0 + Color(0.85, 0.65, 0.15) * float(v.get("oil", 0.0)) * 4.0
	var sum: float = float(v.get("water", 0.0)) + 4.0 * float(v.get("milk", 0.0)) + 4.0 * float(v.get("oil", 0.0))
	for l: Dictionary in v.get("items", []):
		var w: float = float(l.get("g", 0.0)) * (1.0 + float(l.get("hyd", 0.0)))
		g += w
		var c: Array = Data.dict("ingredients").kinds.get(l.k, {}).get("col", [200, 180, 140])
		var one: Color = Color(c[0] / 255.0, c[1] / 255.0, c[2] / 255.0).lerp(Color(0.12, 0.07, 0.04), clampf(float(l.get("burn", 0.0)), 0.0, 1.0))
		colour += one * w * 6.0
		sum += w * 6.0
	if g < 1.0 or shape.is_empty():
		if _food != null:
			_food.visible = false
		return
	if _food == null:
		_food = MeshInstance3D.new()
		_food.mesh = CylinderMesh.new()
		(_food.mesh as CylinderMesh).radial_segments = 20
		_food.material_override = StandardMaterial3D.new()
		(_food.material_override as StandardMaterial3D).roughness = 0.45
		_plain(_food)
	_food.visible = true
	colour = colour / sum
	colour.a = 1.0
	(_food.material_override as StandardMaterial3D).albedo_color = colour
	var disc: CylinderMesh = _food.mesh
	if shape.get("flat", false):
		disc.top_radius = 0.09
		disc.bottom_radius = 0.10
		disc.height = clampf(g / 9000.0, 0.012, 0.06)
		_food.position.y = float(shape.floor_y) + disc.height * 0.5
		return
	var full: float = clampf(g / float(shape.holds_ml), 0.08, 1.0)
	var r: float = lerpf(float(shape.inner_radius_bottom), float(shape.inner_radius_top), full)
	disc.top_radius = r
	disc.bottom_radius = float(shape.inner_radius_bottom)
	disc.height = float(shape.inner_height) * full
	_food.position.y = float(shape.floor_y) + disc.height * 0.5


static func vessels() -> Dictionary:
	if _vessels.is_empty():
		_vessels = JSON.parse_string(FileAccess.get_file_as_string(Town.DIR + "vessels.json"))
	return _vessels
