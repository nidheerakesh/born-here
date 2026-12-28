extends SimSystem
## STUB. Food and vessels. facts() and take_share() are the parts others use.


func verbs() -> Array[StringName]:
	return [&"cook", &"use"]


func apply(sim: Sim, actor: Person, verb: StringName, args: Dictionary) -> Dictionary:
	if verb == &"use":
		var f: Dictionary = sim.map.fixtures.get(args.object, {})
		if f.is_empty() or f.kind != "stove":
			return not_mine()
		if not sim.can_reach_fixture(actor, args.object):
			return fail("too_far")
		sim.fixture_state[args.object] = {"heat": clampi(int(args.get("set", 2)), 0, 3)}
		return done()
	var v: Item = sim.item(args.vessel)
	if v == null or not v.def().get("vessel", false):
		return fail("not_a_vessel")
	return done()


## What this food would do to someone who ate all of it. {} if it is not food.
func facts(_sim: Sim, i: Item) -> Dictionary:
	if i.def().get("vessel", false) or i.def().get("unit", "g") == "count":
		return {}
	return {"name": i.def().name, "grams": i.amount, "kcal": i.amount * 1.5, "water_ml": i.amount * 0.5, "taste": 50.0, "gentle": 60.0, "safe": 90.0, "spice": 0.0, "salt": 0.5, "temp_c": 28.0, "kinds": [i.kind]}


## Removes a share (0 to 1) of the food and returns the facts of what was removed.
func take_share(sim: Sim, i: Item, share: float) -> Dictionary:
	var f: Dictionary = facts(sim, i)
	if f.is_empty() or share <= 0.0:
		return {}
	for k: String in ["grams", "kcal", "water_ml"]:
		f[k] *= minf(share, 1.0)
	if share >= 1.0:
		sim.destroy_item(i, "eaten")
	else:
		i.amount *= 1.0 - share
	return f
