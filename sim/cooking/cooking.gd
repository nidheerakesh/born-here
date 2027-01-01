extends SimSystem
## Food and vessels in the town: the `cook` verb, and `use` for stoves and taps.
## The rules of cooking itself are in kitchen_rules.gd, and others use facts() and take_share().
##
## A vessel item keeps its food in state.vessel, who last worked on it in state.by,
## and the last dish name announced from it in state.told.

## Vessels where something can still change. The rest cost nothing.
var _awake: Dictionary = {}
var _stoves: Array[String] = []
var _found: bool = false


func verbs() -> Array[StringName]:
	return [&"cook", &"use"]


func apply(sim: Sim, actor: Person, verb: StringName, args: Dictionary) -> Dictionary:
	if not _found:
		_find(sim)
	if verb == &"cook":
		return _cook(sim, actor, args)
	var f: Dictionary = sim.map.fixtures.get(args.object, {})
	match f.get("kind", ""):
		"stove": return _use_stove(sim, actor, String(args.object), args)
		"tap":
			if args.has("item"):
				return _fill(sim, actor, args)
	return not_mine()


func step(sim: Sim, game_min: float) -> void:
	if not _found:
		_find(sim)
	for s: String in _stoves:
		_mind(sim, s)
	for id: int in _awake.keys():
		var i: Item = sim.item(id)
		if i == null:
			_awake.erase(id)
			continue
		var v: Dictionary = i.state.vessel
		if KitchenRules.still(v):
			v.T = float(Ingredients.all.heat.room_c)
			if KitchenRules.empty(v):  # the last drops dry up
				i.state.vessel = KitchenRules.vessel(i.kind).merged({"next": v.next}, true)
			_awake.erase(id)
		else:
			KitchenRules.advance(v, game_min)


func on_event(sim: Sim, e: Dictionary) -> void:
	match e.type:
		&"item_made":
			var i: Item = sim.item(e.data.item)
			if i != null and _is_vessel(i):
				_vessel(i)
		&"item_gone":
			_awake.erase(e.data.item)
		&"took", &"put", &"gave":
			for s: String in sim.fixture_state:
				if sim.fixture_state[s].get("vessel", 0) == e.data.get("item", -1):
					_mind(sim, s)


func from_dict(_d: Dictionary) -> void:
	_awake.clear()
	_found = false


# --- For other systems ---

## What this food would do to someone who ate all of it. {} if it is not food.
func facts(_sim: Sim, i: Item) -> Dictionary:
	if _is_vessel(i):
		return _facts(i.state.vessel) if i.state.has("vessel") else {}
	if i.amount <= 0.0:
		return {}
	if i.def().has("ready"):
		return _ready_made(i)
	if not Ingredients.has(i.kind):
		return {}
	var v: Dictionary = KitchenRules.vessel("raw")
	KitchenRules.add(v, i.kind, i.grams(), 0, _age(i), _is_off(i))
	var f: Dictionary = _facts(v)
	if not f.is_empty():
		f.name = Ingredients.kinds[i.kind].get("raw", Ingredients.kinds[i.kind].n)
	return f


## Removes a share (0 to 1) of the food and returns the facts of what was removed.
func take_share(sim: Sim, i: Item, share: float) -> Dictionary:
	if not share > 0.0:
		return {}
	var f: Dictionary = facts(sim, i)
	if f.is_empty():
		return {}
	share = KitchenRules.fair_share(KitchenRules.mass(i.state.vessel) if _is_vessel(i) else i.grams(), share)
	for k: String in ["grams", "kcal", "water_ml"]:
		f[k] *= share
	if _is_vessel(i):
		_announce(sim, i)
		KitchenRules.remove(_vessel(i), share)
	elif share == 1.0:
		sim.destroy_item(i, "eaten")
	else:
		i.amount *= 1.0 - share
	return f


# --- The cook verb ---

