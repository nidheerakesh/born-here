extends NeedsLab
## What each verb does and every way it can fail.


func why(r: Dictionary) -> String:
	return r.why


func hurt(sim: Sim, id: int, what: String, severity: float) -> void:
	needs(sim).call("harm", sim, sim.person(id), what, severity, "test")


func test_eating_fills_by_calories_and_water() -> void:
	var sim: Sim = world()
	var p: Person = sim.person(3)
	p.needs.merge({"hunger": 20.0, "thirst": 20.0, "mood": 50.0}, true)
	var seen: Array[Dictionary] = []
	sim.event.connect(func(e: Dictionary) -> void:
		if e.type == &"ate":
			seen.append(e))
	check(feed(sim, 3, MEAL).ok, "eats")
	close(p.needs.hunger, 20.0 + 520.0 / 14.0, 0.01, "hunger")
	close(p.needs.thirst, 20.0 + 250.0 / 15.0, 0.01, "thirst")
	check(p.needs.mood > 50.0, "tasty food lifts the mood")
	same(seen.size(), 1, "one event")
	same([seen[0].actor, seen[0].data.fed_by, seen[0].data.name], [3, 3, "Rice and stew"], "who ate what")
	feed(sim, 3, MEAL.merged({"taste": 5.0}, true))
	check(p.needs.mood < 56.0, "bad food does not")


func test_nobody_eats_more_than_fits() -> void:
	var sim: Sim = world()
	var big: int = dish(sim, 3, MEAL, {"kcal": 5000.0, "grams": 4000.0})
	sim.person(3).needs.hunger = 35.0
	var r: Dictionary = sim.submit(3, &"eat", {"item": big})
	check(r.ok and r.data.share < 0.3, "eats part of it")
	check(sim.item(big) != null, "the rest is still there")
	same(why(sim.submit(3, &"eat", {"item": big})), "full", "then is full")


func test_eat_fails() -> void:
	var sim: Sim = world()
	var pot: Item = sim.make_item("pot", 1.0, Sim.in_hands(sim.person(1)))
	same(why(sim.submit(1, &"eat", {"item": pot.id})), "not_food", "an empty pot")
	same(why(sim.submit(1, &"eat", {"item": 99999})), "no_such_item", "nothing")
	var d: int = dish(sim, 1, MEAL)
	same(why(sim.submit(1, &"eat", {"item": d, "share": 0.0})), "bad_args", "no share")
	same(why(sim.submit(1, &"eat", {"item": d, "eater": 77})), "no_such_person", "nobody")
	same(why(sim.submit(3, &"eat", {"item": d})), "too_far", "in someone else's hands")
	same(why(sim.submit(1, &"eat", {"item": d, "eater": 3})), "too_far", "the eater is elsewhere")
	var before: PackedByteArray = var_to_bytes(sim.to_dict())
	sim.submit(1, &"eat", {"item": d, "eater": 3})
	check(before == var_to_bytes(sim.to_dict()), "a failure changes nothing")
	sim.person(2).activity = {"verb": "faint", "since": sim.clock.t, "until": sim.clock.t + 45.0}
	same(why(sim.submit(1, &"eat", {"item": d, "eater": 2})), "cannot", "someone who fainted")
	sim.person(2).alive = false
	same(why(sim.submit(1, &"eat", {"item": d, "eater": 2})), "dead", "the dead")


func test_who_lets_himself_be_fed() -> void:
	var sim: Sim = world()
	put_at(sim, 3, "home/tap")
	put_at(sim, 1, "home/tap")
	var p: Person = sim.person(3)
	p.needs.hunger = 70.0
	same(why(feed(sim, 3, MEAL, 1)), "refused", "healthy and not hungry")
	p.needs.hunger = 40.0
	check(feed(sim, 3, MEAL, 1).ok, "hungry")
	p.needs.hunger = 40.0
	p.relations[1] = {"kind": "neighbour", "warmth": -60}
	same(why(feed(sim, 3, MEAL, 1)), "refused", "from someone he cannot stand")
	hurt(sim, 3, "fever", 80.0)
	check(feed(sim, 3, MEAL, 1).ok, "too ill to resist")
	p.needs.hunger = 97.0
	same(why(feed(sim, 3, MEAL, 1)), "full", "full is full")
	sim.person(2).activity = {"verb": "sleep", "since": sim.clock.t}
	put_at(sim, 2, "home/tap")
	check(feed(sim, 2, PORRIDGE, 1).ok and sim.person(2).is_awake(), "Rosa is woken and takes it from her child")


