extends TestCase
## The port against numbers recorded from the prototype: its own 22 dishes and 500 random recipes.
## Dish names are in plain English here, where the prototype used regional ones; no number was changed.
## Recorded with three corrections: sugar cooks from 99 °C, as 100 divides by zero in boiling water;
## an emptied vessel forgets when it was last stirred; and a big cold piece of food cannot cool a hot
## pan below room temperature (400 g of fish took it to -4 °C).

const IDS: Array[String] = ["board", "bowl", "pot", "pan", "steam"]
const VESSEL: Array[String] = ["water", "milk", "oil", "T", "mixed", "flat", "fry", "boil", "stm", "df", "ol"]
const LOT: Array[String] = ["g", "size", "cook", "brown", "hyd", "mush", "scr", "beat", "shell", "out"]

static var _cases: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tests/cooking/prototype.json"))


func test_the_22_dishes_have_the_right_names() -> void:
	var n: int = 0
	for c: Dictionary in _cases:
		if c.has("want"):
			n += 1
			var j: Dictionary = FoodJudge.judge(_cook(c.ops)[c.at])
			check(c.want in j.get("name", ""), "%s: got %s" % [c.want, j.get("name", "")])
	same(n, 22, "all 22 dishes")


func test_every_number_matches_the_prototype() -> void:
	for n: int in _cases.size():
		var vs: Dictionary = _cook(_cases[n].ops)
		var seen: int = 0
		for id: String in IDS:
			var v: Dictionary = vs[id]
			if v.items.is_empty() and v.water == 0.0 and v.oil == 0.0 and v.T < 28.0001:
				continue
			seen += 1
			if check_has(_cases[n].out, id, n):
				_compare(v, _cases[n].out[id], "recipe %d, %s" % [n, id])
		same(seen, _cases[n].out.size(), "recipe %d, vessels in use" % n)


func check_has(d: Dictionary, k: String, n: int) -> bool:
	check(d.has(k), "recipe %d should leave %s unused" % [n, k])
	return d.has(k)


func _compare(v: Dictionary, want: Dictionary, what: String) -> void:
	for n: int in VESSEL.size():
		_near(v[VESSEL[n]], want.v[n], "%s %s" % [what, VESSEL[n]])
	same(v.items.size(), want.lots.size(), what + " number of lots")
	for l: int in mini(v.items.size(), want.lots.size()):
		same(v.items[l].k, want.lots[l][0], "%s lot %d kind" % [what, l])
		for n: int in LOT.size():
			_near(v.items[l][LOT[n]], want.lots[l][n + 1], "%s %s %s" % [what, v.items[l].k, LOT[n]])
	if want.s != null:  # left out where the millilitres sit exactly on a rounding edge
		same(FoodJudge.status(v), want.s, what + " status")
	_compare_serving(v, want.p, what + ", a serving")
	var j: Dictionary = FoodJudge.judge(v)
	if want.j == null:
		check(j.is_empty(), what + " is empty")
		return
	var got: Array = [j.name, j.known, j.taste, j.fill, j.gentle, j.safe, roundf(j.kcal), j.why]
	for n: int in got.size():
		if n < 3 and v.part < 1.0 and j.name != want.j[0]:
			continue  # part of a batch keeps the batch's name, which the prototype forgot
		same(got[n], _told_plainly(want.j[n]), "%s %s %s" % [what, want.j[0], ["name", "known", "taste", "fill", "gentle", "safe", "kcal", "why"][n]])


## 30% of the food. The scores are those of a prototype vessel holding just that,
## and the name is the name of the whole dish.
func _compare_serving(v: Dictionary, want: Variant, what: String) -> void:
	var s: Dictionary = v.duplicate(true)
	KitchenRules.remove(s, 0.7)
	var j: Dictionary = FoodJudge.judge(s)
	if want == null or j.is_empty():
		check(j.is_empty() and KitchenRules.mass(v) * 0.3 < 2.1, what + " is only a trace")
		return
	same(j.name, FoodJudge.judge(v).name, what + " name")
	var got: Array = [j.name, j.taste, j.fill, j.gentle, j.safe, roundf(j.kcal), j.why]
	for n: int in range(1 if j.name == want[0] else 2, got.size()):
		same(got[n], _told_plainly(want[n]), "%s %s %s" % [what, j.name, ["", "taste", "fill", "gentle", "safe", "kcal", "why"][n]])


## "It needs salt." became "It tastes flat.": the game says what is true, not what to do.
static func _told_plainly(x: Variant) -> Variant:
	return x.map(func(w: String) -> String: return "It tastes flat." if w == "It needs salt." else w) if x is Array else x


func _near(got: float, want: float, what: String) -> void:
	close(got, want, 0.000001 * maxf(1.0, absf(want)), what)


static func _cook(ops: Array) -> Dictionary:
	var vs: Dictionary = {}
	for id: String in IDS:
		vs[id] = KitchenRules.vessel(id)
	for op: Array in ops:
		match op[0]:
			"add": KitchenRules.add(vs[op[1]], op[2], op[3])
			"heat": vs[op[1]].heat = int(op[2])
			"wait": _wait(vs, op[1])
			"stirt":
				for n: int in roundi(op[1] * 10.0):
					_wait(vs, 0.1)
					if n % 6 == 0:
						KitchenRules.stir(vs[op[2]])
			"stir": KitchenRules.stir(vs[op[1]])
			"cut": KitchenRules.cut(vs[op[1]])
			"crack": KitchenRules.crack(vs[op[1]])
			"flat": KitchenRules.flatten(vs[op[1]])
			"pour": KitchenRules.pour(vs[op[1]], vs[op[2]])
			"give":
				var from: Dictionary = vs[op[1]]
				if op[3] < from.items.size():
					KitchenRules.give(from, vs[op[2]], [[from.items[int(op[3])].id, minf(op[4], 1.0)]])
	return vs


static func _wait(vs: Dictionary, minutes: float) -> void:
	for id: String in IDS:
		KitchenRules.advance(vs[id], minutes)
