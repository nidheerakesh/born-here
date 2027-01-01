class_name FoodPieces extends RefCounted
## What is seen in one vessel, tied to the lots the simulation has in it. Every gram of a lot belongs
## to one of its pieces, so the pieces always weigh what the simulation says.

## How a piece shows itself: body (moves by physics), loose (one of many small ones), sheet (one flat
## round of egg or dough), ball (dough), melt (only seen as colour or thickness).
const SHEETS: Array[String] = ["omelette", "flat"]


class Piece extends RefCounted:
	var lot: int
	var kind: String
	var form: String
	var size: float
	## Raw grams, as in the lot, and what a gram weighs now with the water in it.
	var g: float
	var wet: float = 1.0
	var cook: float
	var brown: float
	var mush: float
	var hyd: float
	## Any number 0 to 1, for its looks.
	var q: float
	## Its own spot on a round of size 1, spread evenly, for small things.
	var disc: Vector2
	## Place in the vessel, in metres from the bottom of the model.
	var at: Vector3
	## Where it was when last drawn.
	var drawn_at: Vector3 = Vector3.INF
	var drawn_turn: Quaternion
	var turn: Quaternion = Quaternion.IDENTITY
	var speed: Vector3
	var goal: Vector3
	var awake: bool = true
	## Lifted by the hand, though still in the vessel as far as the simulation goes.
	var held: bool = false
	## Set while it has a body in the physics.
	var body: RID

	func grams() -> float:
		return g * wet


var kind: String
var shape: VesselShape
var pieces: Array[Piece] = []
var water: float
var milk: float
var oil: float
var temp_c: float
var heat: int
## The vessel's facts for the shaders, see _mixture().
var mix: Dictionary = {}
## Goes up when pieces came, went or changed form.
var changed: int = 0
## Where the next new food comes in, or INF for "anywhere".
var arrive: Vector3 = Vector3.INF
var arrive_speed: Vector3
## The run of the knife, for the way halves fall apart.
var cut_along: Vector3 = Vector3.RIGHT

var _next_q: int = 0

static var _k: Dictionary = Data.dict("kitchen")


func _init(vessel_kind: String) -> void:
	kind = vessel_kind
	shape = VesselShape.of(vessel_kind)


## The weight of everything shown, by the same rule as facts().grams.
func grams() -> float:
	var sum: float = water + oil + milk * (1.0 - float(Ingredients.kinds.milk.water))
	for p: Piece in pieces:
		sum += p.grams()
	return sum


func of_lot(id: int) -> Array[Piece]:
	return pieces.filter(func(p: Piece) -> bool: return p.lot == id)


func count(form: String) -> int:
	var n: int = 0
	for p: Piece in pieces:
		n += 1 if p.form == form else 0
	return n


## Makes what is shown equal to what the simulation has. `v` is only read.
func sync(v: Dictionary) -> void:
	water = v.get("water", 0.0)
	milk = v.get("milk", 0.0)
	oil = v.get("oil", 0.0)
	temp_c = v.get("T", 20.0)
	heat = int(v.get("heat", 0))
	var by_lot: Dictionary = {}
	for p: Piece in pieces:
		if not by_lot.has(p.lot):
			by_lot[p.lot] = [] as Array[Piece]
		by_lot[p.lot].append(p)
	var out: Array[Piece] = []
	var before: int = pieces.size()
	var dough: int = KitchenRules.dough(v) if not v.is_empty() else 0
	for l: Dictionary in v.get("items", []):
		var mine: Array[Piece] = by_lot.get(l.id, [] as Array[Piece])
		var form: String = form_of(l, v, dough)
		var n: int = _how_many(l, form)
		if mine.is_empty():
			mine = _new(l, form, n)
		elif mine.any(func(p: Piece) -> bool: return p.form != form or p.size != l.size):
			var still: Array[Piece] = mine.filter(func(p: Piece) -> bool: return p.form == form and p.size == l.size)
			mine = mine.filter(func(p: Piece) -> bool: return p not in still)
			mine = still + _break(mine, l, form, maxi(1, n - still.size()))
		elif n != mine.size():
			mine = _more_or_fewer(mine, l, form, n)
		_weigh(mine, l)
		out.append_array(mine)
	if out.size() != before or not _same(out):
		changed += 1
	pieces = out
	arrive = Vector3.INF
	arrive_speed = Vector3.ZERO
	mix = _mixture(v, dough)


