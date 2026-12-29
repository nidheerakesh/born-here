extends NeedsLab
## Causes, courses, contagion and the clinic's help.


func harm(sim: Sim, id: int, what: String, severity_of: float) -> void:
	needs(sim).call("harm", sim, sim.person(id), what, severity_of, "test")


## Out of `trials` people who eat this once, how many get food poisoning.
func poisoned(f: Dictionary, trials: int) -> int:
	var sim: Sim = world(11)
	only(sim, [3])
	var p: Person = sim.person(3)
	var ill: int = 0
	for n: int in trials:
		p.needs.merge({"hunger": 30.0, "hygiene": 80.0}, true)
		empty_stomach(sim, 3)
		feed(sim, 3, f)
		var coming: Array = needs(sim).call("inner", p).coming
		ill += coming.size()
		coming.clear()
	return ill


func test_undercooked_chicken_is_risky_and_safe_food_is_not() -> void:
	var half: int = poisoned(MEAL.merged({"safe": 90.0, "raw": {"chicken": 0.35}}, true), 1000)
	var raw: int = poisoned(MEAL.merged({"safe": 60.0, "raw": {"chicken": 0.0}}, true), 1000)
	var done: int = poisoned(MEAL.merged({"raw": {"chicken": 0.95}}, true), 4000)
	print("    of 1000 people: half-done chicken %d ill, raw chicken %d ill; well done %d of 4000" % [half, raw, done])
	check(half > 300 and half < 480, "half-done chicken")
	check(raw > 620 and raw < 780, "raw chicken")
	check(done <= 8, "well done chicken")
	var spoiled: int = poisoned(MEAL.merged({"safe": 40.0}, true), 1000)
	check(spoiled > 150 and spoiled < 300, "low safe alone is a risk too: %d" % spoiled)


func test_food_poisoning_comes_hours_later_and_passes_with_water_and_rest() -> void:
	var sim: Sim = world(5)
	only(sim, [3])
	var p: Person = sim.person(3)
	p.needs.hunger = 30.0
	while needs(sim).call("inner", p).coming.is_empty():
		p.needs.hunger = 30.0
		empty_stomach(sim, 3)
		feed(sim, 3, MEAL.merged({"raw": {"chicken": 0.0}}, true))
	run(sim, 120.0)
	check(p.conditions.is_empty(), "nothing in the first two hours")
	run(sim, 540.0)
	check(has(p, "food_poisoning") and "pale" in p.conditions[0].signs, "then it shows")
	for d: int in 4:
		sensible_day(sim, 3)
	check(not has(p, "food_poisoning"), "over in a few days")
	check(p.health > 80.0, "health %s" % p.health)


func test_every_illness_heals_with_care_and_worsens_without() -> void:
	for id: String in ["cold", "fever", "food_poisoning", "exhaustion", "burn", "cut"]:
		var good: Sim = world(3)
		only(good, [3])
		harm(good, 3, id, 35.0)
		var bad: Sim = world(3)
		only(bad, [3])
		harm(bad, 3, id, 35.0)
		check(not (bad.person(3).conditions[0].signs as Array).is_empty(), id + " shows early")
		bad.person(3).needs.merge({"hygiene": 10.0, "energy": 40.0}, true)
		var most: float = 0.0
		for d: int in 8:
			sensible_day(good, 3)
			if bad.person(3).alive:
				run(bad, DAY)
				most = maxf(most, severity(bad.person(3), id))
		check(not has(good.person(3), id), "%s heals with care, left %s" % [id, severity(good.person(3), id)])
		check(good.person(3).health > 80.0, "%s: health with care %s" % [id, good.person(3).health])
		check(most > 55.0, "%s gets worse when ignored, reached %s" % [id, most])


