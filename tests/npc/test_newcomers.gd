extends TestCase
## A home does not stay empty for ever.

var sim: Sim
var n: NpcSystem


func _empty_house(seed_value: int) -> Array[Dictionary]:
	sim = Sim.new_game(seed_value)
	sim.tick_min = 1.0
	n = NpcKit.npc(sim)
	n.drive(1, true)
	for id: int in [8, 9]:
		sim.person(id).alive = false
		sim.emit_event(&"died", id, {"cause": "fever"})
	return NpcKit.listen(sim, ["moved_in"])


func _sum() -> int:
	var sum: int = 0
	for k: String in sim.accounts:
		sum += int(sim.accounts[k])
	return sum


func test_new_people_come_and_live_like_the_others() -> void:
	var came: Array[Dictionary] = _empty_house(3)
	var money: int = _sum()
	var range_days: Array = Data.dict("npc").newcomers.after_days
	sim.step((float(range_days[0]) - 0.1) * Clock.per_day())
	same(came.size(), 0, "not at once")
	sim.step((float(range_days[1]) - float(range_days[0]) + 1.2) * Clock.per_day())
	check(came.size() >= 1, "somebody moved in")
	same(_sum(), money, "every coin came from somewhere")
	var ids: Array = came.map(func(e: Dictionary) -> int: return e.actor)
	var names: Dictionary = {}
	for p: Person in sim.people.values():
		check(not names.has(p.name), "a name of their own: " + p.name)
		names[p.name] = true
	for id: int in ids:
		var p: Person = sim.person(id)
		same(p.home, "house_3", "in the empty house")
		check(id > 11, "nobody comes back from the dead")
		check(p.age >= 22.0 and p.traits.has("kind") and p.traits.has("goal"), "a person with ways of their own")
	sim.step(5.0 * Clock.per_day())
	for id: int in ids:
		var p: Person = sim.person(id)
		check(p.alive and p.health > 70.0, "%s is well after five days: %.0f" % [p.name, p.health])
		check(p.relations.size() > 2, "%s has met the town: %d" % [p.name, p.relations.size()])
		check(float(p.needs.hunger) > 5.0, "and eats")
	check(ids.any(func(id: int) -> bool: return sim.person(id).job != ""), "one of them found work, for there was a job free")
	var knows: int = 0
	for p: Person in sim.living():
		knows += 1 if p.memories.any(func(m: Dictionary) -> bool: return m.what == "moved_in" and int(m.who) in ids and p.id not in ids) else 0
	check(knows >= 1, "word of them went round")


func test_the_same_town_gets_the_same_people() -> void:
	var a: Array = []
	for go: int in 2:
		_empty_house(11)
		sim.step(200.0)
		for home: String in ["house_3", "house_3", "house_3"]:
			NpcTown.move_in(n, sim, home)
		a.append(sim.people.values().map(func(p: Person) -> Array: return [p.name, p.age, p.money, p.traits]))
	same(a[0], a[1], "same seed, same newcomers")
	check(a[0].size() > 13, "and they came")
	var traits: Dictionary = {}
	for row: Array in a[0].slice(11):
		traits[row[3]] = true
	same(traits.size(), a[0].size() - 11, "no two alike")
