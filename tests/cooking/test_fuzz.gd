extends TestCase
## Random cooking with every ingredient and every hand movement. Nothing may crash,
## lose its name, score nonsense or lose a gram. 4,000 attempts, 1,000 to a seed.

const IDS: Array[String] = ["pot", "pan", "steam", "bowl", "board", "plate"]

## Broken numbers as whole words ("banana" is fine), double spaces, unfilled formats and raw kind names.
static var _nonsense: RegEx = RegEx.create_from_string("(?i)\\b(null|nan|inf)\\b|  |%|_|<| \\|")


func test_random_cooking_seed_1() -> void: _attempts(1000, 1001)
func test_random_cooking_seed_2() -> void: _attempts(1000, 2001)
func test_random_cooking_seed_3() -> void: _attempts(1000, 3001)
func test_random_cooking_seed_4() -> void: _attempts(1000, 4001)


func _attempts(count: int, seed_value: int) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var kinds: Array = Ingredients.kinds.keys()
	var known: int = 0
	var judged: int = 0
	for n: int in count:
		var vs: Dictionary = {}
		for id: String in IDS:
			vs[id] = KitchenRules.vessel(id)
		var added: Dictionary = {}
		var at: String = IDS[n % 3]
		var few: Array = [_pick(rng, kinds), _pick(rng, kinds), "water", "oil", "salt"]
		for step: int in rng.randi_range(8, 16):
			_random_move(rng, vs, at, few if rng.randf() < 0.7 else kinds, added)
		vs[at].heat = rng.randi_range(1, 3)
		_wait(vs, rng.randi_range(0, 25))
		for id: String in IDS:
			var j: Dictionary = _check_food(vs[id], "attempt %d of seed %d, %s" % [n, seed_value, id])
			judged += 0 if j.is_empty() else 1
			known += 1 if j.get("known", false) else 0
		for k: String in added:
			var now: float = 0.0
			for id: String in IDS:
				now += KitchenRules.grams(vs[id], k)
			close(now, added[k], 0.0001, "attempt %d of seed %d, grams of %s" % [n, seed_value, k])
	check(known > judged / 10 and known < judged, "%d known of %d" % [known, judged])
	print("        %d attempts, %d foods, %d with a known name" % [count, judged, known])


func _random_move(rng: RandomNumberGenerator, vs: Dictionary, at: String, kinds: Array, added: Dictionary) -> void:
	var a: String = _pick(rng, IDS)
	var b: String = _pick(rng, IDS)
	var chance: float = rng.randf()
	if chance < 0.5:
		var k: String = _pick(rng, kinds)
		var q: float = Ingredients.unit(k) * rng.randf_range(0.2, 4.0)
		KitchenRules.add(vs[at if rng.randf() < 0.7 else a], k, q, rng.randi_range(0, 999))
		if k not in ["water", "milk", "oil"]:
			added[k] = added.get(k, 0.0) + q
	elif chance < 0.6:
		KitchenRules.stir(vs[a])
	elif chance < 0.68:
		KitchenRules.cut(vs[a])
	elif chance < 0.72:
		KitchenRules.crack(vs[a])
	elif chance < 0.75:
		KitchenRules.flatten(vs[a])
	elif chance < 0.83 and a != b:
		KitchenRules.pour(vs[a], vs[b], rng.randf_range(0.0, 1.3))
	elif chance < 0.89 and a != b and not vs[a].items.is_empty():
		KitchenRules.give(vs[a], vs[b], [[_pick(rng, vs[a].items).id, rng.randf_range(0.0, 1.0)]])
	elif chance < 0.94:
		vs[at].heat = rng.randi_range(0, 3)
	else:
		_wait(vs, rng.randi_range(1, 6))


func _check_food(v: Dictionary, what: String) -> Dictionary:
	for q: String in ["water", "milk", "oil", "T", "fry", "boil", "stm"]:
		check(is_finite(v[q]) and v[q] >= 0.0, "%s: %s is %s" % [what, q, v[q]])
	for i: Dictionary in v.items:
		for q: String in ["g", "size", "cook", "brown", "hyd", "out", "mush", "scr", "beat"]:
			check(is_finite(i[q]) and i[q] >= 0.0, "%s: %s of %s is %s" % [what, q, i.k, i[q]])
	var j: Dictionary = FoodJudge.judge(v)
	if j.is_empty():
		check(KitchenRules.empty(v), what + " has food but no judgement")
		return j
	var words: String = j.name + "|" + " ".join(j.why) + "|" + FoodJudge.status(v)
	check(_nonsense.search(words) == null, "%s: nonsense in '%s'" % [what, words])
	check(j.name.strip_edges() == j.name and j.name.length() > 2, "%s: name '%s'" % [what, j.name])
	for q: String in ["taste", "fill", "gentle", "safe"]:
		check(is_finite(j[q]) and j[q] >= 0.0 and j[q] <= 100.0, "%s: %s is %s" % [what, q, j[q]])
	check(is_finite(j.kcal) and j.kcal >= 0.0 and is_finite(KitchenRules.weight(v)) and FoodJudge.water_ml(v) >= 0.0, "%s: kcal %s" % [what, j.kcal])
	return j


func _wait(vs: Dictionary, minutes: int) -> void:
	for id: String in vs:
		if not KitchenRules.still(vs[id]):
			KitchenRules.advance(vs[id], minutes)


func _pick(rng: RandomNumberGenerator, a: Array) -> Variant:
	return a[rng.randi() % a.size()]
