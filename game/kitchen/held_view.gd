class_name HeldView extends Node3D
## The picture of what is in the hand: pieces, an egg, a bag of rice, a knife or a spoon. A vessel in the hand
## is drawn by its own VesselView.

const TOOLS: Dictionary = {"knife": "props/knife", "spoon": "props/wooden_spoon"}

var _what: String = ""
var _many: MultiMeshInstance3D
var _solid: Node3D
var _paint: ShaderMaterial
var _scoop: MeshInstance3D


func clear() -> void:
	_what = ""
	visible = false


func show_pieces(some: Array, turn: float) -> void:
	visible = true
	if _solid != null:
		_solid.visible = false
	if _many == null:
		_many = MultiMeshInstance3D.new()
		_many.multimesh = MultiMesh.new()
		_many.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		_many.multimesh.use_colors = true
		_many.multimesh.use_custom_data = true
		add_child(_many)
	var first: FoodPieces.Piece = some[0]
	var d: Dictionary = FoodMeshes.of(first)
	_many.visible = true
	_many.multimesh.mesh = d.mesh
	_many.material_override = d.paint
	if _many.multimesh.instance_count < some.size():
		_many.multimesh.instance_count = nearest_po2(some.size())
	_many.multimesh.visible_instance_count = some.size()
	_what = "pieces"
	for n: int in some.size():
		var p: FoodPieces.Piece = some[n]
		var size: Vector3 = d.scale
		if p.form == "loose":
			size *= 1.0 + minf(p.hyd, 2.4) * 0.2
		elif p.form == "ball":
			size *= clampf(pow(p.g * 0.36, 0.3333), 1.2, 7.0) * 0.01
		elif p.form in FoodPieces.SHEETS:
			size = Vector3(0.085, 0.009, 0.085)
		var heap: Vector3 = Vector3.ZERO
		if some.size() > 1:
			heap = Vector3(p.disc.x, (1.0 - p.disc.length()) * 1.1 - 0.6, p.disc.y) * 0.016 * pow(some.size() / 20.0, 0.333)
		var b: Basis = Basis(Vector3.UP, turn) * Basis(p.turn).scaled_local(size)
		if p.form in ["fried", "omelette", "flat"]:
			b = Basis(Vector3.UP, turn + p.q * TAU) * Basis(Vector3.BACK, 0.10).scaled_local(size)
		_many.multimesh.set_instance_transform(n, Transform3D(b, heap - b * (d.centre as Vector3)))
		_many.multimesh.set_instance_color(n, Color.WHITE)
		_many.multimesh.set_instance_custom_data(n, Color(p.cook, p.brown, 0.7, p.q))


## A whole thing by its kind. `lump` is one egg or onion out of many.
func show_thing(kind: String) -> void:
	visible = true
	if _many != null:
		_many.visible = false
	if _what == kind and _solid != null:
		_solid.visible = true
		return
	_what = kind
	if _solid != null:
		_solid.queue_free()
	_solid = thing(kind)
	add_child(_solid)


## Food in the bowl of the spoon.
func show_scoop(colour: Color, full: bool) -> void:
	if _scoop == null:
		_scoop = MeshInstance3D.new()
		_scoop.mesh = FoodMeshes.blob(1.0, 5, 0.05)
		_paint = FoodMeshes.plain_paint("scoop", Color.WHITE, Color.WHITE, 0.08)
		_scoop.material_override = _paint
		_scoop.scale = Vector3(0.027, 0.009, 0.020)
		add_child(_scoop)
	_scoop.visible = full
	_scoop.position = Vector3(0.125, 0.012, 0)
	_paint.set_shader_parameter("plain", colour)


static func file_of(kind: String) -> String:
	var file: String = TOOLS.get(kind, FoodMeshes.has_model(kind))
	return file if file != "" else "food/flour"


static func thing(kind: String) -> Node3D:
	var n: Node3D = Node3D.new()
	for row: Array in FoodMeshes.parts(file_of(kind)):
		var m: MeshInstance3D = MeshInstance3D.new()
		m.mesh = row[0]
		m.transform = row[1]
		n.add_child(m)
	return n


static func box_of(kind: String) -> AABB:
	var box: AABB = AABB()
	for row: Array in FoodMeshes.parts(file_of(kind)):
		var b: AABB = (row[1] as Transform3D) * (row[0] as Mesh).get_aabb()
		box = b if box.size == Vector3.ZERO else box.merge(b)
	return box