func _same(out: Array[Piece]) -> bool:
	for n: int in out.size():
		if out[n] != pieces[n]:
			return false
	return true


## What a lot looks like now.
static func form_of(l: Dictionary, v: Dictionary, dough: int) -> String:
	var wet: bool = v.water > 6.0
	match String(l.k):
		"egg":
			if l.shell == 1:
				return "egg"
			if dough != 0:
				return "melt"
			if l.scr >= 0.3 and l.cook > 0.05:
				return "curd"
			if l.beat > 0.0:
				if l.cook < 0.12 or wet and v.water > l.g * 0.8:
					return "melt"
				return "omelette"
			return "fried"
		"flour":
			if dough == 1:
				return "flat" if v.flat == 1 else "ball"
			if dough == 2:
				return "melt" if l.cook < 0.25 or wet else "flat"
			return "melt" if l.hyd > 0.3 else "loose"
		"choc":
			return "melt" if l.cook >= 1.0 else "body"
		"sugar":
			return "melt" if l.cook > 0.5 or wet else "loose"
	if Ingredients.yes(l.k, "seas") and (wet or dough != 0):
		return "melt" if _k.loose[l.k].get("melts", false) else "loose"
	if _k.loose.has(l.k):
		return "loose"
	return "body"


static func _how_many(l: Dictionary, form: String) -> int:
	match form:
		"body":
			var d: Dictionary = _k.pieces[l.k]
			var one: float = float(d.one) / float(d.n[size_step(l.size)])
			return clampi(roundi(l.g / one), 1, int(_k.most_pieces))
		"loose":
			var d: Dictionary = _k.loose[l.k]
			return clampi(roundi(l.g * float(d.n)), 1, int(d.most))
		"curd":
			return clampi(roundi(l.g / float(_k.curd_g)), 2, 60)
		"egg", "fried":
			return clampi(roundi(l.g / float(_k.pieces.egg.one)), 1, int(_k.most_pieces))
	return 1


static func size_step(size: float) -> int:
	return 0 if size > 0.9 else 1 if size > 0.4 else 2 if size > 0.1001 else 3


func _new(l: Dictionary, form: String, n: int) -> Array[Piece]:
	var out: Array[Piece] = []
	for i: int in n:
		var p: Piece = _one(l, form)
		_place(p, i, n)
		out.append(p)
	return out


func _one(l: Dictionary, form: String) -> Piece:
	var p: Piece = Piece.new()
	p.lot = l.id
	p.kind = l.k
	p.form = form
	p.size = l.size
	p.g = l.g
	_next_q += 1
	p.q = fposmod(float(l.s) * 0.000137 + _next_q * 0.6180339, 1.0)
	p.disc = Vector2.from_angle(fposmod(_next_q * 0.5698403, 1.0) * TAU) * sqrt(fposmod(_next_q * 0.7548777, 1.0))
	return p


## Comes from the hand when something was just dropped, else it has been lying there all along.
func _place(p: Piece, i: int, n: int) -> void:
	var r: float = shape.low_r * 0.9
	var far: float = sqrt((i + 0.5) / n)
	var a: float = i * 2.399963 + p.q * 0.7
	if arrive != Vector3.INF:
		var near: float = minf(0.008 * sqrt(n), r * 0.6) * far
		p.at = arrive + Vector3(cos(a) * near, 0.004 * (i % 7), sin(a) * near)
		p.speed = arrive_speed
		p.at = shape.inside(p.at, 0.01)
	else:
		var row: int = 0 if n < 7 else i / 7
		var wide: float = r * 0.62 * (far if n < 7 else sqrt((i % 7 + 0.5) / 7.0)) if n > 1 else 0.0
		p.at = Vector3(cos(a) * wide, shape.floor_y + 0.03 + 0.03 * row, sin(a) * wide)
		if shape.flat:
			p.at.x *= shape.half.x / shape.half.y
	p.turn = Quaternion(Vector3.UP, p.q * TAU)
	p.goal = Vector3.INF


