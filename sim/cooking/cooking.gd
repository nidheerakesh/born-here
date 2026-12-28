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
			for s: String in _stoves:
				_mind(sim, s)


func from_dict(_d: Dictionary) -> void:
	_awake.clear()
	_found = false


# --- For other systems ---

## What this food would do to someone who ate all of it. {} if it is not food.
func facts(_sim: Sim, i: Item) -> Dictionary:
	if _is_vessel(i):
		return _facts(i.state.vessel) if i.state.has("vessel") else {}
	if not Ingredients.has(i.kind) or i.amount <= 0.0:
		return {}
	var v: Dictionary = KitchenRules.vessel("raw")
	KitchenRules.add(v, i.kind, i.grams())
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
	var all: bool = share >= KitchenRules.ALL
	for k: String in ["grams", "kcal", "water_ml"]:
		f[k] *= 1.0 if all else share
	if _is_vessel(i):
		_announce(sim, i)
		KitchenRules.remove(_vessel(i), share)
		_forget_if_empty(i)
	elif all:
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
	if KitchenRules.empty(v) or (args.has("lot") and KitchenRules.lot(v, only).is_empty()):
		return fail("nothing_there")
	if op in ["take", "pour"]:
		return _move(sim, actor, i, args)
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
	if from == null or from.amount <= 0.0:
		return fail("nothing_there")
	if not sim.can_reach(actor, from):
		return fail("too_far")
	if not Ingredients.has(from.kind) or _is_vessel(from):
		return fail("cannot")
	var amount: float = args.get("amount", from.amount)
	if amount <= 0.0:
		return fail("bad_args")
	if amount > from.amount - 0.001:
		amount = from.amount
	var grams: float = from.grams() * amount / from.amount
	var lot: int = KitchenRules.add(_vessel(to), from.kind, grams, sim.rng.randi_range(0, 999999))
	to.state.by = actor.id
	_notice_theft(sim, actor, from)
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
	if not KitchenRules.heated(b):
		_announce(sim, from)
	if KitchenRules.empty(b):
		to.state.told = from.state.get("told", "")
	to.state.by = from.state.get("by", actor.id) if not KitchenRules.heated(b) else actor.id
	var beside: Array = _side_by_side(a, b, args.op == "pour" or a.items.size() == 1)
	var lots: Dictionary = KitchenRules.pour(a, b, share) if args.op == "pour" else KitchenRules.give(a, b, [[args.lot, share]])
	b.served = beside
	_forget_if_empty(from)
	return done({"lots": lots})


## What a plate or bowl will hold once `a` is put into `b`: "Plain rice" and "Fish curry" stay two
## dishes until they are heated together. Empty when there are not two dishes with names.
func _side_by_side(a: Dictionary, b: Dictionary, whole_dish: bool) -> Array:
	if KitchenRules.heated(b) or not whole_dish:
		return []
	if KitchenRules.empty(b):
		return a.served.duplicate()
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
	var on_it: Item = _mind(sim, stove)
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
		if on_it == null:
			var f: Dictionary = sim.map.fixtures[stove]
			sim.move_item(i, Sim.at_place(f.place, f.pos))
			for s: String in _stoves:  # it may have come straight from another stove
				_mind(sim, s)
			on_it = i
		i.state.by = actor.id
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
	KitchenRules.add(_vessel(i), "water", ml)
	i.state.by = actor.id
	return done({"ml": ml})


## Keeps a stove and the vessel on it in step. Returns that vessel, or null.
## A vessel that somebody carried off stops being heated.
func _mind(sim: Sim, stove: String) -> Item:
	var state: Dictionary = sim.fixture_state.get(stove, {})
	if not state.has("vessel"):
		return null
	var i: Item = sim.item(state.vessel)
	if i != null:
		if i.where.in == "place" and i.where.pos == sim.map.fixtures[stove].pos:
			i.state.vessel.heat = state.heat
			return i
		state.erase("vessel")
		_vessel(i).heat = 0
		_announce(sim, i)
	state.erase("vessel")
	return null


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


func _forget_if_empty(i: Item) -> void:
	if KitchenRules.empty(i.state.vessel):
		i.state.erase("told")


## Tells the town about a dish once, when it comes off the heat or is first served.
func _announce(sim: Sim, i: Item) -> void:
	var v: Dictionary = i.state.get("vessel", {})
	if v.is_empty() or v.fry + v.boil + v.stm < 0.5:
		return
	var j: Dictionary = FoodJudge.judge(v)
	if j.is_empty() or j.read.cooked < 0.3 or j.name == i.state.get("told", ""):
		return
	i.state.told = j.name
	sim.emit_event(&"cooked", i.state.get("by", -1), {"vessel": i.id, "name": j.name, "taste": j.taste})


## Cooking with a stranger's food is taking it, just like the `take` verb.
func _notice_theft(sim: Sim, actor: Person, i: Item) -> void:
	if i.owner in ["", actor.key()]:
		return
	for p: Person in sim.people.values():
		if p.key() == i.owner and p.home == actor.home:
			return
	var seen: Array[int] = []
	for p: Person in sim.witnesses(actor):
		seen.append(p.id)
	if not seen.is_empty():
		sim.emit_event(&"theft", actor.id, {"item": i.id, "kind": i.kind, "owner": i.owner, "seen_by": seen})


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
