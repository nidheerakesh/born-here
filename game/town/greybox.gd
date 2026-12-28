extends Node3D
## Labelled boxes at the final positions. Replaced by the real town in wave 2.

const COLOURS: Dictionary = {"home": Color(0.75, 0.55, 0.4), "market": Color(0.6, 0.65, 0.4), "clinic": Color(0.6, 0.75, 0.8), "farm": Color(0.45, 0.6, 0.35), "tea_stall": Color(0.7, 0.6, 0.35)}


func _ready() -> void:
	_box(Vector3(10, -0.05, 0), Vector3(140, 0.1, 70), Color(0.42, 0.5, 0.34))
	_box(Vector3(6, 0.01, 0), Vector3(100, 0.04, 4), Color(0.55, 0.36, 0.26))
	var map: TownMap = World.sim.map
	for id: String in map.places:
		var s: Array = map.places[id].size
		var open: bool = map.places[id].kind in ["farm", "market"]
		var tall: float = 0.1 if open else float(s[1])
		_box(map.centre(id) + Vector3.UP * tall * 0.5, Vector3(s[0], tall, s[2]), COLOURS.get(map.places[id].kind, Color(0.6, 0.58, 0.55)))
		_label(map.places[id].name, map.centre(id) + Vector3.UP * (tall + 1.2), 160)
		_box(map.door(id) + Vector3.UP * 0.06, Vector3(1.4, 0.12, 1.4), Color(0.25, 0.2, 0.18))


func _box(at: Vector3, size: Vector3, colour: Color) -> void:
	var m: MeshInstance3D = MeshInstance3D.new()
	var b: BoxMesh = BoxMesh.new()
	var c: StandardMaterial3D = StandardMaterial3D.new()
	c.albedo_color = colour
	b.size = size
	b.material = c
	m.mesh = b
	m.position = at
	add_child(m)


func _label(text: String, at: Vector3, size: int) -> void:
	var l: Label3D = Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.01
	l.outline_size = 24
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position = at
	add_child(l)