func _cook(sim: Sim, actor: Person, args: Dictionary) -> Dictionary:
	var op: String = args.op
	if op not in ["add", "take", "pour", "stir", "cut", "crack", "flatten"]:
		return fail("bad_op")
	var i: Item = sim.item(args.vessel)
	if i == null or not _is_vessel(i):
		return fail("not_a_vessel")
	if not sim.can_reach(actor, i):
		return fail("too_far")
	if op == "add":
		return _add(sim, actor, i, args)
	var v: Dictionary = _vessel(i)
	var only: int = args.get("lot", 0)
	if KitchenRules.mass(v) <= 0.0 or (args.has("lot") and KitchenRules.lot(v, only).is_empty()):
		return fail("nothing_there")
	if op in ["take", "pour"]:
		return _move(sim, actor, i, args)
	if KitchenRules.empty(v):
		return fail("nothing_there")
	if op == "cut" and args.has("lot") and args.has("share"):
		if args.share <= 0.0:
			return fail("bad_args")
		var part: int = KitchenRules.cut_part(v, only, minf(args.share, 1.0))
		i.state.by = actor.id
		return done({"changed": part != 0, "lot": part if part != 0 else only})
	var changed: bool = true
	match op:
		"stir": KitchenRules.stir(v)
		"cut": changed = KitchenRules.cut(v, only)
		"crack": changed = KitchenRules.crack(v, only)
		"flatten": changed = KitchenRules.flatten(v)
	i.state.by = actor.id
	return done({"changed": changed})


func _add(sim: Sim, actor: Person, to: Item, args: Dictionary) -> Dictionary:
	var from: Item = sim.item(args.get("item", -1))
	if from == null or from.grams() < KitchenRules.DUST:
		return fail("nothing_there")
	if not sim.can_reach(actor, from):
		return fail("too_far")
	if not Ingredients.has(from.kind) or _is_vessel(from):
		return fail("cannot")
	var amount: float = args.get("amount", from.amount)
	if amount <= 0.0:
		return fail("bad_args")
	var per: float = from.grams() / from.amount
	var room: float = KitchenRules.room(_vessel(to))
	if room < KitchenRules.DUST:
		return fail("full")
	amount = maxf(minf(minf(amount, from.amount), room / per), KitchenRules.DUST / per)
	if from.amount - amount < KitchenRules.DUST / per:
		amount = from.amount
	var grams: float = per * amount
	var lot: int = KitchenRules.add(_vessel(to), from.kind, grams, sim.rng.randi_range(0, 999999), _age(from), _is_off(from))
	to.state.by = actor.id
	_notice_theft(sim, actor, from, to)
	if amount == from.amount:
		sim.destroy_item(from, "cooked")
	else:
		from.amount -= amount
	return done({"lot": lot, "grams": grams})


## `take` moves a share of one lot, `pour` a share of everything with its liquid.
func _move(sim: Sim, actor: Person, from: Item, args: Dictionary) -> Dictionary:
	var to: Item = sim.item(args.get("into", -1))
	if to == null or not _is_vessel(to):
		return fail("not_a_vessel")
	if not sim.can_reach(actor, to):
		return fail("too_far")
	if to == from:
		return fail("cannot")
	if args.op == "take" and not args.has("lot"):
		return fail("nothing_there")
	var share: float = minf(args.get("share", 1.0), 1.0)
	if share <= 0.0:
		return fail("bad_args")
	var a: Dictionary = _vessel(from)
	var b: Dictionary = _vessel(to)
	var asked: float = KitchenRules.mass(a) * KitchenRules.fair_share(KitchenRules.mass(a), share)
	if args.op == "take":
		var l: Dictionary = KitchenRules.lot(a, args.lot)
		asked = l.g * (1.0 + l.hyd) * share
	var room: float = KitchenRules.room(b)
	if room < KitchenRules.DUST:
		return fail("full")
	if asked > room:
		share *= room / asked
	_announce(sim, from)
	_carry_told(from, to)
	to.state.by = actor.id if KitchenRules.heated(b) else from.state.get("by", actor.id)
	var names: Array = _side_by_side(a, b, args.op == "pour")
	var only_liquid: bool = args.op == "pour" and a.items.all(func(i: Dictionary) -> bool: return Ingredients.yes(i.k, "seas"))
	var served: Dictionary = b.served if only_liquid else a.served.duplicate(true) if KitchenRules.empty(b) and args.op == "pour" else {}
	_notice_theft(sim, actor, from, to)
	var lots: Dictionary = KitchenRules.pour(a, b, share) if args.op == "pour" else KitchenRules.give(a, b, [[args.lot, share]])
	if not KitchenRules.heated(b):
		b.served = DishNames.serve(b, names) if not names.is_empty() else served
	return done({"lots": lots, "share": share})


