extends NeedsLab
## Working people with long and short nights, and what work and running cost.


## A worker's 30 days: up after `hours` in bed from 22:00, three meals, water and a wash.
func working(seed_value: int, hours: int, from: int, to: int, id: int = 3) -> Dictionary:
	var sim: Sim = world(seed_value)
	only(sim, [id])
	var p: Person = sim.person(id)
	var out: Dictionary = {"low": 100.0, "faints": 0, "mood": 0.0, "energy": 0.0, "ill_hours": 0, "alive": true}
	sim.event.connect(func(e: Dictionary) -> void:
		if e.type == &"fainted":
			out.faints += 1)
	var bed_h: int = 22
	var up: int = (bed_h + hours) % 24
	for n: int in 30 * 24:
		var h: int = int(sim.clock.hour() + 0.01)
		put_at(sim, id, p.home + "/tap")
		if h == up:
			sim.submit(id, &"sleep", {"wake": true})
			sim.submit(id, &"use", {"object": p.home + "/tap"})
		if h in [up, 13, 19]:
			feed(sim, id, MEAL)
		if h in [up, 11, 14, 17, 21]:
			sim.submit(id, &"drink", {"object": p.home + "/tap"})
		if h == bed_h:
			put_at(sim, id, p.home + "/bed_1")
			sim.submit(id, &"sleep", {"object": p.home + "/bed_1"})
		if p.is_awake():
			p.activity = {"verb": "work", "since": sim.clock.t} if h >= from and h < to else {}
		run(sim, 60.0)
		out.low = minf(out.low, p.health)
		out.mood += p.needs.mood / 720.0
		out.energy += p.needs.energy / 720.0
		out.ill_hours += 0 if p.conditions.is_empty() else 1
		out.alive = p.alive
	return out


func test_eight_hours_of_work_and_sleep_is_a_healthy_life() -> void:
	for id: int in [3, 6]:
		for seed_value: int in 4:
			for shift: Array in [[7, 15], [9, 17]]:
				var l: Dictionary = working(seed_value + 1, 8, shift[0], shift[1], id)
				check(l.low > 80.0 and l.faints == 0, "seed %d, person %d: %s" % [seed_value, id, l])
				if seed_value == 0 and id == 3:
					print("    8 h sleep, 8 h work from %d: %s" % [shift[0], l])


func test_short_nights_wear_people_down_but_do_not_kill() -> void:
	var good: Dictionary = working(1, 8, 9, 17)
	for hours: int in [7, 6, 5]:
		for seed_value: int in 3:
			var l: Dictionary = working(seed_value + 1, hours, 8, 18 if hours == 6 else 16)
			if seed_value == 0:
				print("    %d h sleep and work: %s" % [hours, l])
			check(l.alive and l.low > 25.0, "%d h, seed %d lives: %s" % [hours, seed_value, l])
			check(l.energy < good.energy - 5.0, "%d h, seed %d is tireder: %s" % [hours, seed_value, l])
			if hours <= 6:
				check(l.mood < good.mood - 4.0 and l.ill_hours > good.ill_hours + 48, "%d h, seed %d is worse off: %s" % [hours, seed_value, l])


func test_work_and_running_cost_more_than_standing() -> void:
	var sim: Sim = world()
	only(sim, [3, 5, 7])
	for id: int in [3, 5, 7]:
		sim.person(id).needs.merge({"hunger": 90.0, "thirst": 90.0, "energy": 90.0}, true)
	sim.person(5).activity = {"verb": "work", "since": sim.clock.t}
	for n: int in 24:
		sim.person(7).running = true
		sim.person(7).path = [Vector3(1000, 0, 0)] as Array[Vector3]
		run(sim, 5.0)
	for need: String in ["hunger", "thirst", "energy"]:
		var still: float = sim.person(3).needs[need]
		var work: float = sim.person(5).needs[need]
		var fast: float = sim.person(7).needs[need]
		check(still > work + 0.5 and work > fast + 1.0, "%s: %s, %s, %s" % [need, still, work, fast])


func test_exhaustion_alone_never_kills() -> void:
	var sim: Sim = world(2)
	only(sim, [3])
	var p: Person = sim.person(3)
	for h: int in 30 * 24:
		p.needs.merge({"hunger": 80.0, "thirst": 80.0, "energy": minf(p.needs.energy, 10.0), "hygiene": 80.0}, true)
		if h % 24 == 0:
			for c: Dictionary in p.conditions.duplicate():
				if c.id != "exhaustion":
					p.conditions.erase(c)
		run(sim, 60.0)
	check(severity(p, "exhaustion") > 60.0, "worn out, %s" % severity(p, "exhaustion"))
	check(p.alive and p.health > 25.0 and p.health < 80.0, "weak but alive, %s" % p.health)
