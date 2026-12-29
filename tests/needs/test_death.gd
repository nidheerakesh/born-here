extends NeedsLab
## Nobody dies without at least twelve hours of signs that anyone could see.

const WAYS: Array[String] = ["nothing", "water", "food", "dirty", "worked"]


## Lives a neglected life and checks the ending. Watches the signs from outside
## every ten minutes, not trusting `seen_since`.
func neglect(seed_value: int, id: int, ill: String, severe: float, way: String) -> Dictionary:
	var sim: Sim = world(seed_value)
	only(sim, [id])
	var p: Person = sim.person(id)
	p.conditions.clear()
	var out: Dictionary = {"died": false, "cause": "", "faints": 0, "warned": 0.0, "days": 0.0}
	var shown: Dictionary = {}
	sim.event.connect(func(e: Dictionary) -> void:
		if e.type == &"fainted":
			out.faints += 1
		if e.type == &"died":
			out.died = true
			out.cause = e.data.cause
			out.days = (e.t - 390.0) / DAY
			out.warned = (e.t - float(shown.get(e.data.cause, e.t))) / 60.0)
	if ill != "":
		needs(sim).call("harm", sim, p, ill, severe, "test")
	for n: int in 144 * 12:
		if not p.alive:
			break
		if n % 24 == 0:
			if way != "nothing":
				p.needs.thirst = 80.0
			if way == "food" or way == "worked":
				p.needs.hunger = 60.0
			if way == "dirty":
				p.needs.merge({"hunger": 35.0, "hygiene": 0.0}, true)
			if way == "worked":
				p.needs.energy = minf(p.needs.energy, 12.0)
		run(sim, 10.0)
		var now: Dictionary = {}
		for c: Dictionary in p.conditions:
			if not (c.signs as Array).is_empty():
				now[c.id] = shown.get(c.id, sim.clock.t)
		if p.alive:
			shown.clear()
			shown.merge(now)
	if out.died:
		check(not p.alive and p.health == 0.0 and p.path.is_empty() and p.activity.is_empty(), "is really dead")
	return out


func _many(ids: Array[int], ills: Array[String]) -> void:
	var lives: int = 0
	var deaths: Dictionary = {}
	var least: float = INF
	for id: int in ids:
		for ill: String in ills:
			for way: String in WAYS:
				for severe: float in [30.0, 100.0]:
					lives += 1
					var l: Dictionary = neglect(lives, id, ill, severe, way)
					if not l.died:
						continue
					deaths[l.cause] = int(deaths.get(l.cause, 0)) + 1
					least = minf(least, l.warned)
					var what: String = "%s %d, %s, person %d" % [ill, severe, way, id]
					check(l.warned >= 11.8, "%s: only %.1f hours of signs" % [what, l.warned])
					check(l.faints > 0, "%s: never fainted" % what)
	print("    %d neglected lives, deaths by cause %s, shortest warning %.1f hours" % [lives, deaths, least])
	check(not deaths.is_empty(), "some of them die")


func test_no_death_without_warning_adults() -> void:
	_many([5], ["", "cold", "fever", "food_poisoning", "exhaustion", "burn", "cut"])


func test_no_death_without_warning_elders() -> void:
	_many([8], ["", "cold", "fever", "food_poisoning", "exhaustion", "burn", "cut"])


func test_everything_at_once_still_warns() -> void:
	for seed_value: int in 10:
		var sim: Sim = world(seed_value)
		only(sim, [8])
		var p: Person = sim.person(8)
		var died: Array[float] = []
		sim.event.connect(func(e: Dictionary) -> void:
			if e.type == &"died":
				died.append(e.t - 390.0))
		for ill: String in ["cold", "fever", "food_poisoning", "exhaustion", "burn", "cut"]:
			needs(sim).call("harm", sim, p, ill, 100.0, "test")
		p.health = 1.0
		run(sim, 3.0 * DAY)
		check(died.size() == 1 and died[0] >= 720.0, "seed %d: %s minutes" % [seed_value, died])


func test_the_dead_put_things_down() -> void:
	var sim: Sim = world()
	only(sim, [8])
	var p: Person = sim.person(8)
	var bag: Item = sim.make_item("rice", 200.0, Sim.in_bag(p), p.key())
	needs(sim).call("harm", sim, p, "fever", 100.0, "test")
	run(sim, 5.0 * DAY)
	check(not p.alive, "died")
	same([bag.where.in, bag.where.place], ["place", "house_3"], "the rice lies where she fell")
	same(sim.submit(8, &"sleep", {}).why, "dead", "the dead do nothing")
