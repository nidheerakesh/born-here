class_name TownThings extends Node3D
## Every thing of the simulation that can be seen: on floors, shelves, stalls, stoves. What is in a
## hand is held by the person, and what is in a bag is out of sight.

const EVERY: float = 0.25
## These are part of the buildings, so only what lies in them is drawn.
const BUILT_IN: Array[String] = ["shelf", "stall_box"]
const WIDE: Array[String] = ["pot", "pan", "steam", "basket", "board"]

var views: Dictionary[int, ThingView] = {}
var _town: Town
var _left: float = 0.0
## Where a container keeps its things: {container id: {wide: [spots], small: [spots]}}.
var _spots: Dictionary[int, Dictionary] = {}
## Which spot each thing or kind has: {container id: {key: [group, number]}}. Kept while it is there.
var _kept: Dictionary[int, Dictionary] = {}
var _lifted: Dictionary[int, Array] = {}
## {place: ids} of what hide_at() took out of sight.
var _hidden: Dictionary[String, Array] = {}
var _cards: Dictionary[int, MeshInstance3D] = {}


func build(town: Town) -> void:
	_town = town
	sync()


func renew() -> void:
	for id: int in views.keys():
		views[id].free()
	views.clear()
	_kept.clear()
	_spots.clear()
	_lifted.clear()
	_hidden.clear()
	sync()


## While another view draws these things, as the kitchen does, the town does not. Without ids it is the
## vessels that stand about in that place, and not those on its shelves.
func hide_at(place: String, ids: Array = []) -> void:
	if ids.is_empty():
		for i: Item in World.sim.lying_in(place):
			if ThingFacts.is_vessel(i):
				ids.append(i.id)
	_hidden[place] = ids
	sync()


func show_at(place: String) -> void:
	_hidden.erase(place)
	sync()


func _process(delta: float) -> void:
	_left -= delta
	if _left <= 0.0:
		_left = EVERY
		sync()


## Brings what is shown in line with the simulation.
func sync() -> void:
	var sim: Sim = World.sim
	var seen: Dictionary[int, bool] = {}
	for i: Item in sim.lying_in("street"):
		_show(i, i.where.pos, seen)
	for place: String in sim.map.places:
		for i: Item in sim.lying_in(place):
			_show(i, i.where.pos, seen)
	for id: int in views.keys():
		if not seen.has(id):
			views[id].queue_free()
			views.erase(id)
	for box: int in _kept.keys():
		if sim.item(box) == null:
			_kept.erase(box)
	_price_cards()


func _show(i: Item, at: Vector3, seen: Dictionary[int, bool]) -> void:
	if i.kind not in BUILT_IN:
		var v: ThingView = views.get(i.id)
		if v == null:
			v = ThingView.new()
			views[i.id] = v
			add_child(v)
			v.rotation.y = float((i.id * 37) % 20 - 10) * 0.02
		v.show_item(i)
		v.position = at if i.where.in == "item" else _lift(i, at)
		v.visible = not _hidden.values().any(func(ids: Array) -> bool: return i.id in ids)
		seen[i.id] = true
	if i.def().has("holds_g"):
		_show_inside(i, seen)


## Things in a box, shelf or basket. Same things that come one by one are stacked.
func _show_inside(box: Item, seen: Dictionary[int, bool]) -> void:
	var inside: Array[Item] = World.sim.contents(box.id)
	if not _spots.has(box.id) or box.kind not in BUILT_IN:
		_spots[box.id] = _spots_of(box)
	if not _kept.has(box.id):
		_kept[box.id] = {}
	var kept: Dictionary = _kept[box.id]
	var here: Dictionary = {}
	for i: Item in inside:
		here[_key(i)] = true
	for k: String in kept.keys():
		if not here.has(k):
			kept.erase(k)
	var stacked: Dictionary = {}
	for i: Item in inside:
		var k: String = _key(i)
		if not kept.has(k):
			kept[k] = _free_spot(box.id, i.kind in WIDE)
		var row: Array = _spots[box.id][kept[k][0]]
		var at: Vector3 = row[int(kept[k][1]) % row.size()]
		var n: int = stacked.get(k, 0)
		stacked[k] = n + 1
		_show(i, at + _stack(i.kind, n) + Vector3.UP * 0.03 * (int(kept[k][1]) / row.size()), seen)


static func _key(i: Item) -> String:
	return i.kind if i.def().get("unit", "g") == "count" and not i.state.has("vessel_full") else str(i.id)


static func _stack(kind: String, n: int) -> Vector3:
	var s: Vector3 = ThingView.model(kind).size
	match kind:
		"plate": return Vector3.UP * 0.014 * n
		"bowl": return Vector3.UP * 0.024 * n
		"spoon", "knife": return Vector3(0.035 * n, 0, 0)
		"board": return Vector3.UP * (s.y + 0.002) * n
	return Vector3.UP * s.y * 0.72 * n


func _free_spot(box: int, wide: bool) -> Array:
	var group: String = "wide" if wide and not (_spots[box].wide as Array).is_empty() else "small"
	var taken: Dictionary = {}
	for k: String in _kept[box]:
		if _kept[box][k][0] == group:
			taken[_kept[box][k][1]] = true
	var n: int = 0
	while taken.has(n):
		n += 1
	return [group, n]


