extends RefCounted
## What food and drink do once swallowed. It depends only on the food's facts and
## on how much of it there was, never on the number of bites.

const Body: GDScript = preload("res://sim/needs/body.gd")
const Illness: GDScript = preload("res://sim/needs/illness.gd")

static var _n: Dictionary = Data.dict("needs")
static var _ill: Dictionary = Data.dict("illness")


# --- Facts ---

static func facts(sim: Sim, i: Item) -> Dictionary:
	return clean(sim.system(&"cooking").call("facts", sim, i))


## Every number present, finite and in range, so nothing after this has to ask.
static func clean(f: Dictionary) -> Dictionary:
	if f.is_empty():
		return {}
	var out: Dictionary = f.duplicate(true)
	out.name = str(f.get("name", ""))
	for k: String in _n.facts:
		var row: Array = _n.facts[k]  # [usual, least, most]
		var v: float = float(f.get(k, row[0]))
		out[k] = clampf(v, float(row[1]), float(row[2])) if is_finite(v) else float(row[0])
	out.raw = {}
	for k: String in f.get("raw", {}):
		var v: float = float(f.raw[k])
		out.raw[k] = clampf(v, 0.0, 1.0) if is_finite(v) else 0.0
	return out


static func tap_water(ml: float) -> Dictionary:
	return clean({"name": "Water", "grams": ml, "water_ml": ml, "kinds": []})


# --- Effects ---

static func take_in(sim: Sim, p: Person, s: Dictionary, f: Dictionary) -> void:
	var g: Dictionary = _n.gentle
	var t: Dictionary = _n.thirst
	var meal: float = f.kcal / float(g.meal_kcal)
	s.stomach_g = float(s.stomach_g) + f.grams
	# A sick stomach keeps down less of harsh food, and is hurt or soothed by it.
	var kept: float = 1.0
	for c: Dictionary in p.conditions:
		var upset: float = float(_ill.conditions[c.id].stomach)
		if upset > 0.0 and meal > 0.0:
			kept = minf(kept, 1.0 - float(g.lost_at_most) * minf(upset / float(g.very_upset), 1.0) * (1.0 - f.gentle / 100.0))
			c.severity = clampf(float(c.severity) + upset * meal * (1.0 - f.gentle / float(g.neutral)), float(_ill.trace), 100.0)
	Body.add(p, "hunger", f.kcal * kept / float(_n.hunger.kcal_per_point))
	Body.add(p, "thirst", f.water_ml / float(t.ml_per_point))
	s.water = minf(float(s.water) + f.water_ml * float(t.store_per_ml), 100.0)
	Body.add(p, "thirst", -maxf(f.salt - float(t.salt_over), 0.0) / 100.0 * f.grams * float(t.salt_cost_per_g))
	if meal > 0.0:
		s.gentle = lerpf(f.gentle, float(s.gentle), pow(1.0 - float(g.meal_weight), meal))
		Body.add(p, "mood", (f.taste - float(_n.mood.taste_even)) * float(_n.mood.taste) * meal)
	_poison(sim, p, s, f)
	_scald(sim, p, s, f)


## Food that was not safe is felt hours later, once, however many bites it took.
static func _poison(sim: Sim, p: Person, s: Dictionary, f: Dictionary) -> void:
	if sim.rng.randf() >= poison_chance(p, f):
		return
	if s.coming.any(func(c: Dictionary) -> bool: return c.id == "food_poisoning"):
		return
	var d: Dictionary = _ill.bad_food
	s.coming.append({"id": "food_poisoning", "severity": sim.rng.randf_range(d.severity[0], d.severity[1]), "why": f.name, "at": sim.clock.t + sim.rng.randf_range(d.hours[0], d.hours[1]) * 60.0})


## The chance from this much of it.
static func poison_chance(p: Person, f: Dictionary) -> float:
	var d: Dictionary = _ill.bad_food
	var plate: float = float(d.unsafe) * pow(1.0 - f.safe / 100.0, float(d.unsafe_curve))
	for k: String in f.raw:
		# Done is done: only what is short of it counts.
		var short: float = clampf(1.0 - f.raw[k] / float(d.done_at), 0.0, 1.0)
		plate = maxf(plate, float(d.raw.get(k, 0.0)) * short)
	if f.kcal > 0.0:
		plate += float(d.always)
		if float(p.needs.hygiene) < float(d.dirty_below):
			plate += float(d.dirty)
	return _for_amount(plate, f.grams, d.plate_g)


static func _scald(sim: Sim, p: Person, s: Dictionary, f: Dictionary) -> void:
	var d: Dictionary = _ill.hot_food
	var over: float = f.temp_c - float(d.over_c)
	if over <= 0.0 or sim.clock.t < float(s.scald_until):
		return
	if sim.rng.randf() < _for_amount(over * float(d.chance_per_c), f.grams, d.plate_g):
		s.scald_until = sim.clock.t + float(d.once_in_min)
		Illness.harm(sim, p, s, "burn", float(d.severity) + over * float(d.severity_per_c), "hot food", sim.clock.t)


## Turns the chance from a full plate into the chance from this many grams, so
## that ten small bites add up to exactly the same as one big one.
static func _for_amount(plate: float, grams: float, plate_g: float) -> float:
	return 1.0 - pow(1.0 - clampf(plate, 0.0, 0.99), grams / plate_g)