func test_the_clinic_speeds_recovery() -> void:
	var left: Array[float] = []
	for treat: bool in [false, true]:
		var sim: Sim = world(4)
		only(sim, [1, 2, 4])
		sim.clock.t = 10.0 * 60.0
		if treat:
			for id: int in [1, 2, 4]:
				put_at(sim, id, "clinic/desk")
			sim.person(4).activity = {"verb": "work", "since": sim.clock.t}
			check(sim.submit(1, &"visit_clinic", {}).ok, "treated")
			check(severity(sim.person(2), "fever") > 25.0, "still ill on leaving")
		cared_day(sim, 2, 1, PORRIDGE)
		left.append(severity(sim.person(2), "fever"))
	print("    fever after one cared-for day: %d, with the clinic %d" % [roundi(left[0]), roundi(left[1])])
	check(left[1] > 0.0 and left[1] < left[0] - 10.0, "faster, not instant: %s" % [left])


func test_colds_come_from_cold_wet_tired_and_coughs() -> void:
	var caught: Dictionary = {}
	for how: String in ["well", "tired", "outside", "cough"]:
		var n: int = 0
		for seed_value: int in 200:
			var sim: Sim = world(seed_value)
			only(sim, [3, 4])
			var p: Person = sim.person(3)
			sim.clock.t = DAY + 21.0 * 60.0
			if how == "outside":
				p.place = "street"
				p.pos = Vector3.ZERO
				sim.person(4).place = "house_1"
			elif how == "cough":
				harm(sim, 4, "cold", 40.0)
			for h: int in 8:
				p.needs.merge({"hunger": 80.0, "thirst": 80.0, "energy": 14.0 if how == "tired" else 80.0}, true)
				run(sim, 60.0)
			n += 1 if has(p, "cold") else 0
		caught[how] = n
	print("    colds in 200 nights: %s" % caught)
	check(caught.well <= 5, "rarely when well")
	for how: String in ["tired", "outside", "cough"]:
		check(caught[how] >= caught.well + 3, how)


func test_a_neglected_cold_becomes_a_fever() -> void:
	var sim: Sim = world(2)
	only(sim, [3])
	harm(sim, 3, "cold", 40.0)
	for h: int in 72:
		sim.person(3).needs.merge({"hunger": 30.0, "thirst": 40.0, "energy": 14.0}, true)
		run(sim, 60.0)
	check(has(sim.person(3), "fever"), "fever")
	check(sim.person(3).needs.temp_c > 37.8, "and is hot, %s" % sim.person(3).needs.temp_c)


func test_a_second_wound_adds_and_events_follow_the_course() -> void:
	var sim: Sim = world(2)
	only(sim, [3])
	var seen: Array = []
	sim.event.connect(func(e: Dictionary) -> void:
		if e.data.get("condition", "") == "burn":
			seen.append(e.type))
	harm(sim, 3, "burn", 30.0)
	harm(sim, 3, "burn", 30.0)
	close(severity(sim.person(3), "burn"), 39.0, 0.01, "worse, not double")
	harm(sim, 3, "burn", 60.0)
	for d: int in 8:
		sensible_day(sim, 3)
	same([seen[0], seen[-1]], [&"fell_ill", &"recovered"], "first and last")
	check(&"got_worse" in seen and &"got_better" in seen, "and between: %s" % [seen])


func test_very_hot_food_can_burn() -> void:
	var sim: Sim = world(2)
	var burnt: int = 0
	for n: int in 100:
		sim.person(3).needs.hunger = 30.0
		sim.person(3).conditions.clear()
		empty_stomach(sim, 3)
		needs(sim).call("inner", sim.person(3)).scald_until = 0.0
		feed(sim, 3, MEAL.merged({"temp_c": 92.0}, true))
		burnt += 1 if has(sim.person(3), "burn") else 0
	check(burnt > 20 and burnt < 65, "%d of 100" % burnt)


func test_mood_follows_events() -> void:
	var sim: Sim = world()
	var p: Person = sim.person(1)
	p.needs.mood = 50.0
	sim.emit_event(&"gestured", 2, {"kind": "hug", "to": 1})
	check(p.needs.mood > 50.0, "a hug")
	sim.emit_event(&"died", 2, {"cause": "fever"})
	check(p.needs.mood < 25.0, "losing Rosa, %s" % p.needs.mood)
