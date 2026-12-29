extends NeedsLab
## Long, ordinary lives, missed meals, saving, and speed.


func test_thirty_sensible_days_keep_people_well() -> void:
	for id: int in [1, 5, 8]:
		for seed_value: int in 3:
			var sim: Sim = world(seed_value + 20)
			only(sim, [id])
			var p: Person = sim.person(id)
			var low: Array[float] = [100.0]
			for d: int in 30:
				sensible_day(sim, id, true, func() -> void: low[0] = minf(low[0], p.health))
			check(low[0] > 80.0, "person %d, seed %d: lowest health %s" % [id, seed_value, low[0]])
			check(p.alive and p.needs.hunger > 30.0 and p.needs.energy > 40.0 and p.needs.mood > 45.0, "in good shape: %s" % p.needs)


func test_skipping_meals_harms_on_a_later_day() -> void:
	var sim: Sim = world(3)
	only(sim, [3])
	var p: Person = sim.person(3)
	sensible_day(sim, 3)
	p.conditions.clear()
	var mood: float = p.needs.mood
	sensible_day(sim, 3, false)
	same(p.health, 100.0, "no harm on the first day")
	check(p.needs.mood < mood - 10.0, "but it shows in mood, %s from %s" % [p.needs.mood, mood])
	var other: Sim = Sim.new()
	quiet(other)
	other.tick_min = 1.0
	other.from_dict(sim.to_dict())
	for d: int in 3:
		sensible_day(sim, 3, false)
	check(p.health < 97.0 and has(p, "starvation"), "harm after four days, health %s" % p.health)
	var q: Person = other.person(3)
	for d: int in 3:
		sensible_day(other, 3)
	check(q.health > 99.0 and not has(q, "starvation") and q.needs.hunger > 30.0, "one bad day passes")


func test_hunger_shows_first_in_energy() -> void:
	var sim: Sim = world(3)
	sim.person(3).needs.hunger = 5.0
	sim.person(5).needs.hunger = 90.0
	run(sim, 240.0)
	check(sim.person(3).needs.energy < sim.person(5).needs.energy - 5.0, "tires sooner")


func _busy_day(sim: Sim) -> void:
	needs(sim).call("harm", sim, sim.person(3), "cut", 45.0, "knife")
	needs(sim).call("harm", sim, sim.person(5), "food_poisoning", 45.0, "fish")
	sensible_day(sim, 3)
	cared_day(sim, 2, 1, PORRIDGE)


func test_the_same_at_any_tick() -> void:
	var a: Sim = world(9, 0.1)
	var b: Sim = world(9, 1.0)
	_busy_day(a)
	_busy_day(b)
	for id: int in a.people:
		var p: Person = a.person(id)
		var q: Person = b.person(id)
		close(p.health, q.health, 0.01, "%s health" % p.name)
		for need: String in p.needs:
			close(p.needs[need], q.needs[need], 0.01, "%s %s" % [p.name, need])
		same(p.conditions.map(func(c: Dictionary) -> String: return c.id), q.conditions.map(func(c: Dictionary) -> String: return c.id), "%s illnesses" % p.name)
		for n: int in mini(p.conditions.size(), q.conditions.size()):
			close(p.conditions[n].severity, q.conditions[n].severity, 0.01, "%s %s" % [p.name, p.conditions[n].id])


func test_odd_ticks_treat_everyone_alike() -> void:
	for tick: float in [0.1, 0.25, 0.35, 0.75, 1.0]:
		var sim: Sim = world(9, tick)
		for p: Person in sim.living():
			p.conditions.clear()
			p.needs.merge({"thirst": 90.0, "hunger": 90.0}, true)
		run(sim, 600.0)
		for p: Person in sim.living():
			close(p.needs.thirst, 30.0, 0.51, "tick %s, %s" % [tick, p.name])


func test_save_and_load_mid_illness() -> void:
	for tick: float in [0.1, 1.0]:
		var a: Sim = world(8, tick)
		needs(a).call("harm", a, a.person(5), "food_poisoning", 45.0, "fish")
		sensible_day(a, 3)
		feed(a, 3, MEAL.merged({"raw": {"chicken": 0.0}}, true))
		run(a, 33.3)
		var b: Sim = Sim.new()
		quiet(b)
		b.tick_min = tick
		b.from_dict(bytes_to_var(var_to_bytes(a.to_dict())))
		check(var_to_bytes(a.to_dict()) == var_to_bytes(b.to_dict()), "the same after loading")
		run(a, 1.5 * DAY)
		run(b, 1.5 * DAY)
		check(var_to_bytes(a.to_dict()) == var_to_bytes(b.to_dict()), "the same a day and a half later")


func test_it_is_cheap() -> void:
	for ill: bool in [false, true]:
		for tick: float in [0.1, 1.0]:
			var sim: Sim = world(1, tick)
			var n: SimSystem = needs(sim)
			sim.person(2).conditions.clear()
			if ill:
				for id: int in sim.people:
					n.call("harm", sim, sim.person(id), "cold", 40.0, "test")
			var each: Array[int] = []
			var total: int = 0
			for k: int in 600:
				sim.clock.t += tick
				var t: int = Time.get_ticks_usec()
				n.step(sim, tick)
				each.append(Time.get_ticks_usec() - t)
				total += each[-1]
			each.sort()
			print("    11 %s people, tick %s: mean %.1f us, 99 in 100 under %d us" % ["ill" if ill else "well", tick, total / 600.0, each[594]])
			check(total / 600.0 < 150.0, "mean %s us" % (total / 600.0))
