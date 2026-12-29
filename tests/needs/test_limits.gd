extends NeedsLab
## How much fits, who refuses, and risks that depend on grams and not on bites.

const RISKY: Dictionary = {"safe": 90.0, "raw": {"chicken": 0.35}, "temp_c": 75.0, "kcal": 400.0}


func why(r: Dictionary) -> String:
	return r.why


func harm(sim: Sim, id: int, what: String, severity_of: float) -> void:
	needs(sim).call("harm", sim, sim.person(id), what, severity_of, "test")


func left(sim: Sim, id: int) -> Dictionary:
	return sim.system(&"cooking").call("facts", sim, sim.item(id)) if sim.item(id) != null else {"grams": 0.0}


func inner(sim: Sim, id: int) -> Dictionary:
	return needs(sim).call("inner", sim.person(id))


func test_risk_is_the_same_in_one_bite_or_many() -> void:
	var ill: Dictionary = {}
	var burnt: Dictionary = {}
	for bites: int in [1, 4, 45]:
		ill[bites] = 0
		burnt[bites] = 0
		for n: int in 500:
			var sim: Sim = _table(n)
			var id: int = dish(sim, 3, MEAL, RISKY)
			for b: int in bites:
				sim.submit(3, &"eat", {"item": id, "share": 1.0 / (bites - b)})
			check(sim.item(id) == null, "all of it eaten in %d bites" % bites)
			check(inner(sim, 3).coming.size() <= 1, "one dish, at most one poisoning")
			ill[bites] += inner(sim, 3).coming.size()
			burnt[bites] += 1 if has(sim.person(3), "burn") else 0
			check(severity(sim.person(3), "burn") < 12.0, "burns do not pile up")
	print("    of 500, by bites: poisoned %s, burnt %s" % [ill, burnt])
	for bites: int in [4, 45]:
		check(absi(ill[bites] - ill[1]) < 50 and absi(burnt[bites] - burnt[1]) < 45, "%d bites" % bites)


var _one: Sim = null

func _table(seed_value: int) -> Sim:
	if _one == null:
		_one = world(1)
		only(_one, [3])
	_one.rng.seed = seed_value
	var p: Person = _one.person(3)
	p.conditions.clear()
	p.needs.merge({"hunger": 20.0, "hygiene": 80.0}, true)
	needs(_one).set("_inner", {})
	return _one


func test_a_taste_of_bad_food_is_a_small_risk() -> void:
	var ill: int = 0
	for n: int in 1000:
		var sim: Sim = _table(n)
		sim.submit(3, &"eat", {"item": dish(sim, 3, MEAL, RISKY), "share": 0.03})
		ill += inner(sim, 3).coming.size()
	check(ill > 0 and ill < 35, "%d of 1000 from 13 g" % ill)


func test_eating_stops_at_a_full_stomach() -> void:
	var sim: Sim = world()
	sim.person(3).needs.hunger = 20.0
	var pot: int = dish(sim, 3, PORRIDGE, {"grams": 10000.0, "kcal": 300.0, "water_ml": 9900.0})
	var r: Dictionary = sim.submit(3, &"eat", {"item": pot})
	check(r.ok and r.data.facts.grams <= 1200.01, "eats %s g" % r.data.get("facts", {}).get("grams"))
	same(why(sim.submit(3, &"eat", {"item": pot})), "full", "no room, though still hungry")
	same(why(sim.submit(3, &"drink", {"item": pot})), "refused", "nor for drink")
	run(sim, 120.0)
	check(sim.submit(3, &"eat", {"item": pot}).ok, "room again after two hours")


func test_drinking_has_the_same_limits() -> void:
	var sim: Sim = world()
	var p: Person = sim.person(3)
	p.needs.merge({"hunger": 50.0, "thirst": 30.0, "mood": 20.0}, true)
	same(why(sim.submit(3, &"drink", {"item": dish(sim, 3, MEAL)})), "nothing_there", "rice and stew is not a drink")
	var soup: int = dish(sim, 3, PORRIDGE, {"grams": 55000.0, "kcal": 60000.0, "water_ml": 48000.0, "taste": 95.0})
	harm(sim, 3, "food_poisoning", 60.0)
	for n: int in 200:
		sim.submit(3, &"drink", {"item": soup, "ml": 1000})
	check(55000.0 - left(sim, soup).grams <= 1201.0, "drank %s g" % (55000.0 - left(sim, soup).grams))
	check(severity(p, "food_poisoning") > 40.0, "illness is not sipped away, %s" % severity(p, "food_poisoning"))
	check(p.needs.mood < 50.0, "nor mood sipped up, %s" % p.needs.mood)
	p.needs.thirst = 100.0
	inner(sim, 3).stomach_g = 0.0
	put_at(sim, 3, "house_1/tap")
	same(why(sim.submit(3, &"drink", {"object": "house_1/tap"})), "refused", "not thirsty at all")


