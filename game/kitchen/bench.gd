class_name Bench extends RefCounted
## The hands at the counter. Turns every movement into one request to the simulation and keeps what is
## seen equal to what the simulation has. Knows nothing of cameras, keys or models.
##
## A target is where the hand is: {on: "piece" | "vessel" | "thing" | "counter" | "stove" | "shelf" | "bag" |
## "sink" | "knob" | "handle" | "none", item: id, piece: FoodPieces.Piece, at: Vector3 in the world,
## local: Vector3 in the vessel}.

## Something could not be done, or a plain fact. Never advice.
signal told(text: String)
## A movement went through, for the hands, the sound and the splash: name and {vessel, at, grams, kind}.
signal did(what: String, about: Dictionary)

var sim: Sim
var me_id: int
var plan: CounterPlan
## What each vessel shows, by item id. Kept while the kitchen is closed.
var food: Dictionary[int, FoodPieces] = {}
## Everything in reach and where it is seen, by item id.
var spots: Dictionary = {}
## What the hand has: {} or {is: "pieces" | "vessel" | "stuff" | "lump" | "tool", ...}
var held: Dictionary = {}
var tap_open: bool = false
var asked: int = 0

var _ask: Callable
var _pour_in: float = 0.0
var _fill_in: float = 0.0
var _path: float = 0.0
var _stir_in: float = 0.0
var _was_full: bool = false

static var _k: Dictionary = Data.dict("kitchen")


## `ask` is World.ask, or `func(verb, args)` of a simulation used in a test.
func _init(the_sim: Sim, person: int, ask: Callable) -> void:
	sim = the_sim
	me_id = person
	_ask = ask


func me() -> Person:
	return sim.person(me_id)


func open(fixture: String, marks: Dictionary = {}) -> void:
	plan = CounterPlan.new(sim, fixture, marks)
	sync()


# --- Keeping to the truth ---

## Reads the simulation again. Whatever the hand had is dropped when it is gone.
func sync() -> void:
	spots = plan.seen(me())
	if held.has("item"):
		var i: Item = sim.item(held.item)
		if i == null or not _in_my_hands(i):
			held = {}
		else:
			spots[i.id] = Vector3.INF
	for id: int in food.keys():
		if sim.item(id) == null:
			food.erase(id)
	for id: int in spots:
		var i: Item = sim.item(id)
		if i.def().get("vessel", false):
			_sync_food(i)
	if held.get("is", "") == "pieces":
		var from: FoodPieces = food.get(held.vessel)
		held.pieces = (held.pieces as Array).filter(func(p: FoodPieces.Piece) -> bool: return from != null and p in from.pieces)
		if (held.pieces as Array).is_empty() or not spots.has(held.vessel):
			_let_go_of_pieces()


func _sync_food(i: Item) -> FoodPieces:
	if not food.has(i.id):
		food[i.id] = FoodPieces.new(i.kind)
	food[i.id].sync(i.state.get("vessel", {}))
	return food[i.id]


func _in_my_hands(i: Item) -> bool:
	return i.where.in == "person" and i.where.id == me_id and i.where.slot == "hands"


## One request. What it changed is shown at once.
func ask(verb: StringName, args: Dictionary, quiet: bool = false) -> Dictionary:
	asked += 1
	var r: Dictionary = _ask.call(verb, args)
	if not r.ok and not quiet:
		say(r.why)
	return r


func say(why: String) -> void:
	told.emit(String(_k.told.get(why, _k.told["else"])))


# --- Taking hold ---

## Closes the hand on what is there. Returns whether it holds something now.
func grab(t: Dictionary) -> bool:
	if not held.is_empty():
		return false
	match String(t.get("on", "none")):
		"piece": return _grab_pieces(t)
		"vessel", "thing": return _grab_thing(t)
	return false


