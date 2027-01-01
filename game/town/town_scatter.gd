class_name TownScatter extends Node3D
## Trees, fences, lamps, grass and flowers, from art/export/town/scatter.json.
## The same model many times is drawn with MultiMesh, in groups small enough to leave out far ones.

const GROUP_M: float = 12.0
const TUFT_M: float = 16.0
const WOOD_M: float = 120.0

## Street lamps, for the light to switch on.
var lamps: Array[OmniLight3D] = []
var glasses: Array[Node3D] = []
var _tufts: Array[MultiMeshInstance3D] = []
## Models that are only grass and flowers.
var _small: Dictionary = {}
var _solid: StaticBody3D = StaticBody3D.new()


func _init() -> void:
	_solid.name = "Solid"
	add_child(_solid)


## {model: its places}, everything to plant.
func plan() -> Dictionary:
	var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Town.DIR + "scatter.json"))
	for n: String in all.instanced:
		_small[n] = true
	return (all.models as Dictionary).merged(all.instanced)


func plant(n: String, spots: Array) -> void:
	if _small.has(n):
		_tuft(n, spots)
	else:
		_model(n, spots)


func level(l: Dictionary) -> void:
	for m: MultiMeshInstance3D in _tufts:
		m.multimesh.visible_instance_count = int(m.multimesh.instance_count * float(l.tufts))
		m.visibility_range_end = float(l.tuft_m)


func _model(n: String, rows: Array) -> void:
	if not Town.models_once().has(n):
		push_warning("No model " + n)
		return
	var src: Node3D = Town.scene(n).instantiate()
	var spots: Array[Transform3D] = []
	for t: Array in rows:
		spots.append(_at(t))
	for m: MeshInstance3D in src.find_children("*", "MeshInstance3D", true, false):
		if m.visible:
			_repeat(m, spots)
	for s: CollisionShape3D in src.find_children("*", "CollisionShape3D", true, false):
		for t: Transform3D in spots:
			var one: CollisionShape3D = CollisionShape3D.new()
			one.shape = s.shape
			one.transform = t * _within(s, src)
			_solid.add_child(one)
	for l: OmniLight3D in src.find_children("*", "OmniLight3D", true, false):
		for t: Transform3D in spots:
			var one: OmniLight3D = l.duplicate()
			one.transform = t * _within(l, src)
			add_child(one)
			lamps.append(one)
	src.free()


func _repeat(m: MeshInstance3D, spots: Array[Transform3D]) -> void:
	var inner: Transform3D = _within(m, m.owner if m.owner != null else m.get_parent())
	var groups: Dictionary[Vector2i, Array] = {}
	for t: Transform3D in spots:
		var key: Vector2i = Vector2i((Vector2(t.origin.x, t.origin.z) / GROUP_M).floor())
		if not groups.has(key):
			groups[key] = []
		groups[key].append(t * inner)
	for key: Vector2i in groups:
		var node: MultiMeshInstance3D = _group(m.mesh, groups[key])
		node.cast_shadow = m.cast_shadow
		node.visibility_range_begin = m.visibility_range_begin
		node.visibility_range_end = m.visibility_range_end
		node.visibility_range_begin_margin = m.visibility_range_begin_margin
		node.visibility_range_end_margin = m.visibility_range_end_margin
		node.material_override = m.material_override
		if m.name.contains("lamp_light"):
			glasses.append(node)


func _tuft(n: String, rows: Array) -> void:
	if not Town.models_once().has(n):
		return
	var src: Node = Town.scene(n).instantiate()
	var mesh: MeshInstance3D = src.find_children("*", "MeshInstance3D", true, false)[0]
	var wood: bool = n.begins_with("wood_")  # trees on the hills, seen from afar
	var step: float = WOOD_M if wood else TUFT_M
	var groups: Dictionary[Vector2i, Array] = {}
	for t: Array in rows:
		var key: Vector2i = Vector2i(floori(t[0] / step), floori(t[2] / step))
		if not groups.has(key):
			groups[key] = []
		groups[key].append(_at(t))
	for key: Vector2i in groups:
		var node: MultiMeshInstance3D = _group(mesh.mesh, groups[key])
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if not wood:
			_tufts.append(node)
	src.free()


func _group(mesh: Mesh, spots: Array) -> MultiMeshInstance3D:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = spots.size()
	for i: int in spots.size():
		mm.set_instance_transform(i, spots[i])
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	node.multimesh = mm
	add_child(node)
	return node


static func _at(t: Array) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(t[3])).scaled(Vector3.ONE * float(t[4])), Vector3(t[0], t[1], t[2]))


## Where a part sits inside its model, without needing the scene tree.
static func _within(n: Node3D, top: Node) -> Transform3D:
	var t: Transform3D = n.transform
	var up: Node = n.get_parent()
	while up != null and up != top:
		if up is Node3D:
			t = (up as Node3D).transform * t
		up = up.get_parent()
	return t