## The spots of a container, from the marks its building's model carries.
func _spots_of(box: Item) -> Dictionary:
	var place: String = World.sim.item_place(box)
	var at: Vector3 = World.sim.item_pos(box)
	var marks: Array[Vector3] = []
	var first: String = "shelf_slot_"
	if place == "market":
		first = "stall_%d_slot_" % (1 + clampi(roundi((at.x - 7.0) / 7.0), 0, 2))
	elif place == "tea_stall" and box.kind == "stall_box":
		first = "goods_slot_"
	var n: int = 1
	while box.kind in BUILT_IN and _town.has_mark(place, first + str(n)):
		marks.append(_town.mark(place, first + str(n)))
		n += 1
	if marks.is_empty():
		return _heaped(box, at)
	var wide: Array[Vector3] = []
	var small: Array[Vector3] = []
	if first == "goods_slot_":
		return {"wide": wide, "small": marks}
	if place == "market":
		# the third stall sells pots as well as food: they get the back row
		for m: int in marks.size():
			if m >= 6 and "stall_3" in first:
				wide.append(marks[m])
			else:
				small.append(marks[m] + Vector3(-0.17, 0, 0))
		for m: int in mini(marks.size(), 6 if "stall_3" in first else 9):
			small.append(marks[m] + Vector3(0.17, 0, 0))
		if "stall_3" in first:
			wide.append(marks[7] + Vector3(-0.35, 0, 0))
			wide.append(marks[7] + Vector3(0.35, 0, 0))
		return {"wide": wide, "small": small}
	var gap: float = marks[0].distance_to(marks[1])
	var top: int = marks.size() / 2
	for m: int in range(top, marks.size()):
		wide.append(marks[m])
	for deep: float in [-0.055, 0.055]:
		for m: int in top:
			for side: float in [-0.27, 0.0, 0.27]:
				small.append(marks[m] + Vector3(side * gap, 0, deep))
	if place != "tea_stall":  # two more wide spots on the counter below
		var counter: Vector3 = _town.mark(place, "counter_top", at + Vector3.UP * 0.9)
		wide.append(counter + Vector3(-0.42, 0, -0.08))
		wide.append(counter + Vector3(0.42, 0, -0.08))
	return {"wide": wide, "small": small}


## Loose in a basket, a crop box or anything without marks.
func _heaped(box: Item, at: Vector3) -> Dictionary:
	var base: Vector3 = views[box.id].position if views.has(box.id) else at
	var out: Array[Vector3] = []
	var big: bool = box.kind == "crop_store"
	for n: int in 12:
		var a: float = n * 2.4
		var r: float = (0.1 + 0.05 * n) if big else 0.02 + 0.011 * n
		out.append(base + Vector3(cos(a) * r * (1.0 if not big else 1.1), (0.72 if big else 0.05) + 0.012 * n, sin(a) * r * (1.0 if not big else 0.45)))
	return {"wide": out, "small": out}


## What was put down at floor level inside a cupboard or table stands on top of it instead.
func _lift(i: Item, at: Vector3) -> Vector3:
	var f: Dictionary = _stove_under(i)
	if not f.is_empty():
		return _town.mark(f.place, "stove_burner_3", at + Vector3.UP * 0.94)
	var was: Array = _lifted.get(i.id, [])
	if not was.is_empty() and was[0] == at:
		return was[1]
	var out: Vector3 = at
	if is_inside_tree():
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.4, at + Vector3.UP * 0.02, 1)
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			out.y = maxf(out.y, (hit.position as Vector3).y)
	_lifted[i.id] = [at, out]
	return out


static func _stove_under(i: Item) -> Dictionary:
	for f: String in World.sim.fixture_state:
		if World.sim.fixture_state[f].get("vessel", 0) == i.id:
			return World.sim.map.fixtures[f]
	return {}


## Small cards with name and price before the goods, for whoever stands near.
func _price_cards() -> void:
	var sim: Sim = World.sim
	var me: Person = World.me()
	var want: Dictionary[int, Dictionary] = {}
	if me != null and me.place in ["market", "tea_stall"]:
		var shop: String = "shop:" + me.place
		var said: Dictionary = {}
		for row: Dictionary in (sim.system(&"economy") as Object).call("stock", sim, shop):
			if views.has(row.item) and not said.has(row.kind) and views[row.item].position.distance_to(me.pos) < 3.2:
				said[row.kind] = true
				want[row.item] = row
	for id: int in _cards.keys():
		if not want.has(id):
			_cards[id].queue_free()
			_cards.erase(id)
	for id: int in want:
		var text: String = Words.price_card(want[id])
		if not _cards.has(id):
			_cards[id] = _card(text)
			add_child(_cards[id])
		elif (_cards[id].get_child(0) as Label3D).text != text:
			_cards[id].free()
			_cards[id] = _card(text)
			add_child(_cards[id])
		_cards[id].position = views[id].position + Vector3(0, minf(views[id].size().y, 0.3) + 0.045, 0)


## A small cream tag that turns to whoever looks.
static func _card(text: String) -> MeshInstance3D:
	var l: Label3D = Label3D.new()
	l.text = text
	l.font = Look.words_font(true)
	l.font_size = 64
	l.pixel_size = 0.00075
	l.modulate = Look.INK
	l.outline_size = 0
	l.shaded = false
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.render_priority = 2
	var card: MeshInstance3D = MeshInstance3D.new()
	var face: QuadMesh = QuadMesh.new()
	face.size = Vector2(l.font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x * l.pixel_size + 0.03, 0.062)
	card.mesh = face
	card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Look.CREAM
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.render_priority = 1
	card.material_override = m
	card.add_child(l)
	return card


## A copy of a thing for somebody's hand.
static func in_hand(i: Item) -> ThingView:
	var v: ThingView = ThingView.new()
	v.show_item(i)
	return v
