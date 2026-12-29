class_name NeedsLab extends TestCase
## Shared by the tests of the body: a quiet town where nobody acts by himself,
## food with chosen facts, and a scripted day.

const FakeCooking: GDScript = preload("res://tests/needs/fake_cooking.gd")
const DAY: float = 1440.0
const PORRIDGE: Dictionary = {"name": "Rice porridge", "grams": 550.0, "kcal": 240.0, "water_ml": 480.0, "taste": 72.0, "gentle": 92.0, "safe": 100.0, "spice": 0.0, "salt": 0.8, "temp_c": 48.0, "kinds": ["rice"], "raw": {}}
const MEAL: Dictionary = {"name": "Rice and stew", "grams": 450.0, "kcal": 520.0, "water_ml": 250.0, "taste": 72.0, "gentle": 62.0, "safe": 100.0, "spice": 0.4, "salt": 1.0, "temp_c": 50.0, "kinds": ["rice", "onion"], "raw": {}}
const FIERY: Dictionary = {"name": "Fiery fried potato", "grams": 550.0, "kcal": 240.0, "water_ml": 480.0, "taste": 72.0, "gentle": 10.0, "safe": 100.0, "spice": 1.4, "salt": 1.0, "temp_c": 48.0, "kinds": ["potato"], "raw": {}}


func world(seed_value: int = 1, tick: float = 1.0, real_cooking: bool = false) -> Sim:
	var sim: Sim = Sim.new(seed_value)
	var cooking: SimSystem = sim.system(&"cooking")
	quiet(sim)
	if real_cooking:
		sim.systems[&"cooking"] = cooking
	sim.tick_min = tick
	sim._fill_start()
	needs(sim).setup(sim)
	return sim


func quiet(sim: Sim) -> void:
	sim.systems[&"cooking"] = FakeCooking.new()
	sim.systems[&"npc"] = SimSystem.new()
	sim.systems[&"economy"] = SimSystem.new()


func needs(sim: Sim) -> SimSystem:
	return sim.system(&"needs")


func empty_stomach(sim: Sim, id: int) -> void:
	needs(sim).call("inner", sim.person(id)).stomach_g = 0.0


## Keeps only these people, so long runs are quick and nobody else interferes.
func only(sim: Sim, ids: Array[int]) -> void:
	for id: int in sim.people.keys():
		if id not in ids:
			sim.people.erase(id)


func put_at(sim: Sim, id: int, fixture: String) -> void:
	var p: Person = sim.person(id)
	p.pos = sim.map.fixtures[fixture].pos
	p.place = sim.map.fixtures[fixture].place


func dish(sim: Sim, id: int, f: Dictionary, changes: Dictionary = {}) -> int:
	var made: Dictionary = f.merged(changes, true)
	return sim.system(&"cooking").call("serve", sim, sim.person(id), made)


func feed(sim: Sim, id: int, f: Dictionary, by: int = 0) -> Dictionary:
	var from: int = by if by > 0 else id
	return sim.submit(from, &"eat", {"item": dish(sim, from, f), "eater": id})


func has(p: Person, id: String) -> bool:
	return severity(p, id) > 0.0


func severity(p: Person, id: String) -> float:
	for c: Dictionary in p.conditions:
		if c.id == id:
			return c.severity
	return 0.0


## One scripted day from 6:30 to 6:30: three meals, water, a wash and a night's sleep.
## `each_hour` is called after every hour.
func sensible_day(sim: Sim, id: int, meals: bool = true, each_hour: Callable = Callable()) -> void:
	var p: Person = sim.person(id)
	var tap: String = p.home + "/tap"
	var bed: String = "%s/bed_%d" % [p.home, 1]
	for h: int in 24:
		if h in [0, 1, 4, 6, 8, 11, 13]:
			sim.submit(id, &"sleep", {"wake": true})  # an ill person still gets up for these
		if p.is_awake():
			put_at(sim, id, tap)
			if h == 0:
				sim.submit(id, &"use", {"object": tap})
			if meals and h in [1, 6, 13]:
				feed(sim, id, MEAL)
			if h in [0, 4, 8, 11, 14]:
				sim.submit(id, &"drink", {"object": tap})
			if h >= 15 or not p.conditions.is_empty() and h in [2, 9]:
				put_at(sim, id, bed)
				sim.submit(id, &"sleep", {"object": bed})
		run(sim, 60.0)
		if each_hour.is_valid():
			each_hour.call()


## A day in bed for `ill` with `carer` bringing three meals and water. The carer
## stands for someone who also looks after himself.
func cared_day(sim: Sim, ill: int, carer: int, f: Dictionary, bed: String = "home/bed_1", each_hour: Callable = Callable()) -> void:
	var p: Person = sim.person(ill)
	put_at(sim, ill, bed)
	put_at(sim, carer, bed)
	sim.person(carer).needs.merge({"hunger": 90.0, "thirst": 100.0, "energy": 100.0, "hygiene": 90.0}, true)
	for h: int in 24:
		if p.alive and h in [1, 6, 12]:
			feed(sim, ill, f, carer)
		if p.alive and h in [1, 4, 8, 12]:
			bring_water(sim, ill, carer)
		if p.alive and p.is_awake() and h not in [1, 6, 12]:
			sim.submit(ill, &"sleep", {"object": bed})
		run(sim, 60.0)
		if each_hour.is_valid():
			each_hour.call()


func bring_water(sim: Sim, ill: int, carer: int) -> void:
	var cup: int = dish(sim, carer, {"name": "Water", "grams": 400.0, "kcal": 0.0, "water_ml": 400.0, "taste": 50.0, "gentle": 60.0, "safe": 100.0, "spice": 0.0, "salt": 0.0, "temp_c": 28.0, "kinds": [], "raw": {}})
	sim.submit(carer, &"drink", {"item": cup, "drinker": ill, "ml": 400.0})
