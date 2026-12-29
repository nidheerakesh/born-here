extends NeedsLab
## Rosa at the start of the story, with food really cooked by the player: three
## bowls a day of 50 g rice, about 180 kcal each.

const SEEDS: int = 5
const RECIPE: Dictionary = {"rice": 50.0, "salt": 3.0}
const FRIED: Dictionary = {"egg": 100.0, "oil": 12.0, "chilli": 1.6, "salt": 1.2}


func town(seed_value: int) -> Sim:
	for k: String in Ingredients.kinds:
		if not Data.dict("items").has(k):  # until the economy's list has every ingredient
			Data.dict("items")[k] = {"name": Ingredients.kinds[k].n, "unit": "g"}
	var sim: Sim = world(seed_value, 1.0, true)
	only(sim, [1, 2, 4])
	return sim


## The player cooks this for real, lets it cool, and carries it to the bed.
func cook(sim: Sim, stuff: Dictionary, water: float, minutes: float) -> int:
	var me: Person = sim.person(1)
	me.activity = {}
	var pot: Item = sim.make_item("pot" if water > 0.0 else "pan", 1.0, Sim.in_hands(me), me.key())
	if water > 0.0:
		put_at(sim, 1, "home/tap")
		check(sim.submit(1, &"use", {"object": "home/tap", "item": pot.id, "set": water}).ok, "fills the pot")
	put_at(sim, 1, "home/stove")
	for k: String in stuff:
		var i: Item = sim.make_item(k, stuff[k], Sim.in_bag(me), me.key())
		check(sim.submit(1, &"cook", {"op": "add", "vessel": pot.id, "item": i.id}).ok, "adds " + k)
	check(sim.submit(1, &"use", {"object": "home/stove", "item": pot.id, "set": 2}).ok, "lights the stove")
	for n: int in roundi(minutes / 3.0):
		run(sim, 3.0)
		sim.submit(1, &"cook", {"op": "stir", "vessel": pot.id})
	sim.submit(1, &"use", {"object": "home/stove", "set": 0})
	sim.move_item(pot, Sim.in_hands(me))
	run(sim, 60.0 - roundi(minutes / 3.0) * 3.0)
	return pot.id


func water_in_a_bowl(sim: Sim) -> void:
	var me: Person = sim.person(1)
	var bowl: Item = sim.make_item("bowl", 1.0, Sim.in_hands(me), me.key())
	put_at(sim, 1, "home/tap")
	sim.submit(1, &"use", {"object": "home/tap", "item": bowl.id, "set": 400})
	put_at(sim, 1, "home/bed_1")
	sim.submit(1, &"drink", {"item": bowl.id, "drinker": 2})
	sim.move_item(bowl, Sim.at_place("home", me.pos))


func one_day(sim: Sim, how: String, day: int) -> void:
	var rosa: Person = sim.person(2)
	var me: Person = sim.person(1)
	for h: int in 24:
		if not rosa.alive:
			return
		me.needs.merge({"hunger": 90.0, "thirst": 100.0, "energy": 100.0, "hygiene": 90.0}, true)
		if how == "nothing":
			run(sim, 60.0)
			continue
		if how == "clinic" and day == 0 and h == 3:
			for id: int in [1, 2, 4]:
				if id != 1:
					sim.person(id).activity = {}
				put_at(sim, id, "clinic/desk")
			sim.person(4).activity = {"verb": "work", "since": sim.clock.t}
			sim.clock.t = maxf(sim.clock.t, 9.5 * 60.0)
			check(sim.submit(1, &"visit_clinic", {}).ok, "the player pays")
			put_at(sim, 2, "home/bed_1")
		var pot: int = 0
		if how in ["porridge", "clinic"] and h in [1, 6, 12]:
			pot = cook(sim, RECIPE, 520.0, 30.0)
		elif how == "fiery" and h in [1, 6, 12]:
			pot = cook(sim, FRIED, 0.0, 6.0)
		put_at(sim, 1, "home/bed_1")
		put_at(sim, 2, "home/bed_1")
		if h in [0, 4, 8, 12, 15]:
			water_in_a_bowl(sim)
		if pot > 0:
			sim.submit(1, &"eat", {"item": pot, "eater": 2})
			sim.move_item(sim.item(pot), Sim.at_place("home", me.pos))
		else:
			if rosa.is_awake() and h not in [2, 7, 13]:
				sim.submit(2, &"sleep", {"object": "home/bed_1"})
			run(sim, 60.0)