func _grab_pieces(t: Dictionary) -> bool:
	var from: FoodPieces = food.get(t.item)
	var p: FoodPieces.Piece = t.piece
	if from == null or p not in from.pieces or p.form == "melt":
		return false
	var some: Array = [p]
	if p.form in ["loose", "curd"]:  # a handful of what lies nearest
		var near: Array = from.of_lot(p.lot)
		near.sort_custom(func(a: FoodPieces.Piece, b: FoodPieces.Piece) -> bool: return a.at.distance_squared_to(p.at) < b.at.distance_squared_to(p.at))
		var g: float = 0.0
		some = []
		for q: FoodPieces.Piece in near:
			if g >= float(_k.hand.handful_g) and not some.is_empty():
				break
			g += q.grams()
			some.append(q)
	for q: FoodPieces.Piece in some:
		q.held = true
	held = {"is": "pieces", "vessel": t.item, "pieces": some, "kind": p.kind}
	did.emit("grab", {"vessel": t.item, "kind": p.kind})
	return true


## Lifts a pot, a bag, a knife, or one egg out of the basket.
func _grab_thing(t: Dictionary) -> bool:
	var i: Item = sim.item(t.item)
	if i == null:
		return false
	var from: Dictionary = i.where.duplicate()
	var on_stove: bool = plan.stove != "" and sim.fixture_state.get(plan.stove, {}).get("vessel", 0) == i.id
	var args: Dictionary = {"item": i.id, "slot": "hands"}
	var one: float = i.def().get("piece_g", 0.0)
	var is_lump: bool = one > 0.0 and i.def().get("unit", "g") == "g"
	if is_lump and i.amount > one:
		args.amount = one
	var r: Dictionary = ask(&"take", args)
	if not r.ok:
		return false
	var got: Item = sim.item(r.data.item)
	var is_a: String = "vessel" if got.def().get("vessel", false) else "tool" if got.kind in ["knife", "spoon"] else "lump" if is_lump else "stuff"
	held = {"is": is_a, "item": got.id, "kind": got.kind, "from": from, "on_stove": on_stove, "amount": float(r.data.amount)}
	did.emit("grab", {"item": got.id, "kind": got.kind})
	sync()
	return true


# --- Letting go ---

## Whether a click here works with what is held instead of putting it down: the knife cuts, the spoon scoops,
## a bag or a full pot pours, a cup is drunk from.
func uses(t: Dictionary) -> bool:
	var into: int = t.get("item", 0) if t.get("on", "") in ["piece", "vessel"] else 0
	match String(held.get("is", "")):
		"tool":
			if held.kind == "knife":
				return food.has(into) or t.get("on", "") == "thing" and _can_cut(t)
			return food.has(into) and t.get("inside", true)
		"stuff":
			return food.has(into)
		"vessel":
			return (food.has(into) and into != held.item or t.get("on", "") == "mouth") and KitchenRules.mass(_inside(held.item)) > 0.0
	return false


func _can_cut(t: Dictionary) -> bool:
	var i: Item = sim.item(t.get("item", 0))
	return i != null and _k.pieces.has(i.kind)


func _inside(vessel: int) -> Dictionary:
	var v: Dictionary = sim.item(vessel).state.get("vessel", {})
	return v if not v.is_empty() else {"items": [], "water": 0.0, "milk": 0.0, "oil": 0.0}


## Opens the hand over a target. Returns whether it stayed there; if not, it is back where it was.
func release(t: Dictionary) -> bool:
	if held.is_empty():
		return false
	_path = 0.0
	if held.is == "pieces":
		return _drop_pieces(t)
	return _drop_thing(t)


func _drop_pieces(t: Dictionary) -> bool:
	var from: int = held.vessel
	var some: Array = held.pieces
	var into: int = t.get("item", 0) if t.get("on", "") in ["piece", "vessel"] else 0
	if into == from:
		for p: FoodPieces.Piece in some:
			p.at = food[from].shape.inside(t.get("local", p.at), 0.012)
			p.awake = true
		_let_go_of_pieces()
		return true
	if into == 0 or not food.has(into):
		say("not_a_vessel")
		_let_go_of_pieces()
		return false
	var ok: bool = _move_pieces(from, some, into, t.get("local", Vector3.INF))
	_let_go_of_pieces()
	return ok


