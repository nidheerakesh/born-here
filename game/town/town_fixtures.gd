class_name TownFixtures extends Node3D
## What moves on fixed things: flames, knobs, running water, the ball, graves. Also where each fixed
## thing is seen, which is not always where its number in data/places.json is.

const TAP_S: float = 2.4

## [{id, kind, place, at}] for aiming. Kinds are those of the map, and door, cabinet and ball.
var spots: Array[Dictionary] = []
var _town: Town
var _tap_until: Dictionary[String, float] = {}
var _clock: float = 0.0
var _left: float = 0.0
var _ball: Node3D
var _hidden: Array[String] = []
var _graves: int = -1
var _stones: Array[Node3D] = []


func build(town: Town) -> void:
	_town = town
	var map: TownMap = World.sim.map
	for f: String in map.fixtures:
		var row: Dictionary = map.fixtures[f]
		spots.append({"id": f, "kind": row.kind, "place": row.place, "at": _seen_at(f, row)})
	for d: Dictionary in town.doors.all:
		if d.main:
			spots.append({"id": "door:" + String(d.place), "kind": "door", "place": d.place, "at": (d.at as Vector3) + Vector3.UP * 1.1})
	if town.buildings.has("clinic"):
		var c: Node3D = town.buildings.clinic.get_node_or_null("cabinet") as Node3D
		if c != null:
			spots.append({"id": "clinic/cabinet", "kind": "cabinet", "place": "clinic", "at": c.global_position + Vector3.UP * 1.0})
	if town.has_mark("green", "kick_off"):
		_ball = town.place("ball", town.mark("green", "kick_off"))
		spots.append({"id": "green/ball", "kind": "ball", "place": "green", "at": _ball.position + Vector3.UP * 0.11})
	World.event.connect(_on_event)
	for f: String in map.fixtures:
		if map.fixtures[f].kind == "tap":
			_stream(f, false)


func _seen_at(f: String, row: Dictionary) -> Vector3:
	var place: String = row.place
	var name_in: String = f.get_slice("/", 1)
	var at: Vector3 = row.pos
	match row.kind:
		"stove":
			return _town.mark(place, "stove_knob_3", at + Vector3.UP * 0.8)  # the knob, as a pot hides the burner
		"tap":
			if f == "farm/well":
				return at + Vector3.UP * 0.9
			return _town.mark(place, "tap_spout", at + Vector3.UP * 1.0)
		"counter": return _town.mark(place, "counter_top", at + Vector3.UP * 0.9)
		"bed": return _town.mark(place, name_in + "_lie", at + Vector3.UP * 0.5)
		"seat": return _town.mark(place, name_in + "_sit", at + Vector3.UP * 0.45)
		"desk": return at + Vector3.UP * 0.85
		"stall": return at + Vector3(0, 0.45, -0.6)
		"water": return at + Vector3(0, 0.1, 0)
	return at + Vector3.UP * 0.15


## While the kitchen moves the flames, the knob and the water of a place itself, the town lets them be.
func hide_at(place: String) -> void:
	if place not in _hidden:
		_hidden.append(place)


func show_at(place: String) -> void:
	_hidden.erase(place)


func _process(delta: float) -> void:
	_clock += delta
	for f: String in _tap_until.keys():
		if _clock > _tap_until[f]:
			_tap_until.erase(f)
			_stream(f, false)
	_left -= delta
	if _left > 0.0:
		return
	_left = 0.25
	for s: Dictionary in spots:
		if s.kind == "stove":
			_flames(s)
	_ball_there()
	_dig()


func _flames(s: Dictionary) -> void:
	var b: Node3D = _town.buildings.get(s.place)
	if b == null or s.place in _hidden:
		return
	var heat: int = int(World.sim.fixture_state.get(s.id, {}).get("heat", 0))
	for n: int in range(1, 5):
		var flame: MeshInstance3D = b.get_node_or_null("stove_flame_%d" % n) as MeshInstance3D
		if flame != null:
			flame.visible = heat > 0 and n == 3
			flame.scale = Vector3(1, [0.0, 0.5, 0.85, 1.25][heat], 1)
	var knob: Node3D = b.get_node_or_null("stove_knob_3") as Node3D
	if knob != null:
		knob.rotation.z = -0.8 * heat


func _on_event(e: Dictionary) -> void:
	if e.type == &"drank" and e.data.get("food", "") == "Water" or e.type == &"washed":
		run_tap_near(World.sim.person(e.actor))


## Water runs for a moment at the tap this person stands at.
func run_tap_near(p: Person) -> void:
	if p == null:
		return
	for s: Dictionary in spots:
		if s.kind == "tap" and s.place == p.place and World.sim.can_reach_fixture(p, s.id):
			_tap_until[s.id] = _clock + TAP_S
			_stream(s.id, true)


func _stream(f: String, on: bool) -> void:
	var b: Node3D = _town.buildings.get(f.get_slice("/", 0))
	var n: Node3D = b.find_child("tap_stream", true, false) as Node3D if b != null else null
	if n != null and f.get_slice("/", 0) not in _hidden:
		n.visible = on


## The ball lies on the green, or moves among those who play with it.
func _ball_there() -> void:
	if _ball == null:
		return
	var with: Array[Person] = []
	for p: Person in World.sim.living():
		if p.activity.get("kind", "") == "ball":
			with.append(p)
	var goal: Vector3 = _town.mark("green", "kick_off")
	if not with.is_empty():
		var who: Person = with[int(_clock / 1.6) % with.size()]
		goal = who.pos + Vector3(sin(who.facing), 0, cos(who.facing)) * 0.5
	var t: Tween = create_tween()
	t.tween_property(_ball, "position", goal, 0.24)
	for s: Dictionary in spots:
		if s.kind == "ball":
			s.at = goal + Vector3.UP * 0.11


## A stone for each of the dead, where they were buried.
func _dig() -> void:
	var graves: Array = World.sim.system(&"npc").get("graves")
	if graves.size() == _graves:
		return
	_graves = graves.size()
	for s: Node3D in _stones:
		s.queue_free()
	_stones.clear()
	for g: Dictionary in graves:
		if not g.has("pos"):
			continue
		_stones.append(_town.place("grave_mound", g.pos))
		var stone: Node3D = _town.place("headstone_%d" % (1 + _stones.size() % 3), (g.pos as Vector3) + Vector3(0, 0, -0.95))
		_stones.append(stone)
		var l: Label3D = Label3D.new()
		l.text = g.name
		l.font = Look.words_font(true)
		l.font_size = 40
		l.pixel_size = 0.0016
		l.modulate = Look.INK
		l.position = Vector3(0, 0.62, 0.12)
		stone.add_child(l)
