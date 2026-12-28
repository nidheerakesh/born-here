extends RefCounted
## Eating and drinking, alone or fed by someone. What food does depends only on
## its facts.

const Body: GDScript = preload("res://sim/needs/body.gd")
const Rest: GDScript = preload("res://sim/needs/rest.gd")

static var _n: Dictionary = Data.dict("needs")
static var _ill: Dictionary = Data.dict("illness")


# --- Verbs ---

static func eat(sim: Sim, needs: SimSystem, actor: Person, args: Dictionary) -> Dictionary:
	var share: float = minf(float(args.get("share", 1.0)), 1.0)
	if share <= 0.0:
		return SimSystem.fail("bad_args")
	var i: Item = sim.item(args.item)
	if i == null:
		return SimSystem.fail("no_such_item")
	if not sim.can_reach(actor, i):
		return SimSystem.fail("too_far")
	var f: Dictionary = _facts(sim, i)
	if f.is_empty():
		return SimSystem.fail("not_food")
	var eater: Person = sim.person(args.get("eater", actor.id))
	var bad: String = _cannot_feed(sim, actor, eater)
	if bad != "":
		return SimSystem.fail(bad)
	var h: Dictionary = _n.hunger
	if float(eater.needs.hunger) >= float(h.full_at):
		return SimSystem.fail("full")
	if eater != actor and _refuses_food(actor, eater, f):
		return SimSystem.fail("refused")
	# Nobody eats more than fits. The rest stays where it is.
	var room: float = (float(h.eat_to) - float(eater.needs.hunger)) * float(h.kcal_per_point)
	if float(f.kcal) > 0.0:
		share = minf(share, room / float(f.kcal))
	_note_theft(sim, actor, i)
	f = sim.system(&"cooking").call("take_share", sim, i, share)
	_rouse(sim, eater)
	_take_in(sim, eater, needs.call("inner", eater), f)
	sim.emit_event(&"ate", eater.id, _event(f, actor))
	return SimSystem.done({"share": share, "facts": f})


static func drink(sim: Sim, needs: SimSystem, actor: Person, args: Dictionary) -> Dictionary:
	var t: Dictionary = _n.thirst
	var ml: float = minf(float(args.get("ml", t.drink_ml)), float(t.most_ml))
	if ml <= 0.0 or args.has("item") == args.has("object"):
		return SimSystem.fail("bad_args")
	var i: Item = null
	var f: Dictionary = {}
	if args.has("object"):
		if sim.map.fixtures.get(String(args.object), {}).get("kind", "") != "tap":
			return SimSystem.fail("nothing_there")
		if not sim.can_reach_fixture(actor, args.object):
			return SimSystem.fail("too_far")
	else:
		i = sim.item(args.item)
		if i == null:
			return SimSystem.fail("nothing_there")
		if not sim.can_reach(actor, i):
			return SimSystem.fail("too_far")
		f = _facts(sim, i)
		if float(f.get("water_ml", 0.0)) <= 0.0:
			return SimSystem.fail("nothing_there")
	var who: Person = sim.person(args.get("drinker", actor.id))
	var bad: String = _cannot_feed(sim, actor, who)
	if bad != "":
		return SimSystem.fail(bad)
	if who != actor and _refuses_drink(actor, who):
		return SimSystem.fail("refused")
	# Nobody drinks more than fits, though a sip always does.
	ml = minf(ml, maxf((100.0 - float(who.needs.thirst)) * float(t.ml_per_point), float(t.sip_ml)))
	if i != null:
		_note_theft(sim, actor, i)
		f = sim.system(&"cooking").call("take_share", sim, i, minf(ml / float(f.water_ml), 1.0))
	else:
		f = {"name": "Water", "grams": ml, "kcal": 0.0, "water_ml": ml}
	_rouse(sim, who)
	_take_in(sim, who, needs.call("inner", who), f)
	sim.emit_event(&"drank", who.id, _event(f, actor))
	return SimSystem.done({"ml": float(f.water_ml), "facts": f})


# --- Who will take it ---

static func _cannot_feed(sim: Sim, actor: Person, eater: Person) -> String:
	if eater == null:
		return "no_such_person"
	if eater == actor:
		return ""
	if not eater.alive:
		return "dead"
	if eater.place != actor.place or not sim.near(actor, eater.pos, float(Data.dict("body").reach_m)):
		return "too_far"
	return "cannot" if eater.activity.get("verb", "") == "faint" else ""


static func _too_weak_to_refuse(p: Person) -> bool:
	var d: Dictionary = _n.feeding
	return p.health < float(d.weak_health) or p.conditions.any(func(c: Dictionary) -> bool: return c.severity >= float(d.weak_severity))


static func _refuses_food(actor: Person, eater: Person, f: Dictionary) -> bool:
	var d: Dictionary = _n.feeding
	var hunger: float = eater.needs.hunger
	if _too_weak_to_refuse(eater) or hunger < float(d.starving):
		return false
	var warmth: float = _warmth(eater, actor)
	if warmth < float(d.dislike_warmth) or float(f.get("taste", 50.0)) < float(d.vile_taste):
		return true
	return hunger >= float(d.fond_hungry if warmth >= float(d.fond_warmth) else d.hungry)