## Moves pieces from one vessel to another as shares of their lots.
func _move_pieces(from: int, some: Array, into: int, local: Vector3, quiet: bool = false) -> bool:
	var lots: Dictionary = {}
	for p: FoodPieces.Piece in some:
		if not lots.has(p.lot):
			lots[p.lot] = []
		lots[p.lot].append(p)
	var any: bool = false
	for lot: int in lots:
		var g: float = 0.0
		var whole: float = 0.0
		for p: FoodPieces.Piece in lots[lot]:
			g += p.g
		for p: FoodPieces.Piece in food[from].of_lot(lot):
			whole += p.g
		if g <= 0.0 or whole <= 0.0:
			continue
		var kind: String = lots[lot][0].kind
		var share: float = minf(g / whole, 1.0)
		var r: Dictionary = ask(&"cook", {"op": "take", "vessel": from, "into": into, "lot": lot, "share": share}, quiet)
		if not r.ok:
			break
		any = true
		if float(r.data.share) >= share * 0.999:
			for p: FoodPieces.Piece in lots[lot]:
				food[from].pieces.erase(p)
			food[from].changed += 1
		food[into].arrive = local
		_sync_food(sim.item(into))
		_sync_food(sim.item(from))
		did.emit("drop", {"vessel": into, "kind": kind, "grams": g, "local": local})
	return any


func _let_go_of_pieces() -> void:
	for p: FoodPieces.Piece in held.get("pieces", []):
		p.held = false
		p.awake = true
	held = {}


func _drop_thing(t: Dictionary) -> bool:
	var i: Item = sim.item(held.item)
	var on: String = t.get("on", "none")
	var into: Item = sim.item(t.get("item", 0)) if on in ["piece", "vessel", "thing"] else null
	var is_food: bool = held.is in ["lump", "stuff"]
	if is_food and into != null and food.has(into.id):
		if held.is == "lump":
			return _add_lump(i, into, t.get("local", Vector3.INF))
		return false  # a bag over an open pot stays in the hand
	if held.is == "vessel" and on in ["stove", "piece", "vessel"] and _over_stove(t):
		var r: Dictionary = ask(&"use", {"object": plan.stove, "item": i.id})
		return _landed("set", i) if r.ok else _go_back(i)
	match on:
		"shelf":
			var box: Item = _shelf()
			if box != null and ask(&"put", {"item": i.id, "into": box.id}).ok:
				return _landed("set", i)
			return _go_back(i)
		"bag":
			var r: Dictionary = ask(&"take", {"item": i.id, "slot": "bag"})
			return _landed("set", i) if r.ok and r.data.slot == "bag" else _go_back(i)
		"none":
			return _go_back(i)
	var at: Vector3 = plan.basin if on == "sink" else plan.settle(t.get("at", plan.spot(0.6)), CounterPlan.wide_of(i.kind), _taken(i.id))
	if ask(&"put", {"item": i.id, "pos": at}).ok:
		return _landed("set", i)
	return _go_back(i)


func _over_stove(t: Dictionary) -> bool:
	if t.get("on", "") == "stove":
		return true
	return plan.stove != "" and t.has("at") and plan.on_stove(t.at)


func _add_lump(i: Item, into: Item, local: Vector3) -> bool:
	food[into.id].arrive = local
	var r: Dictionary = ask(&"cook", {"op": "add", "vessel": into.id, "item": i.id, "amount": minf(held.amount, i.amount)})
	if not r.ok:
		food[into.id].arrive = Vector3.INF
		return _go_back(i)
	var kind: String = held.kind
	held = {}
	_sync_food(into)
	did.emit("drop", {"vessel": into.id, "kind": kind, "grams": r.data.grams, "local": local})
	if sim.item(i.id) != null and _in_my_hands(i):  # not all of it went in
		held = {"is": "lump", "item": i.id, "kind": kind, "from": Sim.in_bag(me()), "on_stove": false, "amount": i.amount}
		_go_back(i)
	sync()
	return true


func _landed(what: String, i: Item) -> bool:
	var kind: String = i.kind
	held = {}
	sync()
	did.emit(what, {"kind": kind, "item": i.id})
	return true


## Back to where it was. If even that is not possible it stays in the hands, as the simulation says.
func _go_back(i: Item) -> bool:
	var from: Dictionary = held.get("from", {})
	var r: Dictionary = {"ok": false}
	if held.get("on_stove", false):
		r = ask(&"use", {"object": plan.stove, "item": i.id}, true)
	if not r.ok:
		match String(from.get("in", "")):
			"place": r = ask(&"put", {"item": i.id, "pos": from.pos}, true)
			"item": r = ask(&"put", {"item": i.id, "into": from.id}, true)
			"person":
				if from.slot == "bag":
					r = ask(&"take", {"item": i.id, "slot": "bag"}, true)
	if not r.ok:
		r = ask(&"put", {"item": i.id, "pos": plan.settle(plan.spot(plan.along(me().pos)), CounterPlan.wide_of(i.kind), _taken(i.id))}, true)
	held = {}
	sync()
	did.emit("back", {"kind": i.kind})
	return false


