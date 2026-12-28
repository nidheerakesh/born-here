extends SimSystem
## A cooking system whose food facts are chosen by the test. An egg item stands
## for "a dish", since the needs system only looks at the facts.

var foods: Dictionary = {}


func serve(sim: Sim, p: Person, facts_of: Dictionary) -> int:
	var i: Item = sim.make_item("egg", 1.0, Sim.in_hands(p), p.key())
	foods[i.id] = facts_of.duplicate(true)
	return i.id


func facts(_sim: Sim, i: Item) -> Dictionary:
	return foods.get(i.id, {}).duplicate(true)


func take_share(sim: Sim, i: Item, share: float) -> Dictionary:
	var f: Dictionary = facts(sim, i)
	if f.is_empty() or share <= 0.0:
		return {}
	for k: String in ["grams", "kcal", "water_ml"]:
		f[k] *= minf(share, 1.0)
		foods[i.id][k] -= f[k]
	if share >= 1.0:
		foods.erase(i.id)
		sim.destroy_item(i, "eaten")
	return f


func to_dict() -> Dictionary:
	return {"foods": foods.duplicate(true)}


func from_dict(d: Dictionary) -> void:
	foods = (d.foods as Dictionary).duplicate(true)