func test_a_full_person_cannot_drink_a_meal() -> void:
	var sim: Sim = world()
	sim.person(3).needs.merge({"hunger": 100.0, "thirst": 20.0}, true)
	same(why(sim.submit(3, &"drink", {"item": dish(sim, 3, PORRIDGE), "ml": 400})), "refused", "porridge")
	check(sim.submit(3, &"drink", {"item": dish(sim, 3, PORRIDGE, {"grams": 200.0, "water_ml": 180.0, "kcal": 50.0}), "ml": 200}).ok, "but there is room for tea")


func test_nobody_has_vile_or_raw_food_forced_on_him() -> void:
	var sim: Sim = world()
	put_at(sim, 3, "home/tap")
	put_at(sim, 1, "home/tap")
	var p: Person = sim.person(3)
	for bad: Dictionary in [{"taste": 3.0}, {"raw": {"chicken": 0.05}}]:
		p.needs.merge({"hunger": 40.0, "thirst": 40.0}, true)
		same(why(feed(sim, 3, PORRIDGE.merged(bad, true), 1)), "refused", "to eat %s" % bad)
		same(why(sim.submit(1, &"drink", {"item": dish(sim, 1, PORRIDGE, bad), "drinker": 3})), "refused", "to drink %s" % bad)
	check(sim.submit(1, &"drink", {"item": dish(sim, 1, PORRIDGE), "drinker": 3}).ok, "good broth is welcome")
	p.needs.hunger = 5.0
	inner(sim, 3).stomach_g = 0.0
	check(feed(sim, 3, PORRIDGE.merged({"taste": 3.0}, true), 1).ok, "the starving take anything")


func test_crumbs_and_strangers_do_not_wake_a_sleeper() -> void:
	var sim: Sim = world()
	var rosa: Person = sim.person(2)
	put_at(sim, 2, "home/bed_1")
	put_at(sim, 5, "home/bed_1")
	put_at(sim, 1, "home/bed_1")
	harm(sim, 2, "fever", 60.0)
	rosa.needs.merge({"hunger": 50.0, "thirst": 50.0}, true)
	sim.submit(2, &"sleep", {"object": "home/bed_1"})
	same(why(feed(sim, 2, PORRIDGE, 5)), "refused", "a stranger with food")
	bring_water(sim, 2, 5)
	check(not rosa.is_awake(), "or with water")
	rosa.relations[5] = {"kind": "friend", "warmth": 60}
	check(feed(sim, 2, PORRIDGE, 5).ok, "someone she is fond of may")
	sim.submit(2, &"sleep", {"object": "home/bed_1"})
	rosa.relations.erase(5)
	rosa.needs.thirst = 5.0
	bring_water(sim, 2, 5)
	check(rosa.is_awake(), "and anyone may when she is parched")
	sim.submit(2, &"sleep", {"object": "home/bed_1"})
	var bowl: int = dish(sim, 1, PORRIDGE)
	var r: Dictionary = sim.submit(1, &"eat", {"item": bowl, "eater": 2, "share": 0.0000001})
	check(r.ok and r.data.facts.grams >= 9.99, "the smallest bite is a mouthful: %s" % r.data)


func test_salt_costs_thirst_by_weight() -> void:
	var drops: Array[float] = []
	for salt: float in [1.0, 4.0, 100.0]:
		var sim: Sim = world()
		sim.person(3).needs.merge({"hunger": 20.0, "thirst": 80.0}, true)
		var f: Dictionary = {"salt": salt, "water_ml": 0.0}
		if salt == 100.0:
			f.merge({"kcal": 0.0, "grams": 15.0})
		feed(sim, 3, MEAL.merged(f, true))
		drops.append(80.0 - sim.person(3).needs.thirst)
	check(drops[0] == 0.0 and drops[1] > 15.0 and drops[2] > 30.0, "%s" % [drops])


func test_strange_facts_do_no_damage() -> void:
	for odd: Dictionary in [{"kcal": NAN}, {"water_ml": NAN}, {"gentle": NAN}, {"taste": NAN}, {"safe": NAN}, {"grams": NAN}, {"salt": NAN}, {"temp_c": NAN}, {"kcal": INF}, {"gentle": 500.0}, {"kcal": -500.0}, {"raw": {"chicken": NAN}}]:
		var sim: Sim = world(3)
		only(sim, [3])
		var p: Person = sim.person(3)
		p.needs.hunger = 30.0
		harm(sim, 3, "fever", 40.0)
		feed(sim, 3, MEAL.merged(odd, true))
		run(sim, 60.0)
		var ok: bool = is_finite(p.health) and is_finite(severity(p, "fever")) and severity(p, "fever") > 30.0
		for k: String in p.needs:
			ok = ok and is_finite(p.needs[k])
		check(ok and p.needs.hunger > 20.0, "%s: %s" % [odd, p.needs])