func test_drinking() -> void:
	var sim: Sim = world()
	var p: Person = sim.person(1)
	p.needs.thirst = 20.0
	same(why(sim.submit(1, &"drink", {"object": "home/tap"})), "too_far", "across the room")
	same(why(sim.submit(1, &"drink", {"object": "home/stove"})), "nothing_there", "a stove")
	same(why(sim.submit(1, &"drink", {})), "bad_args", "from what?")
	same(why(sim.submit(1, &"drink", {"item": 99999})), "nothing_there", "no such cup")
	put_at(sim, 1, "home/tap")
	check(sim.submit(1, &"drink", {"object": "home/tap", "ml": 300}).ok, "from the tap")
	close(p.needs.thirst, 40.0, 0.01, "300 ml")
	var dry: int = dish(sim, 1, MEAL, {"water_ml": 0.0})
	same(why(sim.submit(1, &"drink", {"item": dry})), "nothing_there", "nothing to drink in it")
	same(why(sim.submit(3, &"drink", {"item": dry})), "too_far", "not his")
	var soup: int = dish(sim, 1, PORRIDGE)
	check(sim.submit(1, &"drink", {"item": soup, "ml": 240}).ok, "from a bowl")
	close(p.needs.thirst, 56.0, 0.01, "240 ml")
	close(sim.system(&"cooking").call("facts", sim, sim.item(soup)).water_ml, 240.0, 0.01, "half is left")
	put_at(sim, 2, "home/tap")
	sim.person(2).needs.thirst = 30.0
	check(sim.submit(1, &"drink", {"object": "home/tap", "drinker": 2}).ok, "gives Rosa water")
	check(sim.person(2).needs.thirst > 50.0, "which she drank")
	sim.person(2).needs.thirst = 95.0
	same(why(sim.submit(1, &"drink", {"object": "home/tap", "drinker": 2})), "refused", "she has had enough")


func test_washing() -> void:
	var sim: Sim = world()
	var p: Person = sim.person(1)
	p.needs.hygiene = 10.0
	same(why(sim.submit(1, &"use", {"object": "home/tap"})), "too_far", "across the room")
	put_at(sim, 1, "home/tap")
	check(sim.submit(1, &"use", {"object": "home/tap"}).ok, "washes")
	close(p.needs.hygiene, 70.0, 0.01, "clean")
	same(needs(sim).apply(sim, p, &"use", {"object": "home/tap", "item": 1}).why, "not_mine", "filling a pot is cooking")
	same(needs(sim).apply(sim, p, &"use", {"object": "home/stove"}).why, "not_mine", "so is the stove")
	same(needs(sim).apply(sim, p, &"use", {"object": "nowhere"}).why, "not_mine", "or anything else")


func test_sleep_and_beds() -> void:
	var sim: Sim = world()
	same(why(sim.submit(1, &"sleep", {"object": "home/bed_1"})), "too_far", "bed out of reach")
	same(why(sim.submit(1, &"sleep", {"object": "home/stove"})), "cannot", "a stove is no bed")
	same(why(sim.submit(1, &"sleep", {"wake": true})), "cannot", "already up")
	put_at(sim, 1, "home/bed_1")
	put_at(sim, 2, "home/bed_1")
	check(sim.submit(2, &"sleep", {"object": "home/bed_1"}).ok, "Rosa lies down")
	same(why(sim.submit(1, &"sleep", {"object": "home/bed_1"})), "in_use", "one bed, one person")
	same(why(sim.submit(2, &"sleep", {})), "asleep", "already asleep")
	same(why(sim.submit(2, &"drink", {"object": "home/tap"})), "asleep", "the asleep do nothing")
	check(sim.submit(2, &"sleep", {"wake": true}).ok and sim.person(2).is_awake(), "gets up")
	check(sim.submit(1, &"sleep", {"object": "home/bed_1"}).ok, "now it is free")