static func _refuses_drink(actor: Person, who: Person) -> bool:
	var d: Dictionary = _n.feeding
	if _too_weak_to_refuse(who):
		return false
	var warmth: float = _warmth(who, actor)
	if warmth < float(d.dislike_warmth):
		return float(who.needs.thirst) >= float(d.starving)
	return float(who.needs.thirst) >= float(d.fond_hungry if warmth >= float(d.fond_warmth) else d.thirsty)


static func _warmth(of: Person, to: Person) -> float:
	var tie: Dictionary = of.relations.get(to.id, {})
	return float(tie.get("warmth", 0.0))


# --- What it does ---

static func _take_in(sim: Sim, p: Person, s: Dictionary, f: Dictionary) -> void:
	var n: Dictionary = _n
	var kcal: float = float(f.get("kcal", 0.0))
	var gentle: float = float(f.get("gentle", n.gentle.rest_at))
	var meal: float = minf(kcal / float(n.gentle.meal_kcal), 1.0)
	# A sick stomach keeps down less of harsh food, and is hurt or soothed by it.
	var g: Dictionary = n.gentle
	var kept: float = 1.0
	for c: Dictionary in p.conditions:
		var upset: float = float(_ill.conditions[c.id].stomach)
		if upset > 0.0 and meal > 0.0:
			kept = minf(kept, 1.0 - float(g.lost_at_most) * minf(upset / float(g.very_upset), 1.0) * (1.0 - gentle / 100.0))
			c.severity = clampf(float(c.severity) + upset * meal * (1.0 - gentle / 50.0), 1.0, 100.0)
	Body.add(p, "hunger", kcal * kept / float(n.hunger.kcal_per_point))
	Body.add(p, "thirst", float(f.get("water_ml", 0.0)) / float(n.thirst.ml_per_point))
	if float(f.get("salt", 0.0)) > float(n.thirst.salt_over):
		Body.add(p, "thirst", -(float(f.salt) - float(n.thirst.salt_over)) * float(n.thirst.salt_cost) * meal)
	s.gentle = lerpf(float(s.gentle), gentle, meal * float(g.meal_weight))
	if meal > 0.0:
		Body.add(p, "mood", (float(f.get("taste", 50.0)) - float(n.mood.taste_even)) * float(n.mood.taste) * meal)
	_poison(sim, p, s, f)
	_scald(sim, p, s, f)


## Food that was not safe is felt hours later.
static func _poison(sim: Sim, p: Person, s: Dictionary, f: Dictionary) -> void:
	if not f.has("safe"):
		return  # tap water
	var d: Dictionary = _ill.bad_food
	if sim.rng.randf() >= poison_chance(p, f):
		return
	var h: Array = d.hours
	var v: Array = d.severity
	s.coming.append({"id": "food_poisoning", "severity": sim.rng.randf_range(v[0], v[1]), "why": str(f.get("name", "food")), "at": sim.clock.t + sim.rng.randf_range(h[0], h[1]) * 60.0})


static func poison_chance(p: Person, f: Dictionary) -> float:
	var d: Dictionary = _ill.bad_food
	var chance: float = float(d.unsafe) * pow(1.0 - clampf(float(f.safe) / 100.0, 0.0, 1.0), float(d.unsafe_curve))
	var raw: Dictionary = f.get("raw", {})
	for k: String in raw:
		# Done is done: only what is short of it counts.
		var short: float = clampf(1.0 - float(raw[k]) / float(d.done_at), 0.0, 1.0)
		chance = maxf(chance, float(d.raw.get(k, 0.0)) * short)
	chance += float(d.always)
	if float(p.needs.hygiene) < float(d.dirty_below):
		chance += float(d.dirty)
	return chance * clampf(float(f.grams) / float(d.dose_g), float(d.least_dose), 1.0)


static func _scald(sim: Sim, p: Person, s: Dictionary, f: Dictionary) -> void:
	var d: Dictionary = _ill.hot_food
	var over: float = float(f.get("temp_c", 20.0)) - float(d.over_c)
	if over > 0.0 and sim.rng.randf() < over * float(d.chance_per_c):
		sim.system(&"needs").call("harm", sim, p, "burn", float(d.severity) + over * float(d.severity_per_c), "hot food")


# --- Small things ---

static func _facts(sim: Sim, i: Item) -> Dictionary:
	return sim.system(&"cooking").call("facts", sim, i)


## Someone asleep has to be woken to be fed.
static func _rouse(sim: Sim, p: Person) -> void:
	if p.activity.get("verb", "") == "sleep":
		Rest.sleep(sim, p, {"wake": true})


static func _event(f: Dictionary, by: Person) -> Dictionary:
	var d: Dictionary = f.duplicate(true)
	d.food = f.get("name", "")
	d.fed_by = by.id
	return d


## Eating off a stall is taking, just like carrying it away.
static func _note_theft(sim: Sim, actor: Person, i: Item) -> void:
	if i.owner == "" or i.owner == actor.key():
		return
	if i.owner.begins_with("p:"):
		var owner: Person = sim.person(int(i.owner.trim_prefix("p:")))
		if owner == null or owner.home == actor.home:
			return
	var seen: Array = sim.witnesses(actor).map(func(p: Person) -> int: return p.id)
	if not seen.is_empty():
		sim.emit_event(&"theft", actor.id, {"item": i.id, "kind": i.kind, "owner": i.owner, "seen_by": seen})