## Food that was announced stays announced when it moves, unless it goes into another dish.
func _carry_told(from: Item, to: Item) -> void:
	var name: String = from.state.get("told", "")
	if KitchenRules.empty(to.state.vessel):
		to.state.told = name
	elif KitchenRules.heated(to.state.vessel) and name != to.state.get("told", ""):
		for i: Dictionary in from.state.vessel.items:
			i.told = 0.0


## The names a plate or bowl deserves once `a` is put into `b`: "Plain rice" and "Fish curry" stay
## two dishes until they are heated together. Empty when there are not two dishes with names.
func _side_by_side(a: Dictionary, b: Dictionary, everything: bool) -> Array:
	if KitchenRules.heated(b) or KitchenRules.empty(b):
		return []
	if not everything and DishNames.read(a).ks.size() != 1:
		return []  # one part of a dish is not the dish
	var out: Array = FoodJudge.dishes(b)
	var more: Array = FoodJudge.dishes(a)
	if out.is_empty() or more.is_empty():
		return []
	for name: String in more:
		if name not in out:
			out.append(name)
	return out if out.size() > 1 else []


# --- Stoves and taps ---

func _use_stove(sim: Sim, actor: Person, stove: String, args: Dictionary) -> Dictionary:
	if not sim.can_reach_fixture(actor, stove):
		return fail("too_far")
	var on_it: Item = _on(sim, stove)
	var heat: int = sim.fixture_state.get(stove, {}).get("heat", 0)
	if args.has("set") or not args.has("item"):
		heat = clampi(roundi(args.get("set", 2)), 0, 3)
	if args.has("item"):
		var i: Item = sim.item(args.item)
		if i == null or not _is_vessel(i) or i.kind not in Ingredients.all.heated_vessels:
			return fail("cannot")
		if not sim.can_reach(actor, i):
			return fail("too_far")
		if on_it != null and on_it != i:
			return fail("in_use")
		_mind(sim, stove)
		if on_it == null:
			var f: Dictionary = sim.map.fixtures[stove]
			sim.move_item(i, Sim.at_place(f.place, f.pos))
			for s: String in _stoves:  # it may have come straight from another stove
				_mind(sim, s)
			on_it = i
		i.state.by = actor.id
	_mind(sim, stove)
	var state: Dictionary = {"heat": heat}
	if on_it != null:
		state["vessel"] = on_it.id
		_vessel(on_it).heat = heat
		if heat == 0:
			_announce(sim, on_it)
	sim.fixture_state[stove] = state
	return done(state.duplicate())


func _fill(sim: Sim, actor: Person, args: Dictionary) -> Dictionary:
	if not sim.can_reach_fixture(actor, args.object):
		return fail("too_far")
	var i: Item = sim.item(args.item)
	var ml: float = args.get("set", Ingredients.all.tap_ml)
	if i == null or not _is_vessel(i) or ml <= 0.0:
		return fail("cannot")
	if not sim.can_reach(actor, i):
		return fail("too_far")
	ml = minf(ml, KitchenRules.room(_vessel(i)))
	if ml < KitchenRules.DUST:
		return fail("full")
	KitchenRules.add(_vessel(i), "water", ml)
	i.state.by = actor.id
	return done({"ml": ml})


## The vessel standing on a stove, or null.
func _on(sim: Sim, stove: String) -> Item:
	var i: Item = sim.item(sim.fixture_state.get(stove, {}).get("vessel", 0))
	return i if i != null and i.where.in == "place" and i.where.pos == sim.map.fixtures[stove].pos else null


## Keeps a stove and the vessel on it in step. A vessel that somebody carried off stops being heated.
func _mind(sim: Sim, stove: String) -> void:
	var state: Dictionary = sim.fixture_state.get(stove, {})
	if not state.has("vessel"):
		return
	var i: Item = _on(sim, stove)
	if i != null:
		i.state.vessel.heat = state.heat
		return
	i = sim.item(state.vessel)
	state.erase("vessel")
	if i != null:
		_vessel(i).heat = 0
		_announce(sim, i)


# --- Inside ---

func _is_vessel(i: Item) -> bool:
	return i.def().get("vessel", false)


## The food in a vessel, about to be changed or heated.
func _vessel(i: Item) -> Dictionary:
	if not i.state.has("vessel"):
		i.state["vessel"] = KitchenRules.vessel(i.kind)
	_awake[i.id] = true
	return i.state.vessel