## What already stands on the worktop: [[spot, radius]].
func _taken(but: int) -> Array:
	var rows: Array = []
	for id: int in spots:
		var i: Item = sim.item(id)
		if id != but and i != null and (spots[id] as Vector3).is_finite() and absf((spots[id] as Vector3).y - plan.top_y) < 0.2:
			rows.append([spots[id], CounterPlan.wide_of(i.kind)])
	return rows


func _shelf() -> Item:
	for i: Item in sim.lying_in(plan.place):
		if i.def().get("fixed", false) and i.def().has("holds_g"):
			return i
	return null


## Sets down what the person came in with, so the hands are free.
func set_down_all() -> void:
	for i: Item in sim.carried(me_id, "hands"):
		var at: Vector3 = plan.settle(plan.spot(plan.along(me().pos) + 0.1), CounterPlan.wide_of(i.kind), _taken(i.id))
		ask(&"put", {"item": i.id, "pos": at}, true)
		sync()


## The kitchen closes. A lifted piece never left its vessel. A thing in the hand goes back, or stays in the hand.
func let_go() -> void:
	tap_open = false
	if held.is_empty():
		return
	if held.is == "pieces":
		_let_go_of_pieces()
	else:
		_go_back(sim.item(held.item))


# --- Tilting ---

## Runs while the hand holds something tilted, `deg` from upright, over a target.
func tilt(deg: float, t: Dictionary, delta: float) -> void:
	_pour_in -= delta
	var from_deg: float = _k.pour.from_deg
	if deg < from_deg or _pour_in > 0.0 or held.get("is", "") not in ["vessel", "stuff"]:
		return
	var into: int = t.get("item", 0) if t.get("on", "") in ["piece", "vessel"] else 0
	var i: Item = sim.item(held.item)
	if i == null:
		return
	var some: float = clampf((deg - from_deg) / (float(_k.pour.full_deg) - from_deg), 0.05, 1.0)
	var every: float = _k.hand.ask_every_s
	_pour_in = every
	if into == held.item or not food.has(into):
		if t.get("on", "") == "mouth" and held.is == "vessel":
			_sip(i, some * float(_k.sip.ml_s) * every)
		return
	if held.is == "stuff":
		_pour_stuff(i, into, some * float(_k.pour.g_s.get(i.kind, _k.pour.else_g_s)) * every, t)
	else:
		_pour_vessel(i, into, some, every, t)


func _pour_stuff(i: Item, into: int, much: float, t: Dictionary) -> void:
	food[into].arrive = t.get("local", Vector3.INF)
	var kind: String = i.kind
	var r: Dictionary = ask(&"cook", {"op": "add", "vessel": into, "item": i.id, "amount": minf(much, i.amount)}, _was_full)
	_was_full = not r.ok
	_sync_food(sim.item(into))
	if r.ok:
		did.emit("pour", {"vessel": into, "kind": kind, "grams": r.data.grams, "local": t.get("local", Vector3.INF)})
		if sim.item(held.item) == null:
			held = {}
			sync()


func _pour_vessel(i: Item, into: int, some: float, every: float, t: Dictionary) -> void:
	var v: Dictionary = i.state.get("vessel", {})
	if v.is_empty() or KitchenRules.mass(v) <= 0.0:
		return
	var from: FoodPieces = food[i.id]
	var big: Array = from.pieces.filter(func(p: FoodPieces.Piece) -> bool: return p.form not in ["loose", "melt", "curd"])
	if not big.is_empty() and v.water + v.oil < float(_k.hand.one_by_one_ml):
		_pour_in = float(_k.hand.slide_s) / maxf(some, 0.3)
		if not _move_pieces(i.id, [_nearest_lip(big)], into, t.get("local", Vector3.INF), _was_full):
			_was_full = true
		else:
			_was_full = false
		return
	var share: float = clampf(some * float(_k.pour.vessel_ml_s) * every / KitchenRules.mass(v), 0.02, 1.0)
	var before: float = KitchenRules.mass(v)
	food[into].arrive = t.get("local", Vector3.INF)
	var r: Dictionary = ask(&"cook", {"op": "pour", "vessel": i.id, "into": into, "share": share}, _was_full)
	_was_full = not r.ok
	_sync_food(sim.item(into))
	_sync_food(i)
	if r.ok:
		did.emit("pour", {"vessel": into, "kind": "food", "grams": before - KitchenRules.mass(i.state.vessel), "local": t.get("local", Vector3.INF)})


