extends SimSystem
## STUB. The body: needs fall, food and sleep raise them.


func verbs() -> Array[StringName]:
	return [&"eat", &"drink", &"sleep", &"visit_clinic"]


func apply(sim: Sim, actor: Person, verb: StringName, args: Dictionary) -> Dictionary:
	match verb:
		&"eat":
			var i: Item = sim.item(args.item)
			if i == null:
				return fail("no_such_item")
			if not sim.can_reach(actor, i):
				return fail("too_far")
			var f: Dictionary = sim.system(&"cooking").call("take_share", sim, i, args.get("share", 1.0))
			if f.is_empty():
				return fail("not_food")
			var eater: Person = sim.person(args.get("eater", actor.id))
			_add(eater, "hunger", f.kcal / 20.0)
			sim.emit_event(&"ate", eater.id, {"food": f.name, "fed_by": actor.id})
		&"drink":
			_add(actor, "thirst", 30.0)
		&"sleep":
			actor.activity = {} if args.get("wake", false) else {"verb": "sleep", "since": sim.clock.t}
			actor.path.clear()
		&"visit_clinic":
			if actor.place != "clinic":
				return fail("not_here")
	return done()


func step(sim: Sim, game_min: float) -> void:
	var n: Dictionary = Data.dict("needs")
	var h: float = game_min / 60.0
	for p: Person in sim.living():
		var asleep: bool = p.activity.get("verb", "") == "sleep"
		_add(p, "hunger", -float(n.hunger_per_hour) * h)
		_add(p, "thirst", -float(n.thirst_per_hour) * h)
		_add(p, "energy", float(n.sleep_energy_per_hour if asleep else -n.energy_per_hour) * h)
		if asleep and p.needs.energy >= 100.0:
			p.activity = {}


func _add(p: Person, need: String, by: float) -> void:
	p.needs[need] = clampf(p.needs[need] + by, 0.0, 100.0)
