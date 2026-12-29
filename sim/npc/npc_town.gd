class_name NpcTown extends RefCounted
## What happens to the town as a whole, looked at every ten minutes: new people
## for empty homes, and the thoughts that come back at quiet moments.

static var _d: Dictionary = Data.dict("npc").newcomers


static func pass_time(n: NpcSystem, sim: Sim) -> void:
	for home: String in NpcHome.homes():
		if not NpcHome.members(sim, home).is_empty():
			n.empty.erase(home)
		elif not n.empty.has(home):
			n.empty[home] = sim.clock.t + sim.rng.randf_range(float(_d.after_days[0]), float(_d.after_days[1])) * Clock.per_day()
		elif sim.clock.t >= float(n.empty[home]) and sim.clock.between(9.0, 15.0):
			n.empty.erase(home)
			move_in(n, sim, home)
	for p: Person in sim.living():
		if n.minded(p):
			_recall(n, sim, p)


## Now and then something from the past comes back, sad or good.
static func _recall(n: NpcSystem, sim: Sim, p: Person) -> void:
	var r: Dictionary = Data.dict("npc").recall
	var m: Dictionary = n.mind(p)
	if not p.is_awake() or int(m.recalled) >= int(r.most_a_day) or sim.rng.randf() > 0.03:
		return
	var best: Dictionary = {}
	var most: float = float(r.least)
	for x: Dictionary in p.memories:
		if (int(x.from) == 0 or x.what == "died") and absf(NpcMemory.now(sim, x)) > most:
			most = absf(NpcMemory.now(sim, x))
			best = x
	if best.is_empty():
		return
	m.recalled = int(m.recalled) + 1
	sim.emit_event(&"remembered", p.id, {"what": best.what, "who": best.who, "feeling": NpcMemory.now(sim, best)})
	if best.what == "died" and most > 40.0:
		sim.submit(p.id, &"gesture", {"kind": "cry"})


# --- New neighbours ---

static func move_in(n: NpcSystem, sim: Sim, home: String) -> void:
	var room: int = NpcHome.beds(sim, home).size()
	var groups: Array = _d.groups
	var group: Array = groups[sim.rng.randi_range(0, groups.size() - 1)]
	var who: Array[Person] = []
	for part: int in mini(group.size(), room):
		who.append(_new_person(sim, home, group[part], part))
	for a: Person in who:
		for b: Person in who:
			if a != b:
				a.relations[b.id] = {"kind": group[who.find(b)], "warmth": sim.rng.randf_range(50.0, 80.0)}
	for a: Person in who:
		n.mind(a)
		var coins: int = sim.rng.randi_range(int(_d.money[0]), int(_d.money[1]))
		sim.pay(Sim.OUTSIDE, a.key(), coins, "moved in")
	_bring_things(sim, who[0], home)
	for a: Person in who:
		sim.emit_event(&"moved_in", a.id, {"home": home, "name": a.name})
		NpcMemory.add(sim, a, "moved_in", a.id, a.id, home)


static func _new_person(sim: Sim, home: String, kin: String, part: int) -> Person:
	var id: int = 1
	for old: int in sim.people:
		id = maxi(id, old + 1)
	var sex: String = {"wife": "f", "sister": "f", "husband": "m", "brother": "m"}.get(kin, ["f", "m"][sim.rng.randi_range(0, 1)])
	var traits: Dictionary = {}
	for t: String in ["kind", "social", "thrift", "late", "gossip", "temper", "playful"]:
		traits[t] = snappedf(sim.rng.randf(), 0.05)
	var likes: Array = _d.likes.duplicate()
	likes.remove_at(sim.rng.randi_range(0, likes.size() - 1))
	likes.remove_at(sim.rng.randi_range(0, likes.size() - 1))
	traits["likes"] = likes
	var goal: Array = _d.goals[sim.rng.randi_range(0, _d.goals.size() - 1)]
	traits["goal"] = {"for": goal[0], "coins": goal[1]}
	var full: Dictionary = Person.new().needs
	return sim.add_person({
		"id": id, "name": _new_name(sim, sex), "age": float(sim.rng.randi_range(int(_d.age[0]), int(_d.age[1]))), "sex": sex, "home": home, "job": "",
		"place": "street", "pos": Data.vec(_d.enter) + Vector3(0.0, 0.0, part * 0.9), "facing": 0.0, "needs": full, "health": 100.0, "traits": traits, "skills": {}, "relations": {},
		"is_player": false, "alive": true, "activity": {}, "running": false,
	})


static func _new_name(sim: Sim, sex: String) -> String:
	var used: Array = sim.people.values().map(func(p: Person) -> String: return p.name)
	var free: Array = _d.names[sex].filter(func(name: String) -> bool: return name not in used)
	if free.is_empty():
		return "%s the %s" % [_d.names[sex][sim.rng.randi_range(0, _d.names[sex].size() - 1)], ["Younger", "Tall", "Quiet", "Red"][sim.rng.randi_range(0, 3)]]
	return free[sim.rng.randi_range(0, free.size() - 1)]


## What the house lacks comes with them. What the last people left stays in use.
static func _bring_things(sim: Sim, p: Person, home: String) -> void:
	var shelf: Item = NpcHome.shelf(sim, home)
	if shelf == null:
		shelf = sim.make_item("shelf", 1.0, Sim.at_place(home, sim.map.fixtures[home + "/counter"].pos), p.key(), "brought")
	var have: Dictionary = NpcHome.stock(sim, p)
	for kind: String in _d.brings:
		var lack: float = float(_d.brings[kind]) - float(have.get(kind, 0.0))
		if lack <= 0.0:
			continue
		var one_each: bool = Data.dict("items")[kind].get("unit", "g") == "count"
		for part: int in (int(lack) if one_each else 1):
			sim.make_item(kind, 1.0 if one_each else lack, Sim.in_item(shelf), p.key(), "brought")