## The piece that slides out first when the lip goes down on the left.
static func _nearest_lip(some: Array) -> FoodPieces.Piece:
	var best: FoodPieces.Piece = some[0]
	for p: FoodPieces.Piece in some:
		if p.at.x < best.at.x:
			best = p
	return best


func _sip(i: Item, ml: float) -> void:
	var r: Dictionary = ask(&"drink", {"item": i.id, "ml": maxf(ml, 10.0)}, _was_full)
	_was_full = not r.ok
	if r.ok:
		_sync_food(i)
		did.emit("sip", {"kind": i.kind})


# --- Working the food ---

## The spoon moved `metres` through a vessel. A full round of the pot is one stir.
func stir(vessel: int, metres: float, delta: float) -> bool:
	_stir_in -= delta
	_path += metres
	if _path < float(_k.hand.path_stir_m) or _stir_in > 0.0 or not food.has(vessel):
		return false
	_path = 0.0
	_stir_in = _k.hand.stir_every_s
	if not ask(&"cook", {"op": "stir", "vessel": vessel}).ok:
		return false
	_sync_food(sim.item(vessel))
	did.emit("stir", {"vessel": vessel})
	return true


## The spoon takes some of everything under it, or tips out what it has into the vessel under it. What is in the
## spoon still counts as the vessel's until it is tipped out somewhere else.
func scoop(t: Dictionary) -> bool:
	var into: int = t.get("item", 0) if t.get("on", "") in ["piece", "vessel"] else 0
	if held.get("kind", "") != "spoon" or not food.has(into):
		return false
	if not held.has("scoop"):
		var v: Dictionary = sim.item(into).state.get("vessel", {})
		if v.is_empty() or KitchenRules.mass(v) < 1.0:
			return false
		held["scoop"] = {"vessel": into, "grams": minf(float(_k.hand.spoon_g), KitchenRules.mass(v)), "colour": food[into].mix.colour}
		did.emit("scoop", {"vessel": into})
		return true
	var from: int = held.scoop.vessel
	var grams: float = held.scoop.grams
	held.erase("scoop")
	if from == into or not food.has(from):
		return true
	var mass: float = KitchenRules.mass(sim.item(from).state.vessel)
	food[into].arrive = t.get("local", Vector3.INF)
	var r: Dictionary = ask(&"cook", {"op": "pour", "vessel": from, "into": into, "share": minf(grams / maxf(mass, 0.001), 1.0)})
	_sync_food(sim.item(into))
	_sync_food(sim.item(from))
	if r.ok:
		did.emit("drop", {"vessel": into, "kind": "food", "grams": grams, "local": t.get("local", Vector3.INF)})
	return r.ok


## The knife comes down on one piece and cuts it in two, or smaller if it was cut before.
func chop(t: Dictionary, along_blade: Vector3 = Vector3.FORWARD) -> bool:
	if t.get("on", "") != "piece":
		if t.get("on", "") == "thing" and _can_cut(t):
			say("no_board")
		elif food.has(t.get("item", 0)):
			did.emit("knock", {"vessel": t.item})
		return false
	var p: FoodPieces.Piece = t.piece
	var f: FoodPieces = food[t.item]
	f.cut_along = Vector3(along_blade.z, 0, -along_blade.x).normalized()
	var whole: float = 0.0
	for q: FoodPieces.Piece in f.of_lot(p.lot):
		whole += q.g
	var r: Dictionary = ask(&"cook", {"op": "cut", "vessel": t.item, "lot": p.lot, "share": minf(p.g / maxf(whole, 0.001), 1.0)})
	if not r.ok:
		return false
	if not r.data.changed:
		did.emit("knock", {"vessel": t.item})
		return false
	p.lot = r.data.lot
	_sync_food(sim.item(t.item))
	did.emit("chop", {"vessel": t.item, "kind": p.kind, "local": p.at})
	return true


