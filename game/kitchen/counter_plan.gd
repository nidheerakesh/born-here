class_name CounterPlan extends RefCounted
## Where everything of one kitchen is: flame, worktop, tap, shelf and the bag of whoever stands there.
## `out` points from the wall to the person, `right` along the worktop as they see it.

const WIDE: Array[String] = ["pot", "pan", "steam", "basket", "board"]

var sim: Sim
var place: String
var stove: String = ""
var counter: String = ""
var tap: String = ""
var out: Vector3 = Vector3.BACK
var right: Vector3 = Vector3.RIGHT
var burner: Vector3
var spout: Vector3
var basin: Vector3
var top_y: float
## Ends of the worktop, measured along `right` from the stove.
var from_x: float
var to_x: float
## How far the middle of the worktop lies from the stove's own point, along `out`.
var mid_out: float
var bag_at: Vector3
var has_shelf: bool = false
var _slots: Array[Vector3] = []
var _marks: Dictionary
var _kept: Dictionary = {}

static var _k: Dictionary = Data.dict("kitchen")


## `marks` holds spots of the building's model by name, in the world. Without it the usual sizes are used.
func _init(the_sim: Sim, fixture: String, marks: Dictionary = {}) -> void:
	sim = the_sim
	_marks = marks
	place = sim.map.fixtures[fixture].place
	for f: String in sim.map.fixtures:
		var row: Dictionary = sim.map.fixtures[f]
		if row.place == place:
			match String(row.kind):
				"stove": stove = f
				"counter": counter = f
				"tap": tap = f
	var at: Vector3 = _at(stove if stove != "" else fixture)
	var door: Vector3 = sim.map.door(place)
	out = Vector3.BACK if door.z > at.z else Vector3.FORWARD
	right = Vector3.UP.cross(out)
	var c: Dictionary = _k.counter
	top_y = _mark("counter_top", at + Vector3.UP * float(c.y)).y
	burner = _mark("stove_burner_3", at + right * -0.145 + Vector3.UP * 0.942 + out * -0.135)
	mid_out = (_mark("counter_top", at + out * -0.29) - at).dot(out)
	spout = _mark("tap_spout", (_at(tap) if tap != "" else at + right * 3.5) + out * -0.33 + Vector3.UP * 1.105)
	basin = _mark("tap_basin", spout + Vector3.DOWN * 0.36 + out * 0.03)
	var ends: Array[float] = [0.0]
	for f: String in [counter, tap]:
		if f != "":
			ends.append((_at(f) - at).dot(right))
	from_x = ends.min() - float(c.left_m)
	to_x = ends.max() + float(c.right_m)
	var n: int = 1
	while marks.has("shelf_slot_%d" % n):
		_slots.append(marks["shelf_slot_%d" % n])
		n += 1
	if _slots.is_empty():
		for i: int in 6:
			_slots.append(at + right * (0.25 + 0.55 * (i % 3)) + Vector3.UP * (1.66 if i < 3 else 2.06) + out * -0.5)


func _at(fixture: String) -> Vector3:
	return sim.map.fixtures[fixture].pos


func _mark(name: String, or_else: Vector3) -> Vector3:
	return _marks.get(name, or_else)


## A spot by its distance along the worktop from the stove, and out from the middle of the worktop.
func spot(along: float, towards: float = 0.0) -> Vector3:
	var at: Vector3 = _at(stove if stove != "" else counter) + right * along + out * (mid_out + towards)
	at.y = top_y
	return at


func along(at: Vector3) -> float:
	return (at - _at(stove if stove != "" else counter)).dot(right)


func towards(at: Vector3) -> float:
	return (at - _at(stove if stove != "" else counter)).dot(out) - mid_out


func on_worktop(at: Vector3, more: float = 0.0) -> bool:
	var a: float = along(at)
	return a > from_x - more and a < to_x + more and absf(towards(at)) < float(_k.counter.deep_m) + more


## The nearest free spot of the worktop. `wide` is the radius of the thing. It never stands on the stove, on
## the sink or on something else.
func settle(at: Vector3, wide: float, taken: Array) -> Vector3:
	var deep: float = maxf(float(_k.counter.deep_m) + 0.05 - wide, 0.02)
	var best: Vector3 = at
	var least: float = INF
	for ring: int in 9:
		var turns: int = 1 if ring == 0 else 12
		for n: int in turns:
			var turn: float = TAU * n / turns
			var a: float = along(at) + cos(turn) * ring * 0.07
			var t: float = clampf(towards(at) + sin(turn) * ring * 0.05, -deep, deep)
			a = clampf(a, from_x + wide, to_x - wide)
			if stove != "" and absf(a) < 0.32 + wide * 0.8:
				a = (0.32 + wide * 0.8) * (1.0 if a >= 0.0 else -1.0)
			var s: Vector3 = spot(a, t)
			var off: float = s.distance_to(Vector3(at.x, s.y, at.z))
			if off < least and _free(s, wide, taken):
				least = off
				best = s
		if least < INF:
			return best
	best = spot(clampf(along(at), from_x + wide, to_x - wide), clampf(towards(at), -deep, deep))
	return best


