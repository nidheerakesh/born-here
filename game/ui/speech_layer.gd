class_name SpeechLayer extends Control
## What people say, over their heads. Someone near but out of sight is heard as a line below.

const WIDE: float = 420.0

var town: Town
var _bubbles: Dictionary[int, PanelContainer] = {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if not visible or cam == null or World.me() == null:
		return
	var far: float = float(Data.dict("play").speech.far_m)
	var heard: Array[int] = []
	for id: int in town.people.speech:
		var p: Person = World.sim.person(id)
		if p != null and p.place == World.me().place and World.sim.near(World.me(), p.pos, far):
			heard.append(id)
	for id: int in _bubbles.keys():
		if id not in heard:
			_bubbles[id].queue_free()
			_bubbles.erase(id)
	heard.sort()
	var line: float = 0.0
	var taken: Array[Rect2] = []
	for id: int in heard:
		var b: PanelContainer = _bubble(id)
		var text: String = town.people.speech[id].text
		var label: Label = b.get_child(0)
		var head: Vector3 = town.people.views[id].top()
		var seen: bool = id != World.player_id and not cam.is_position_behind(head)
		var at: Vector2 = cam.unproject_position(head) if seen else Vector2.ZERO
		seen = seen and Rect2(Vector2(60, 60), size - Vector2(120, 120)).has_point(at)
		label.text = text if seen else "%s: %s" % [World.sim.person(id).name, text]
		var wide: float = minf(Look.words_font().get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 4.0, WIDE if seen else WIDE * 1.6)
		label.custom_minimum_size.x = wide
		b.size = Vector2.ZERO
		if seen:
			b.position = Vector2(clampf(at.x - b.size.x * 0.5, 12, size.x - b.size.x - 12), clampf(at.y - b.size.y - 10, 12, size.y - b.size.y - 12))
			for r: Rect2 in taken:  # two who talk close together: one above the other
				if r.intersects(Rect2(b.position, b.size)):
					b.position.y = r.position.y - b.size.y - 6.0
			taken.append(Rect2(b.position, b.size))
		else:
			b.position = Vector2((size.x - b.size.x) * 0.5, 110.0 + line)
			line += b.size.y + 8.0


func _bubble(id: int) -> PanelContainer:
	if not _bubbles.has(id):
		var p: PanelContainer = PanelContainer.new()
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_theme_stylebox_override("panel", Look.box(Look.CREAM, Look.INK, 14))
		var l: Label = Look.label("", 22)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		p.add_child(l)
		add_child(p)
		_bubbles[id] = p
	return _bubbles[id]