## The bare hand presses down: dough goes flat, a shell cracks.
func press(t: Dictionary) -> bool:
	if t.get("on", "") != "piece":
		return false
	var p: FoodPieces.Piece = t.piece
	var op: String = {"egg": "crack", "ball": "flatten"}.get(p.form, "")
	if op == "":
		return false
	var args: Dictionary = {"op": op, "vessel": t.item}
	if op == "crack":
		args.lot = p.lot
	var r: Dictionary = ask(&"cook", args)
	if not r.ok or not r.data.changed:
		return false
	_sync_food(sim.item(t.item))
	did.emit(op, {"vessel": t.item, "local": p.at})
	return true


## Turns the stove's knob to a step from 0 to 3.
func turn_knob(level: int) -> bool:
	if plan.stove == "":
		return false
	var was: int = heat()
	var r: Dictionary = ask(&"use", {"object": plan.stove, "set": clampi(level, 0, 3)})
	if r.ok:
		did.emit("knob", {"heat": int(r.data.heat), "was": was})
		sync()
	return r.ok


func heat() -> int:
	return int(sim.fixture_state.get(plan.stove, {}).get("heat", 0))


func on_stove() -> int:
	return int(sim.fixture_state.get(plan.stove, {}).get("vessel", 0))


func turn_tap() -> void:
	if plan.tap == "" or not sim.can_reach_fixture(me(), plan.tap):
		say("too_far")
		return
	tap_open = not tap_open
	did.emit("tap", {"open": tap_open})


## Water runs into whatever is under the spout.
func run_tap(under: int, delta: float) -> void:
	if not tap_open:
		return
	if not sim.can_reach_fixture(me(), plan.tap):
		tap_open = false
		return
	_fill_in -= delta
	if _fill_in > 0.0 or not food.has(under):
		return
	var every: float = _k.hand.ask_every_s
	_fill_in = every
	var r: Dictionary = ask(&"use", {"object": plan.tap, "item": under, "set": float(_k.tap.ml_s) * every}, _was_full)
	_was_full = not r.ok
	if r.ok:
		_sync_food(sim.item(under))
		did.emit("fill", {"vessel": under})


## The person takes a few steps along the counter.
func walk(along: float) -> void:
	var goal: Vector3 = plan.spot(along, 0.0) + plan.out * float(_k.look_at.body_out_m)
	goal.y = 0.0
	goal = sim.map.standing(goal)
	if me().pos.distance_to(goal) > 0.08:
		ask(&"move_to", {"pos": goal}, true)


# --- For the label ---

## {name, grams} of what is under the hand. A thing is named, never judged.
func about(t: Dictionary) -> Dictionary:
	match String(t.get("on", "none")):
		"piece":
			var p: FoodPieces.Piece = t.piece
			return {"name": String(Ingredients.kinds[p.kind].n), "grams": p.grams() if p.form not in ["loose", "curd", "melt"] else _lot_grams(t.item, p.lot)}
		"vessel", "thing":
			var i: Item = sim.item(t.get("item", 0))
			if i == null:
				return {}
			var name: String = i.def().get("name", i.kind)
			if i.def().get("vessel", false):
				var f: Dictionary = (sim.system(&"cooking") as Object).call("facts", sim, i)
				if not f.is_empty():
					return {"name": "%s: %s" % [name, String(f.name).to_lower()], "grams": f.grams}
				var v: Dictionary = i.state.get("vessel", {})
				return {"name": name, "grams": KitchenRules.weight(v) if not v.is_empty() else 0.0}
			return {"name": name, "grams": i.grams() if i.def().get("unit", "g") != "count" else 0.0}
		"knob": return {"name": String(_k.names.knob), "grams": 0.0}
		"handle": return {"name": String(_k.names.tap_off if tap_open else _k.names.tap_on), "grams": 0.0}
	return {}


func _lot_grams(vessel: int, lot: int) -> float:
	var g: float = 0.0
	for p: FoodPieces.Piece in food[vessel].of_lot(lot):
		g += p.grams()
	return g
