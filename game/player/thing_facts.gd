class_name ThingFacts extends RefCounted
## Small questions about things and places that prompts ask. Reads the simulation, changes nothing.


static func is_vessel(i: Item) -> bool:
	return i.def().get("vessel", false)


static func water_in(i: Item) -> float:
	return float((i.state.get("vessel", {}) as Dictionary).get("water", 0.0))


static func food(i: Item) -> Dictionary:
	return (World.sim.system(&"cooking") as Object).call("facts", World.sim, i)


static func goes_in_pot(i: Item) -> bool:
	return Ingredients.has(i.kind) and not is_vessel(i)


static func goes_on_stove(i: Item) -> bool:
	return i.kind in Ingredients.all.heated_vessels


## "drink", "eat" or "" for how this goes down.
static func mouth_verb(i: Item) -> String:
	var f: Dictionary = food(i)
	if f.is_empty():
		return "drink" if is_vessel(i) and water_in(i) > 5.0 else ""
	var pours: bool = is_vessel(i) or i.def().get("unit", "g") == "ml"  # an onion is nearly all water too
	if pours and float(f.water_ml) >= float(f.grams) * float(Data.dict("needs").thirst.liquid_from):
		return "drink"
	return "eat"


## The part of it that makes one helping.
static func helping(i: Item) -> float:
	var f: Dictionary = food(i)
	return 1.0 if f.is_empty() else clampf(float(Data.dict("play").serving_g) / maxf(float(f.grams), 1.0), 0.02, 1.0)


## The row of the shop's shelf for this thing, or {}.
static func on_sale(i: Item) -> Dictionary:
	if not i.owner.begins_with("shop:"):
		return {}
	for row: Dictionary in (World.sim.system(&"economy") as Object).call("stock", World.sim, i.owner):
		if row.item == i.id:
			return row
	return {}


## 1 open, 0 closed, -1 for a place that has no opening hours.
static func open_now(place: String) -> int:
	if place == "clinic":
		var c: Dictionary = Data.dict("illness").clinic
		return 1 if World.sim.clock.between(c.open, c.close) and (World.sim.system(&"economy") as Object).call("staffed", World.sim, "clinic") else 0
	if place in ["market", "tea_stall"]:
		return 1 if (World.sim.system(&"economy") as Object).call("is_open", World.sim, "shop:" + place) else 0
	return -1


## {name, wage} of the work this person has or could have here, or {}.
static func work_at(p: Person, place: String) -> Dictionary:
	var jobs: Dictionary = Data.dict("jobs")
	if p.job != "" and jobs[p.job].place == place:
		return {"name": jobs[p.job].name, "wage": float(jobs[p.job].wage_per_hour)}
	for row: Dictionary in (World.sim.system(&"economy") as Object).call("vacancies", World.sim, place):
		return {"name": row.name, "wage": float(row.wage_per_hour)}
	return {}


static func has_whole_egg(i: Item) -> bool:
	return lots(i).any(func(l: Dictionary) -> bool: return int(l.get("shell", 0)) == 1)


static func lots(i: Item) -> Array:
	return (i.state.get("vessel", {}) as Dictionary).get("items", [])


static func can_cut(i: Item) -> bool:
	return lots(i).any(func(l: Dictionary) -> bool: return (Ingredients.kinds[l.k] as Dictionary).has("cuts"))