func _free(s: Vector3, wide: float, taken: Array) -> bool:
	if tap != "" and absf(along(s) - along(basin)) < 0.38 + wide * 0.7:
		return false
	for t: Array in taken:
		var o: Vector3 = t[0]
		if Vector2(o.x - s.x, o.z - s.z).length() < (float(t[1]) + wide) * 0.92:
			return false
	return true


## How much room a thing takes, as a radius.
static func wide_of(kind: String) -> float:
	match kind:
		"pot", "steam": return 0.13
		"pan": return 0.145
		"plate": return 0.125
		"bowl": return 0.085
		"board": return 0.17
		"basket": return 0.19
		"knife", "spoon": return 0.05
	return 0.055


## Where a thing stands to be seen, for everything the person can touch. INF for things out of sight.
func at_of(i: Item, me: Person) -> Vector3:
	match i.where.in:
		"place":
			if stove != "" and sim.fixture_state.get(stove, {}).get("vessel", 0) == i.id:
				return burner
			var at: Vector3 = i.where.pos
			if at.y < top_y - 0.2 and on_worktop(at, 0.15):
				at.y = top_y
			return at
		"item":
			var box: Item = sim.item(i.where.id)
			if box != null and box.def().get("fixed", false) and box.where.in == "place":
				return _on_shelf(box, i)
		"person":
			if i.where.id == me.id and i.where.slot == "bag":
				return _in_bag(i, me)
	return Vector3.INF


## Everything in reach that has a place to be seen. {item id: spot}
func seen(me: Person) -> Dictionary:
	var spots: Dictionary = {}
	for i: Item in sim.lying_in(place):
		if i.def().get("fixed", false):
			has_shelf = true
			for o: Item in sim.contents(i.id):
				spots[o.id] = at_of(o, me)
		elif on_worktop(i.where.pos, 0.4):
			spots[i.id] = at_of(i, me)
	for i: Item in sim.carried(me.id, "bag"):
		spots[i.id] = _in_bag(i, me)
	return spots


## Pots stand on the upper board, small things on the lower one. A thing keeps its spot while it is there.
func _on_shelf(box: Item, i: Item) -> Vector3:
	if not _kept.has(box.id):
		_kept[box.id] = {}
	var kept: Dictionary = _kept[box.id]
	var one_kind: bool = i.def().get("unit", "g") == "count" and not i.def().get("vessel", false) or i.kind in ["plate", "bowl"]
	var key: String = i.kind if one_kind else str(i.id)
	if not kept.has(key):
		var here: Dictionary = {}
		for o: Item in sim.contents(box.id):
			here[o.kind] = true
			here[str(o.id)] = true
		for k: String in kept.keys():
			if not here.has(k):
				kept.erase(k)
		var wide: bool = i.kind in WIDE
		var n: int = 0
		while kept.values().has([wide, n]):
			n += 1
		kept[key] = [wide, n]
	var n: int = kept[key][1]
	var half: int = _slots.size() / 2
	var s: Vector3
	if kept[key][0]:
		s = _slots[half + n % (_slots.size() - half)] + out * (0.02 * (n / 3)) + Vector3.UP * 0.13 * (n / 3)
	else:
		var deep: int = 0 if n < half * 3 else 1
		s = _slots[(n / 3) % half] + right * (0.18 * (n % 3) - 0.18) + out * (0.02 + 0.09 * deep - 0.04)
	if one_kind:
		var stack: int = 0
		for o: Item in sim.contents(box.id):
			if o == i:
				break
			stack += 1 if o.kind == i.kind else 0
		s += Vector3.UP * stack * (0.014 if i.kind == "plate" else 0.026 if i.kind == "bowl" else 0.0) + (right * 0.035 * stack if i.kind in ["spoon", "knife"] else Vector3.ZERO)
	return s


## The bag stands open at the right hand.
func _in_bag(i: Item, me: Person) -> Vector3:
	var n: int = 0
	for o: Item in sim.carried(me.id, "bag"):
		if o == i:
			break
		n += 1
	bag_at = spot(clampf(along(me.pos) + 0.80, from_x + 0.2, to_x - 0.2), -0.06)
	var a: float = n * 2.4
	var r: float = 0.0 if n == 0 else 0.055 + 0.008 * n
	return bag_at + Vector3(cos(a) * r, 0.05 + 0.03 * (n / 5), sin(a) * r)