func test_a_bed_is_better_than_the_floor_and_people_wake_rested() -> void:
	var sim: Sim = world()
	var woke: Dictionary = {}
	sim.event.connect(func(e: Dictionary) -> void:
		if e.type == &"woke":
			woke[e.actor] = e.data.slept_min)
	for id: int in [3, 4]:
		sim.person(id).needs.merge({"energy": 30.0, "hunger": 80.0, "thirst": 90.0}, true)
	put_at(sim, 3, "house_1/bed_1")
	sim.submit(3, &"sleep", {"object": "house_1/bed_1"})
	sim.submit(4, &"sleep", {})
	run(sim, 14.0 * 60.0)
	check(woke.has(3) and woke.has(4), "both woke by themselves")
	close(woke.get(3, 0.0) / 60.0, 7.4, 0.2, "hours in bed")
	check(woke.get(4, 0.0) > woke.get(3, 0.0) + 120.0, "the floor takes longer")
	check(sim.person(3).needs.hunger < 70.0 and sim.person(3).needs.hunger > 30.0, "got hungry, slowly")


func test_no_sleep_makes_people_faint_and_worn_out() -> void:
	var sim: Sim = world()
	var p: Person = sim.person(3)
	p.needs.energy = 7.0
	var causes: Array = []
	sim.event.connect(func(e: Dictionary) -> void:
		if e.type == &"fainted":
			causes.append(e.data.cause))
	for h: int in 6:
		p.needs.merge({"hunger": 80.0, "thirst": 80.0}, true)
		run(sim, 60.0)
	same(causes, ["tired"], "faints once")
	check(has(p, "exhaustion"), "and is worn out")
	same(why(sim.submit(3, &"sleep", {"wake": true})), "cannot", "nobody wakes from a faint by wishing")
	run(sim, 180.0)
	check(p.is_awake(), "comes round")


func test_the_clinic() -> void:
	var sim: Sim = world()
	sim.clock.t = DAY + 10.0 * 60.0
	hurt(sim, 3, "cut", 50.0)
	var visit: Callable = func(id: int) -> String: return why(sim.submit(id, &"visit_clinic", {}))
	same(visit.call(3), "not_here", "from home")
	put_at(sim, 3, "clinic/desk")
	put_at(sim, 5, "clinic/desk")
	same(visit.call(3), "closed", "nobody at work there")
	put_at(sim, 4, "clinic/desk")
	same(visit.call(3), "closed", "the assistant is there but not working")
	sim.person(4).activity = {"verb": "work", "since": sim.clock.t}
	same(visit.call(5), "not_needed", "nothing wrong with him")
	var before: int = sim.balance("org:clinic")
	check(sim.submit(3, &"visit_clinic", {}).ok, "treated")
	same([sim.person(3).money, sim.balance("org:clinic") - before], [480, 120], "the fee moved")
	check(severity(sim.person(3), "cut") > 30.0, "not cured on the spot")
	same(visit.call(3), "not_needed", "not twice in a row")
	sim.pay("p:5", "p:6", 590, "spent")
	hurt(sim, 5, "cold", 40.0)
	same(visit.call(5), "no_money", "ten coins")
	sim.clock.t = DAY + 20.0 * 60.0
	same(visit.call(5), "closed", "in the evening")


func test_the_player_can_pay_for_her_mother_if_both_are_there() -> void:
	var sim: Sim = world()
	sim.clock.t = DAY + 10.0 * 60.0
	put_at(sim, 4, "clinic/desk")
	sim.person(4).activity = {"verb": "work", "since": sim.clock.t}
	put_at(sim, 1, "clinic/desk")
	same(why(sim.submit(1, &"visit_clinic", {})), "not_needed", "Rosa is at home, so she cannot be treated")
	put_at(sim, 2, "clinic/desk")
	same(why(sim.submit(2, &"visit_clinic", {})), "no_money", "Rosa has only 60")
	var r: Dictionary = sim.submit(1, &"visit_clinic", {})
	check(r.ok and r.data.patient == 2, "the player pays for her")
	same(sim.person(1).money, 20, "most of the money is gone")


func test_eating_off_a_stall_is_theft() -> void:
	var sim: Sim = world()
	var seen: Array = []
	sim.event.connect(func(e: Dictionary) -> void:
		if e.type == &"theft":
			seen.append(e.data.seen_by))
	put_at(sim, 1, "market/stall_1")
	put_at(sim, 3, "market/stall_1")
	var id: int = dish(sim, 1, MEAL)
	sim.item(id).owner = "shop:market"
	sim.submit(1, &"eat", {"item": id, "share": 0.2})
	same(seen, [[3]], "and it was seen")
	id = dish(sim, 1, MEAL)
	sim.item(id).owner = "p:2"
	sim.submit(1, &"eat", {"item": id, "share": 0.2})
	same(seen.size(), 1, "food of your own home is not")