## Lives up to `days` days and returns one row a day.
func life(seed_value: int, how: String, days: int) -> Dictionary:
	var sim: Sim = town(seed_value)
	var rosa: Person = sim.person(2)
	var out: Dictionary = {"rows": [], "died": -1.0, "cause": ""}
	sim.event.connect(func(e: Dictionary) -> void:
		if e.type == &"died" and e.actor == 2:
			out.died = (e.t - 390.0) / DAY
			out.cause = e.data.cause)
	for d: int in days:
		if not rosa.alive:
			break
		one_day(sim, how, d)
		var ills: Array = []
		for c: Dictionary in rosa.conditions:
			ills.append("%s %d (%s)" % [c.id, roundi(c.severity), " ".join(c.signs)])
		out.rows.append({"health": rosa.health, "fever": severity(rosa, "fever"), "ills": ills, "hunger": rosa.needs.hunger})
	return out


func show_life(how: String, l: Dictionary) -> void:
	print("    Rosa, %s:" % how)
	for n: int in l.rows.size():
		var r: Dictionary = l.rows[n]
		print("      day %d  health %3d  hunger %3d  %s" % [n + 1, roundi(r.health), roundi(r.hunger), ", ".join(r.ills)])
	if l.died >= 0.0:
		print("      dies of %s after %.1f days" % [l.cause, l.died])


func test_the_bowl_is_a_real_small_bowl_of_rice_porridge() -> void:
	var sim: Sim = town(1)
	var f: Dictionary = sim.system(&"cooking").call("facts", sim, sim.item(cook(sim, RECIPE, 520.0, 30.0)))
	print("    rice porridge: ", f)
	close(f.kcal, 180.0, 5.0, "calories")
	check(f.gentle >= 85.0 and f.safe >= 99.0 and f.temp_c < 65.0, "gentle, safe and cool enough")


func test_with_no_help_at_all_she_dies_of_thirst_after_days() -> void:
	show_life("left with nothing", life(1, "nothing", 8))
	for n: int in range(1, SEEDS + 1):
		var l: Dictionary = life(n, "nothing", 8)
		check(l.died > 1.8 and l.died < 5.0, "seed %d: died after %s days" % [n, l.died])
		check(l.rows[0].health < 62.0, "worse on the first day")
		for d: int in range(1, l.rows.size()):
			check(l.rows[d].health < l.rows[d - 1].health, "seed %d: worse on day %d" % [n, d + 1])


func test_with_water_only_she_gets_worse_day_by_day() -> void:
	show_life("water and rest only", life(1, "water", 14))
	for n: int in range(1, SEEDS + 1):
		var l: Dictionary = life(n, "water", 14)
		check(l.died > 3.5 and l.died < 9.0, "seed %d: died after %s days" % [n, l.died])
		check(l.rows[2].health < l.rows[0].health - 5.0 and l.rows[2].fever > 45.0, "seed %d: clearly worse by day 3" % n)


func test_three_small_bowls_a_day_carry_her_through() -> void:
	show_life("rice porridge, water and rest", life(1, "porridge", 7))
	for n: int in range(1, SEEDS + 1):
		var l: Dictionary = life(n, "porridge", 7)
		check(l.died < 0.0, "seed %d: lives" % n)
		check(l.rows[0].fever > 15.0, "seed %d: not cured in a day" % n)
		check(l.rows[1].fever < 32.0, "seed %d: better by day 2, fever %s" % [n, l.rows[1].fever])
		check(l.rows[5].fever == 0.0, "seed %d: over it by day 6, fever %s" % [n, l.rows[5].fever])
		check(l.rows[6].health > 80.0 and l.rows[3].hunger > 40.0, "seed %d: strong again, %s" % [n, l.rows[6]])


func test_the_clinic_makes_it_quicker() -> void:
	show_life("rice porridge, water, rest and the clinic on day 1", life(1, "clinic", 7))
	for n: int in range(1, SEEDS + 1):
		var a: Dictionary = life(n, "porridge", 1).rows[0]
		var b: Dictionary = life(n, "clinic", 1).rows[0]
		check(b.fever > 0.0 and b.fever < a.fever - 8.0, "seed %d: fever %s against %s" % [n, b.fever, a.fever])


func test_gentle_food_helps_clearly_more_than_fiery_food() -> void:
	var sim: Sim = town(1)
	print("    fried: ", sim.system(&"cooking").call("facts", sim, sim.item(cook(sim, FRIED, 0.0, 6.0))))
	show_life("fiery fried egg, water and rest", life(1, "fiery", 7))
	for n: int in range(1, SEEDS + 1):
		var a: Dictionary = life(n, "porridge", 3).rows[2]
		var b: Dictionary = life(n, "fiery", 3).rows[2]
		check(a.fever < b.fever - 12.0, "seed %d: fever %s against %s" % [n, a.fever, b.fever])
		check(a.health > b.health + 2.0, "seed %d: health %s against %s" % [n, a.health, b.health])
