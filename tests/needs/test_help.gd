extends NeedsLab
## Fainting, helping someone who fainted, the last hours, the clinic, theft and grief.


func why(r: Dictionary) -> String:
	return r.why


func harm(sim: Sim, id: int, what: String, severity_of: float) -> void:
	needs(sim).call("harm", sim, sim.person(id), what, severity_of, "test")


func inner(sim: Sim, id: int) -> Dictionary:
	return needs(sim).call("inner", sim.person(id))


func at_clinic(sim: Sim, ids: Array[int]) -> void:
	sim.clock.t = DAY + 600.0
	for id: int in ids:
		put_at(sim, id, "clinic/desk")
	put_at(sim, 4, "clinic/desk")
	sim.person(4).activity = {"verb": "work", "since": sim.clock.t}


func hear(sim: Sim, type: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	sim.event.connect(func(e: Dictionary) -> void:
		if e.type == type:
			out.append(e))
	return out


# --- Fainting ---

func test_a_faint_is_short_and_keeps_the_bed() -> void:
	var sim: Sim = world()
	only(sim, [3, 4])
	var p: Person = sim.person(3)
	put_at(sim, 3, "house_1/bed_1")
	put_at(sim, 4, "house_1/bed_1")
	sim.submit(3, &"sleep", {"object": "house_1/bed_1"})
	needs(sim).get_script().get_script_constant_map().Rest.faint(sim, p, inner(sim, 3), "test", sim.clock.t)
	same(p.activity.get("bed", ""), "house_1/bed_1", "still in the bed")
	same(why(sim.submit(4, &"sleep", {"object": "house_1/bed_1"})), "in_use", "which is taken")
	var woke: Array[Dictionary] = hear(sim, &"woke")
	run(sim, 55.0)
	check(p.is_awake() and woke.size() == 1 and woke[0].data.slept_min <= 50.0, "round again within 50 minutes")


func test_the_worst_off_do_not_lie_fainted_for_ever() -> void:
	var sim: Sim = world(3)
	only(sim, [3])
	var p: Person = sim.person(3)
	for what: String in ["fever", "food_poisoning", "exhaustion"]:
		harm(sim, 3, what, 95.0)
	p.needs.merge({"energy": 4.0, "thirst": 40.0}, true)
	p.health = 25.0
	var longest: float = 0.0
	var spell: float = 0.0
	while p.alive:
		run(sim, 5.0)
		spell = 0.0 if p.is_awake() else spell + 5.0
		longest = maxf(longest, spell)
	check(longest > 0.0 and longest <= 190.0, "longest faint %s min" % longest)


func test_water_brings_a_fainted_person_round_and_can_save_her() -> void:
	var saved: int = 0
	var lost: int = 0
	for helped: bool in [false, true]:
		for seed_value: int in 4:
			var sim: Sim = world(seed_value)
			only(sim, [5, 6])
			var p: Person = sim.person(5)
			while p.alive and (p.is_awake() or p.health > 4.0):
				run(sim, 5.0)
			check(p.alive, "down, but not dead yet")
			put_at(sim, 6, "house_2/tap")
			put_at(sim, 5, "house_2/tap")
			sim.person(6).activity = {}
			sim.person(6).needs.merge({"hunger": 80.0, "thirst": 80.0, "energy": 80.0}, true)
			if helped:
				same(why(feed(sim, 5, PORRIDGE, 6)), "cannot", "food has to wait")
				var r: Dictionary = sim.submit(6, &"drink", {"object": "house_2/tap", "drinker": 5, "ml": 500})
				check(r.ok and r.data.ml <= 60.01, "a little at a time")
				for n: int in 9:
					sim.submit(6, &"drink", {"object": "house_2/tap", "drinker": 5})
				run(sim, 90.0)
				check(p.is_awake(), "comes round sooner")
				for h: int in 72:
					sim.person(6).needs.merge({"hunger": 80.0, "thirst": 80.0, "energy": 80.0}, true)
					if h % 3 == 0:
						sim.submit(6, &"drink", {"object": "house_2/tap", "drinker": 5})
					if h % 6 == 0:
						feed(sim, 5, PORRIDGE, 6)
					sim.submit(5, &"sleep", {})
					run(sim, 60.0)
			else:
				run(sim, 3.0 * DAY)
			saved += 1 if helped and p.alive else 0
			lost += 1 if not helped and not p.alive else 0
	same([saved, lost], [4, 4], "all the helped live and the others die")


# --- Dying ---

func test_death_needs_a_faint_in_this_collapse_and_a_fresh_warning() -> void:
	var sim: Sim = world()
	only(sim, [3])
	var p: Person = sim.person(3)
	var vital: GDScript = needs(sim).get_script().get_script_constant_map().Vital
	harm(sim, 3, "fever", 100.0)
	var s: Dictionary = inner(sim, 3)
	var now: float = sim.clock.t + 3000.0
	var rock_bottom: Callable = func(grave: float, fainted: float) -> bool:
		p.alive = true
		p.health = 0.0
		p.activity = {"verb": "faint", "since": now, "until": now + 60.0}
		s.merge({"grave_since": grave, "grave_low": 0.0, "fainted_at": fainted}, true)
		vital.pass_time(sim, p, s, now, 0.08)
		return p.alive
	check(not rock_bottom.call(now - 800.0, now - 100.0), "warned and fainted: dies")
	check(rock_bottom.call(now - 800.0, -1.0), "never fainted")
	check(rock_bottom.call(now - 800.0, now - 900.0), "fainted before this collapse")
	check(rock_bottom.call(now - 800.0, now - 30.0), "fainted just now")
	check(rock_bottom.call(now - 600.0, now - 100.0), "only ten hours of warning")


func test_picking_up_starts_the_warning_over() -> void:
	var sim: Sim = world()
	only(sim, [3])
	var p: Person = sim.person(3)
	var vital: GDScript = needs(sim).get_script().get_script_constant_map().Vital
	var s: Dictionary = inner(sim, 3)
	p.health = 10.0
	vital.pass_time(sim, p, s, 1000.0, 0.08)
	same(s.grave_since, 1000.0, "a collapse begins")
	p.health = 20.0
	vital.pass_time(sim, p, s, 2000.0, 0.08)
	same(s.grave_since, 2000.0, "she had picked up, so this is a new one")
	p.health = 18.0
	vital.pass_time(sim, p, s, 3000.0, 0.08)
	same(s.grave_since, 2000.0, "and it goes on")


func test_elders_and_children_are_frailer() -> void:
	var left: Dictionary = {}
	for age: float in [8.0, 30.0, 70.0]:
		var sim: Sim = world(4)
		only(sim, [3])
		sim.person(3).age = age
		harm(sim, 3, "fever", 60.0)
		run(sim, DAY)
		left[age] = [sim.person(3).health, severity(sim.person(3), "fever")]
	check(left[8.0][0] < left[30.0][0] - 1.0 and left[70.0][0] < left[30.0][0] - 1.0, "health %s" % left)
	check(left[70.0][1] > left[30.0][1] + 1.0, "fever %s" % left)


# --- Sleep and illness ---

func test_hunger_and_thirst_wake_a_sleeper() -> void:
	for need: String in ["hunger", "thirst"]:
		var sim: Sim = world()
		only(sim, [3])
		var p: Person = sim.person(3)
		p.needs.merge({"hunger": 60.0, "thirst": 60.0, "energy": 50.0}, true)
		p.needs[need] = 14.0
		sim.submit(3, &"sleep", {})
		run(sim, 170.0)
		check(not p.is_awake(), "sleeps at first")
		run(sim, 60.0)
		check(p.is_awake() and p.needs.energy < 95.0, "%s wakes him" % need)


func test_a_dirty_wound_becomes_a_fever_and_a_clean_one_does_not() -> void:
	for clean: bool in [true, false]:
		var sim: Sim = world(2)
		only(sim, [3])
		harm(sim, 3, "cut", 70.0)
		for h: int in 24:
			sim.person(3).needs.merge({"hunger": 60.0, "thirst": 60.0, "energy": 60.0, "hygiene": 80.0 if clean else 5.0}, true)
			run(sim, 60.0)
		same(has(sim.person(3), "fever"), not clean, "clean %s" % clean)


func test_two_colds_do_not_come_right_after_each_other() -> void:
	var sim: Sim = world(2)
	only(sim, [3, 4])
	var p: Person = sim.person(3)
	harm(sim, 3, "cold", 20.0)
	p.conditions.clear()
	var caught: Array[Dictionary] = hear(sim, &"fell_ill")
	var began: float = sim.clock.t
	for h: int in 24 * 30:
		sim.person(4).conditions.clear()
		harm(sim, 4, "cold", 30.0)
		p.needs.merge({"hunger": 60.0, "thirst": 60.0, "energy": 14.0, "hygiene": 10.0}, true)
		run(sim, 60.0)
		if has(p, "cold"):
			break
	check(has(p, "cold"), "caught again in the end")
	check(sim.clock.t - began > 8.0 * DAY, "after %s days" % ((sim.clock.t - began) / DAY))
	caught.clear()


func test_washing_makes_wet_and_wet_makes_cold() -> void:
	var sim: Sim = world()
	only(sim, [3, 5])
	put_at(sim, 3, "house_1/tap")
	sim.submit(3, &"use", {"object": "house_1/tap"})
	run(sim, 40.0)
	check(sim.person(3).needs.temp_c < sim.person(5).needs.temp_c - 0.05, "cooler")


func test_long_tiredness_ends_in_exhaustion_without_a_faint() -> void:
	var sim: Sim = world()
	only(sim, [3])
	var fainted: Array[Dictionary] = hear(sim, &"fainted")
	for h: int in 6:
		sim.person(3).needs.merge({"energy": 10.0, "hunger": 80.0, "thirst": 80.0}, true)
		run(sim, 60.0)
	check(has(sim.person(3), "exhaustion") and fainted.is_empty(), "worn out")


func test_body_heat_stays_believable() -> void:
	var sim: Sim = world()
	only(sim, [3])
	for what: String in ["cold", "fever", "food_poisoning", "burn", "cut"]:
		harm(sim, 3, what, 100.0)
	for h: int in 10:
		run(sim, 60.0)
		check(sim.person(3).needs.temp_c <= 41.5 and sim.person(3).needs.temp_c >= 35.0, "%s" % sim.person(3).needs.temp_c)


# --- The clinic ---

func test_the_clinic_helps_against_starvation_and_thirst() -> void:
	for what: String in ["starvation", "dehydration"]:
		var left: Array[float] = []
		for treat: bool in [false, true]:
			var sim: Sim = world(3)
			only(sim, [3, 4])
			at_clinic(sim, [3])
			var p: Person = sim.person(3)
			p.needs.merge({"hunger": 5.0, "thirst": 5.0}, true)
			inner(sim, 3)["food" if what == "starvation" else "water"] = 28.0
			run(sim, 5.0)
			check(severity(p, what) > 45.0, "ill with " + what)
			if treat:
				check(sim.submit(3, &"visit_clinic", {}).ok, "treated")
			run(sim, 600.0)
			left.append(severity(p, what))
		check(left[1] < left[0] - 25.0, "%s: %s" % [what, left])


func test_a_scratch_is_not_worth_the_fee() -> void:
	var sim: Sim = world()
	at_clinic(sim, [1])
	harm(sim, 1, "cut", 8.0)
	same(why(sim.submit(1, &"visit_clinic", {})), "not_needed", "a scratch")
	same(sim.person(1).money, 140, "costs nothing")


func test_the_clinic_takes_the_sickest_who_is_near() -> void:
	var sim: Sim = world()
	at_clinic(sim, [5, 6, 7])
	harm(sim, 5, "cold", 30.0)
	harm(sim, 6, "fever", 50.0)
	harm(sim, 7, "fever", 80.0)
	sim.person(7).pos = sim.person(5).pos + Vector3(5.0, 0, 0)
	same(sim.submit(5, &"visit_clinic", {}).data.get("patient"), 6, "worse than he is, and beside him")
	sim.person(7).pos = sim.person(5).pos
	same(sim.submit(5, &"visit_clinic", {}).data.get("patient"), 7, "the worst, once he has come close")
	harm(sim, 3, "fever", 90.0)
	put_at(sim, 3, "clinic/desk")
	same(sim.submit(5, &"visit_clinic", {}).data.get("patient"), 5, "not someone of another home")


# --- What others feel ---

func test_theft_is_always_told_and_only_hurts_who_saw() -> void:
	var sim: Sim = world()
	var told: Array[Dictionary] = hear(sim, &"theft")
	put_at(sim, 1, "house_1/tap")
	sim.person(3).place = "farm"
	sim.person(4).place = "farm"
	var soup: int = dish(sim, 1, PORRIDGE)
	sim.item(soup).owner = "p:3"
	sim.person(1).needs.merge({"hunger": 20.0, "thirst": 20.0}, true)
	var mood: float = sim.person(3).needs.mood
	sim.submit(1, &"drink", {"item": soup, "ml": 100})
	same([told.size(), told[0].data.seen_by if told else null], [1, []], "drinking his soup, unseen")
	same(sim.person(3).needs.mood, mood, "he does not know")
	put_at(sim, 3, "house_1/tap")
	sim.submit(1, &"eat", {"item": soup, "share": 0.1})
	same([told.size(), told[1].data.seen_by if told.size() > 1 else null], [2, [3]], "eating it before his eyes")
	check(sim.person(3).needs.mood < mood, "that hurts")


func test_kindness_fades_when_repeated_by_one_person() -> void:
	var sim: Sim = world()
	var p: Person = sim.person(1)
	p.needs.mood = 0.0
	for n: int in 40:
		sim.emit_event(&"gestured", 2, {"kind": "hug", "to": 1})
	var one: float = p.needs.mood
	check(one > 5.0 and one < 13.0, "forty hugs lift %s" % one)
	sim.emit_event(&"gestured", 3, {"kind": "hug", "to": 1})
	check(p.needs.mood > one + 5.0, "someone else's still counts")
	for h: int in 48:
		p.needs.merge({"hunger": 60.0, "thirst": 60.0, "energy": 60.0}, true)
		run(sim, 60.0)
	p.needs.mood = 0.0
	sim.emit_event(&"gestured", 2, {"kind": "hug", "to": 1})
	check(p.needs.mood > 2.0, "and hers again after a while, %s" % p.needs.mood)


func test_grief_comes_when_people_hear() -> void:
	var sim: Sim = world()
	only(sim, [1, 2, 3, 4, 5])
	for id: int in [3, 4, 5]:
		sim.person(id).relations[2] = {"kind": "friend", "warmth": 60}
	for id: int in [1, 3, 4, 5]:
		sim.person(id).needs.mood = 60.0
	put_at(sim, 3, "farm/well")
	put_at(sim, 4, "tea_stall/tap")
	put_at(sim, 1, "clinic/desk")
	put_at(sim, 5, "home/tap")
	sim.person(2).alive = false
	sim.emit_event(&"died", 2, {"cause": "fever"})
	check(sim.person(1).needs.mood < 30.0 and sim.person(5).needs.mood < 40.0, "her child, and who was there")
	run(sim, 10.0)
	check(sim.person(3).needs.mood > 55.0 and sim.person(4).needs.mood > 55.0, "the others do not know yet")
	put_at(sim, 5, "farm/well")
	run(sim, 10.0)
	check(sim.person(3).needs.mood < 40.0, "Omar hears it from Kofi")
	check(sim.person(4).needs.mood > 50.0, "Lena has not")
	run(sim, DAY)
	same(inner(sim, 4).news, [], "a day later everyone knows")


func test_the_clinic_refills_the_store_of_water_at_once() -> void:
	var sim: Sim = world(3)
	at_clinic(sim, [3])
	inner(sim, 3).water = 28.0
	sim.person(3).needs.thirst = 30.0
	harm(sim, 3, "fever", 40.0)
	check(sim.submit(3, &"visit_clinic", {}).ok, "treated")
	check(inner(sim, 3).water >= 60.0, "store %s" % inner(sim, 3).water)


func test_being_ill_costs_water_and_strength() -> void:
	var sim: Sim = world(3)
	only(sim, [3, 7])
	for id: int in [3, 7]:
		sim.person(id).needs.merge({"thirst": 90.0, "energy": 90.0, "hygiene": 90.0}, true)
	harm(sim, 3, "food_poisoning", 60.0)  # below the point of fainting, which would rest him
	run(sim, 240.0)
	for need: String in ["thirst", "energy", "hygiene"]:
		check(sim.person(3).needs[need] < sim.person(7).needs[need] - 3.0, "%s: %s against %s" % [need, sim.person(3).needs[need], sim.person(7).needs[need]])


func test_a_sleeper_given_water_from_the_tap_wakes() -> void:
	var sim: Sim = world()
	put_at(sim, 1, "home/tap")
	put_at(sim, 2, "home/tap")
	sim.person(2).needs.thirst = 40.0
	sim.submit(2, &"sleep", {})
	check(sim.submit(1, &"drink", {"object": "home/tap", "drinker": 2}).ok, "her child gives her water")
	check(sim.person(2).is_awake(), "she had to wake to drink it")
