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
## The cloth on which the things from the bag lie: start along the worktop, and how wide. Nothing else stands there.
var cloth_x: float = INF
var cloth_wide: float = 0.0
var _on_cloth: Dictionary = {}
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


func on_stove(at: Vector3) -> bool:
	return stove != "" and absf(along(at)) < float(_k.stove.half_m) and absf(towards(at)) < float(_k.stove.deep_m)


func on_cloth(at: Vector3, more: float = 0.0) -> bool:
	return cloth_x != INF and along(at) > cloth_x - more and along(at) < cloth_x + cloth_wide + more and absf(towards(at)) < float(_k.counter.deep_m) + more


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
	if on_cloth(s, wide * 0.9):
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
				return _on_cloth_at(i.id)
	return Vector3.INF


## Everything in reach that has a place to be seen. {item id: spot}
func seen(me: Person) -> Dictionary:
	var spots: Dictionary = {}
	for i: Item in sim.lying_in(place):
		if i.def().get("fixed", false):
			for o: Item in sim.contents(i.id):
				spots[o.id] = at_of(o, me)
		elif on_worktop(i.where.pos, 0.4):
			spots[i.id] = at_of(i, me)
	_lay_cloth(me, spots)
	for i: Item in sim.carried(me.id, "bag"):
		spots[i.id] = _on_cloth_at(i.id)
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
	if kept[key][0]:  # as the town shows them: three on the upper board, two more on the worktop
		var wide: Array[Vector3] = _slots.slice(half)
		for side: float in _k.counter.spare_m:
			wide.append(spot(along(_mark("counter_top", spot(2.0))) + side, -0.08))
		s = wide[n % wide.size()] + (out * 0.02 + Vector3.UP * 0.13) * (n / wide.size())
	else:
		s = _slots[(n / 3) % half] + right * (0.15 * (n % 3) - 0.15) + out * (0.055 if n >= half * 3 or i.kind in ["knife", "spoon"] else -0.055)
	if one_kind:
		var stack: int = 0
		for o: Item in sim.contents(box.id):
			if o == i:
				break
			stack += 1 if o.kind == i.kind else 0
		s += Vector3.UP * stack * (0.014 if i.kind == "plate" else 0.026 if i.kind == "bowl" else 0.0) + (right * 0.035 * stack if i.kind in ["spoon", "knife"] else Vector3.ZERO)
	return s


## Spreads the cloth for what is in the bag, where nothing stands yet, and gives each thing its own spot.
func _lay_cloth(me: Person, spots: Dictionary) -> void:
	var mine: Array[Item] = sim.carried(me.id, "bag")
	for id: int in _on_cloth.keys():
		if not mine.any(func(i: Item) -> bool: return i.id == id):
			_on_cloth.erase(id)
	var c: Dictionary = _k.cloth
	var rows: int = c.rows
	for i: Item in mine:
		if not _on_cloth.has(i.id):
			var n: int = 0
			while _on_cloth.values().has(n):
				n += 1
			_on_cloth[i.id] = n
	var most: int = 0 if _on_cloth.is_empty() else int(_on_cloth.values().max()) + 1
	var wide: float = maxi(int(c.least), ceili(float(most) / rows)) * float(c.cell_m)
	if cloth_x != INF and wide <= cloth_wide + 0.001:
		return
	var taken: Array = []
	for id: int in spots:
		var i: Item = sim.item(id)
		if (spots[id] as Vector3).is_finite() and absf((spots[id] as Vector3).y - top_y) < 0.2:
			taken.append([along(spots[id]), wide_of(i.kind)])
	var best: float = float(c.from_stove_m)
	var least: float = INF
	var x: float = from_x
	while x + wide < to_x:
		var hit: float = 0.0
		for t: Array in taken:
			hit += maxf(0.0, minf(x + wide, t[0] + t[1]) - maxf(x, t[0] - t[1]))
		if stove != "" and x < 0.34 and x + wide > -0.34 or tap != "" and x < along(basin) + 0.4 and x + wide > along(basin) - 0.4:
			hit += 10.0
		var bad: float = hit * 100.0 + absf(x - float(c.from_stove_m))
		if bad < least:
			least = bad
			best = x
		x += 0.05
	cloth_x = best
	cloth_wide = wide


func _on_cloth_at(id: int) -> Vector3:
	var n: int = _on_cloth.get(id, 0)
	var c: Dictionary = _k.cloth
	return spot(cloth_x + float(c.cell_m) * (n / int(c.rows) + 0.5), (n % int(c.rows) - 1) * float(c.row_m)) + Vector3.UP * 0.006