func _find(sim: Sim) -> void:
	_found = true
	_stoves.clear()
	for s: String in sim.map.fixtures:
		if sim.map.fixtures[s].kind == "stove":
			_stoves.append(s)
	for i: Item in sim.items.values():
		if _is_vessel(i):
			_vessel(i)


## How far food from a shop has aged, 0 to 1. Economy keeps `fresh` and `spoiled` on the item.
func _age(i: Item) -> float:
	return clampf(1.0 - float(i.state.get("fresh", 1.0)), 0.0, 1.0)


func _is_off(i: Item) -> bool:
	return i.state.get("spoiled", false)


## Tells the town about a dish when it comes off the heat or is first served. It must have been over
## a flame since the last time, and be mostly new food or a new dish: warming up is not cooking.
func _announce(sim: Sim, i: Item) -> void:
	var v: Dictionary = i.state.get("vessel", {})
	var need: Dictionary = Ingredients.all.told
	if v.is_empty() or not KitchenRules.heated(v) or v.lit < need.heat_min:
		return
	var j: Dictionary = FoodJudge.judge(v)
	if j.is_empty() or j.read.cooked < need.cooked:
		return
	var fresh: float = 0.0
	for l: Dictionary in j.read.mains:
		fresh += l.g * (1.0 - l.told)
	if fresh < j.read.M * need.new_share and j.name == i.state.get("told", ""):
		return
	i.state.told = j.name
	v.lit = 0.0
	for l: Dictionary in v.items:
		l.told = 1.0
	sim.emit_event(&"cooked", i.state.get("by", -1), {"vessel": i.id, "name": j.name, "taste": j.taste})


## Helping yourself to a stranger's food or pots is taking it, just like the `take` verb.
## Food that stays with its owner has not been taken.
func _notice_theft(sim: Sim, actor: Person, from: Item, to: Item) -> void:
	if from.owner in ["", actor.key(), to.owner]:
		return
	for p: Person in sim.people.values():
		if p.key() == from.owner and p.home == actor.home:
			return
	var seen: Array[int] = []
	for p: Person in sim.witnesses(actor):
		seen.append(p.id)
	sim.emit_event(&"theft", actor.id, {"item": from.id, "kind": from.kind, "owner": from.owner, "seen_by": seen})


## Food bought ready to eat, described by its `ready` row in data/items.json.
func _ready_made(i: Item) -> Dictionary:
	var d: Dictionary = i.def().ready
	var aged: Dictionary = FoodJudge.ageing(_age(i), 1.0 if _is_off(i) else 0.0)
	var kinds: Array[String] = [i.kind]
	return {
		"name": i.def().name, "grams": i.grams(), "kcal": i.grams() * float(d.kcal_per_g), "water_ml": i.grams() * float(d.water_per_g),
		"taste": clampf(d.taste - aged.taste, 0.0, 100.0), "gentle": clampf(d.gentle - aged.safe * float(Ingredients.all.judge.gentle_unsafe), 0.0, 100.0),
		"safe": clampf(d.safe - aged.safe, 0.0, 100.0), "spice": float(d.spice), "salt": float(d.salt),
		"temp_c": float(d.get("temp_c", Ingredients.all.heat.room_c)), "kinds": kinds, "raw": {},
	}


func _facts(v: Dictionary) -> Dictionary:
	var j: Dictionary = FoodJudge.judge(v)
	if j.is_empty():
		return {}
	var kinds: Array[String] = []
	var raw: Dictionary = {}
	for i: Dictionary in v.items:
		if i.k in kinds:
			continue
		kinds.append(i.k)
		if Ingredients.yes(i.k, "risk") or Ingredients.yes(i.k, "risk_once"):
			raw[i.k] = clampf(KitchenRules.avg(v, i.k, "cook"), 0.0, 1.0)
	for k: String in ["milk", "oil", "water"]:
		if v[k] >= 1.0 and not (k == "water" and v.milk >= 1.0):
			kinds.append(k)
	return {
		"name": j.name, "grams": KitchenRules.weight(v), "kcal": j.kcal, "water_ml": FoodJudge.water_ml(v),
		"taste": j.taste, "gentle": j.gentle, "safe": j.safe, "spice": j.read.spice, "salt": j.read.salt,
		"temp_c": v.T, "kinds": kinds, "raw": raw,
	}