## Cutting, cracking, setting: every new bit starts where the one it came from lay.
func _break(old: Array[Piece], l: Dictionary, form: String, n: int) -> Array[Piece]:
	var out: Array[Piece] = []
	var sum: float = 0.0
	for p: Piece in old:
		sum += p.g
	for i: int in n:
		var from: Piece = old[mini(i * old.size() / n, old.size() - 1)]
		var p: Piece = _one(l, form)
		p.g = sum / n
		var each: int = maxi(1, ceili(float(n) / old.size()))
		var side: float = (float(i % each) - (each - 1) * 0.5)
		p.at = from.at + cut_along * side * 0.011 + Vector3(0, 0.004 * (i % 3), 0.006 * ((i * 7) % 3 - 1)) * (1.0 if each > 1 else 0.0)
		p.at = shape.inside(p.at, 0.012)
		p.turn = from.turn
		p.speed = cut_along * side * 0.09 + Vector3.UP * 0.05
		p.goal = Vector3.INF
		out.append(p)
	return out


func _more_or_fewer(old: Array[Piece], l: Dictionary, form: String, n: int) -> Array[Piece]:
	var out: Array[Piece] = old.duplicate()
	while out.size() > n:
		var last: int = out.size() - 1
		while last > 0 and out[last].held:
			last -= 1
		out.remove_at(last)
	var add: int = n - out.size()
	var each: float = l.g / n
	for p: Piece in out:
		p.g = each
	for i: int in add:
		var p: Piece = _one(l, form)
		p.g = each
		_place(p, i, add)
		out.append(p)
	return out


## Shares the lot's grams out over its pieces, in the proportions they had.
static func _weigh(mine: Array[Piece], l: Dictionary) -> void:
	var sum: float = 0.0
	for p: Piece in mine:
		sum += p.g
	var by: float = float(l.g) / sum
	var wet: float = 1.0 + float(l.hyd) - float(l.out) * float(Ingredients.all.cook.weep_water)
	for p: Piece in mine:
		p.g *= by
		p.wet = wet
		p.cook = l.cook
		p.brown = l.brown
		p.mush = l.mush
		p.hyd = l.hyd


## Everything the bed of grains and the liquid need to know: heights, colours, thickness.
func _mixture(v: Dictionary, dough: int) -> Dictionary:
	var m: Dictionary = {"bed_ml": 0.0, "bed_g": 0.0, "bed_kind": "", "bed_brown": 0.0, "bed_cook": 0.0, "bed_mush": 0.0, "level": 0.0, "bed": 0.0, "thick": 0.0, "colour": Color(0.80, 0.90, 0.93), "alpha": 0.0, "wet_ml": 0.0, "brown": 0.0, "dough": dough, "set": 0.0}
	if v.is_empty():
		return m
	var bulk: Dictionary = _k.bed.bulk
	var most: float = 0.0
	var solid_ml: float = 0.0
	for l: Dictionary in v.items:
		var ml: float = l.g * (1.0 + l.hyd)
		m.brown = maxf(m.brown, l.brown)
		if bulk.has(l.k) and form_of(l, v, dough) in ["loose", "melt"] and not (Ingredients.yes(l.k, "seas") and v.water > 6.0) and dough == 0:
			m.bed_ml += ml * float(bulk[l.k])
			m.bed_g += l.g
			for q: Array in [["bed_brown", "brown"], ["bed_cook", "cook"], ["bed_mush", "mush"]]:
				m[q[0]] += float(l[q[1]]) * l.g
			if ml > most:
				most = ml
				m.bed_kind = l.k
		else:
			solid_ml += ml
	if m.bed_g > 0.0:
		for q: String in ["bed_brown", "bed_cook", "bed_mush"]:
			m[q] /= m.bed_g
	var wet: float = v.water + v.oil + v.milk * 0.13
	m.wet_ml = wet
	var bed_h: float = shape.level(m.bed_ml) if m.bed_g >= float(_k.bed.from_g) else 0.0
	m.bed = bed_h
	# Water first fills the gaps between grains, then stands over them.
	var over: float = wet - m.bed_ml * float(_k.bed.gaps)
	m.level = shape.level(m.bed_ml + over + solid_ml * 0.8) if wet > 25.0 and over > 0.0 else 0.0
	_colour(v, m)
	# Soft grains in what water is left are one thick surface with grains just under it.
	if bed_h > 0.0 and m.bed_cook > 0.5 and v.water > 25.0:
		var loose: float = clampf(v.water / (float(m.bed_g) * 2.5), 0.0, 1.0)
		m.level = maxf(m.level, bed_h + 0.0012)
		m.bed = m.level - 0.0010
		m.bed_mush = maxf(m.bed_mush, loose * 0.6)
		m.thick = maxf(m.thick, clampf(0.45 + float(m.bed_mush), 0.0, 1.0))
		m.alpha = maxf(m.alpha, 0.35 + 0.4 * loose)
	return m


