extends RefCounted
## Shared by the economy tests: a town where only the economy and walking run,
## so a test does not depend on what other systems do.


static func town(seed_value: int = 1) -> Sim:
	var sim: Sim = Sim.new_game(seed_value)
	quiet(sim)
	sim.tick_min = 1.0
	return sim


static func quiet(sim: Sim) -> void:
	for n: StringName in [&"npc", &"needs", &"cooking"]:
		sim.systems.erase(n)


static func copy(a: Sim) -> Sim:
	var b: Sim = Sim.new()
	b.from_dict(bytes_to_var(var_to_bytes(a.to_dict())))
	quiet(b)
	b.tick_min = a.tick_min
	return b


static func stand(sim: Sim, id: int, pos: Vector3) -> Person:
	var p: Person = sim.person(id)
	p.pos = pos
	p.place = sim.map.place_at(pos)
	p.path.clear()
	return p


static func to_hour(sim: Sim, hour: float) -> void:
	var gap: float = hour * 60.0 - sim.clock.minute_of_day()
	sim.step(gap if gap >= 0.0 else gap + Clock.per_day())


## Puts someone at their workplace and starts them working.
static func at_work(sim: Sim, id: int) -> Dictionary:
	stand(sim, id, sim.map.centre(Data.dict("jobs")[sim.person(id).job].place))
	return sim.submit(id, &"work", {})


## Everyone with a job does a full day of it, without walking there.
static func work_day(sim: Sim, but_not: Array = []) -> void:
	for hour: int in 24:
		for p: Person in sim.living():
			if p.job != "" and p.job not in but_not and p.id not in but_not and p.activity.is_empty():
				at_work(sim, p.id)
		sim.step(60.0)


static func find(sim: Sim, kind: String, owner: String) -> Item:
	for i: Item in sim.items.values():
		if i.kind == kind and i.owner == owner and i.where.in == "item":
			return i
	return null


static func give_new(sim: Sim, id: int, kind: String, amount: float, slot: String = "bag") -> Item:
	var p: Person = sim.person(id)
	return sim.make_item(kind, amount, Sim.in_bag(p) if slot == "bag" else Sim.in_hands(p), p.key(), "test")


static func amounts(sim: Sim) -> Dictionary:
	var out: Dictionary = {}
	for i: Item in sim.items.values():
		out[i.kind] = float(out.get(i.kind, 0.0)) + i.amount
	return out


## Keeps every event of these types.
static func listen(sim: Sim, types: Array) -> Array[Dictionary]:
	var heard: Array[Dictionary] = []
	sim.event.connect(func(e: Dictionary) -> void:
		if String(e.type) in types:
			heard.append(e))
	return heard


static func money_total(sim: Sim) -> int:
	var sum: int = 0
	for k: String in sim.accounts:
		sum += sim.balance(k)
	return sum