## What the liquid takes from the food in it.
func _colour(v: Dictionary, m: Dictionary) -> void:
	var q: float = v.water + 1.0
	var c: Color = Color(0.72, 0.84, 0.87)
	var a: float = clampf(0.16 + float(m.level) * 3.0, 0.0, 0.5)
	var add: Array = [
		[Color(0.98, 0.97, 0.93), v.milk * 1.4, v.milk * 1.1],
	]
	for l: Dictionary in v.items:
		var g: float = l.g
		match String(l.k):
			"rice":
				var starch: float = g * (l.cook * 0.22 + l.mush * 1.6)
				add.append([Color(0.97, 0.93, 0.84), starch * 2.5, starch * 2.2])
				m.thick += g * l.mush * 2.4
			"lentils":
				add.append([Color(0.91, 0.67, 0.24), g * (l.cook * 0.8 + l.mush * 1.5), g * (l.cook * 0.6 + l.mush * 2.0)])
				m.thick += g * l.mush * 2.2
			"flour":
				add.append([Color(0.94, 0.88, 0.76), g * 2.5, g * 3.0])
				m.thick += g * (1.0 + l.cook)
			"egg":
				if l.beat > 0.0 and form_of(l, v, int(m.dough)) == "melt":
					add.append([Color(0.98, 0.79, 0.34), g * 3.0, g * 4.0])
					m.set = maxf(m.set, l.cook)
			"tomato":
				var t: float = g * (l.cook * 0.55 + l.mush + (0.35 if l.size < 0.2 else 0.0))
				add.append([Color(0.80, 0.24, 0.10), t * 2.0, t * 1.5])
				m.thick += t * 0.35
			"onion":
				add.append([Color(0.90, 0.78, 0.52), g * l.cook * 0.35, g * l.cook * 0.3])
				m.thick += g * l.cook * 0.12
			"choc":
				add.append([Color(0.27, 0.13, 0.07), g * minf(l.cook, 1.0) * 9.0, g * minf(l.cook, 1.0) * 6.0])
			"chilli":
				add.append([Color(0.78, 0.17, 0.05), g * 13.0, g * 9.0])
			"turmeric":
				add.append([Color(0.94, 0.62, 0.08), g * 26.0, g * 14.0])
			"coriander":
				add.append([Color(0.62, 0.52, 0.24), g * 3.0, g * 3.0])
			"tea":
				add.append([Color(0.46, 0.19, 0.06), g * minf(l.cook, 1.0) * 26.0, g * minf(l.cook, 1.0) * 16.0])
			"sugar":
				add.append([Color(0.62, 0.32, 0.07), g * l.brown * 8.0, g * l.brown * 6.0])
			"potato", "chicken", "coconut":
				add.append([Color(0.95, 0.87, 0.66), g * (l.cook * 0.12 + l.mush), g * (l.cook * 0.15 + l.mush)])
				m.thick += g * l.mush * 0.8
	for row: Array in add:
		var w: float = float(row[1]) / q
		c = c.lerp(row[0], clampf(w / (1.0 + w * 0.55), 0.0, 1.0))
		a += clampf(float(row[2]) / q, 0.0, 1.0)
	m.thick = clampf(m.thick / q, 0.0, 1.0)
	m.colour = c.lerp(Color(0.10, 0.06, 0.04), clampf(float(m.brown) - 0.8, 0.0, 0.85))
	m.alpha = clampf(maxf(a, float(m.thick) * 1.5), 0.0, 0.97)
