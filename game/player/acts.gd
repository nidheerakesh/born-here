class_name Acts extends RefCounted
## What the hands could do with what is in front, as physical actions. At most one for each of the two
## action keys, so there is never a list to choose from.
##
## A target is {type: "person" | "item" | "fixture", id, kind, place, at}. An act is
## {text, verb, args} for the simulation, {text, own: "talk" | "door" | "kitchen"} for the client, or {text, no: reason}.

const KITCHEN: String = "res://game/kitchen/kitchen.tscn"


## {"act": {...}, "other": {...}}. Either may be missing.
static func of(me: Person, target: Dictionary, held: Item) -> Dictionary:
	if target.get("far", false):
		return {}
	var busy: Dictionary = _busy(me)
	if not busy.is_empty():
		return busy
	var out: Dictionary = {}
	match target.get("type", ""):
		"person": out = _person(me, World.sim.person(target.id), held)
		"item": out = _item(me, World.sim.item(target.id), held)
		"fixture": out = _fixture(me, target, held)
	if not out.has("other") and held != null:
		var how: String = ThingFacts.mouth_verb(held)
		if how != "":
			out.other = _mouth(held, how, "%s: %s" % [Words.thing(held), how], me)
	return out


## Lying, sitting and working have one way out.
static func _busy(me: Person) -> Dictionary:
	match me.activity.get("verb", ""):
		"sleep": return {"act": {"text": "Bed: get up" if me.activity.has("bed") else "Get up", "verb": &"sleep", "args": {"wake": true}}}
		"faint": return {"act": {"text": "", "no": Words.NOTHING.fainted}, "other": {"text": "", "no": Words.NOTHING.fainted}}
		"nursed": return {"act": {"text": "", "no": Words.NOTHING.nursed}, "other": {"text": "", "no": Words.NOTHING.nursed}}
		"work": return {"act": {"text": "Work: stop", "verb": &"work", "args": {"stop": true}}}
		"play": return {"act": {"text": "Bench: stand up" if me.activity.kind == "sit" else "%s: stop" % String(Words.DOING[me.activity.kind]).capitalize(), "verb": &"play", "args": {"stop": true}}}
	return {}


static func _person(me: Person, p: Person, held: Item) -> Dictionary:
	if p == null or not p.alive:
		return {}
	var out: Dictionary = {}
	if held == null or not World.sim.near(me, p.pos, _reach()) or p.place != me.place:
		out.act = {"text": "%s: talk" % p.name, "own": "talk"}
		return out
	var what: String = Words.plain(held)
	out.act = {"text": "%s: give %s" % [p.name, what], "verb": &"give", "args": {"item": held.id, "to": p.id}, "who": p.name}
	if World.sim.carried(me.id).has(held) and held.def().has("piece_g") and held.amount > float(held.def().piece_g):
		out.act.args["amount"] = float(held.def().piece_g)
	var how: String = ThingFacts.mouth_verb(held)
	if how != "":
		out.other = _mouth(held, how, "%s: %s %s" % [p.name, "feed" if how == "eat" else "hold to the lips:", what], p)
	return out


static func _mouth(i: Item, how: String, text: String, who: Person) -> Dictionary:
	if how == "drink":
		return {"text": text, "verb": &"drink", "args": {"item": i.id, "drinker": who.id}, "who": who.name}
	return {"text": text, "verb": &"eat", "args": {"item": i.id, "share": ThingFacts.helping(i), "eater": who.id}, "who": who.name}


static func _item(me: Person, i: Item, held: Item) -> Dictionary:
	if i == null:
		return {}
	var name: String = Words.thing(i)
	var out: Dictionary = {}
	var sale: Dictionary = ThingFacts.on_sale(i)
	if not sale.is_empty():
		var many: String = Words.amount(i, float(sale.portion))
		var label: String = String(sale.name) + (" " + many if many != "" and many != "1" else "")
		out.act = {"text": "%s, %s: buy" % [label, Words.coins(int(sale.price))], "verb": &"buy", "args": {"item": i.id}}
		out.other = {"text": "%s: take" % label, "verb": &"take", "args": {"item": i.id, "amount": float(sale.portion)}}
		return out
	if ThingFacts.is_vessel(i):
		var into: Dictionary = _into_vessel(i, held)
		if not into.is_empty():
			out.act = into
		if ThingFacts.has_whole_egg(i):
			out.other = {"text": "%s: crack egg" % i.def().name, "verb": &"cook", "args": {"op": "crack", "vessel": i.id}}
		elif held == null and not ThingFacts.lots(i).is_empty():
			out.other = {"text": "%s: stir" % i.def().name, "verb": &"cook", "args": {"op": "stir", "vessel": i.id}}
	elif i.def().has("holds_g") and held != null and held != i:
		out.act = {"text": "%s: put in %s" % [name, Words.plain(held)], "verb": &"put", "args": {"item": held.id, "into": i.id}}
	if not out.has("act"):
		if i.def().get("fixed", false):
			return out
		out.act = {"text": "%s: take" % name, "verb": &"take", "args": {"item": i.id}}
	return out


## What the thing in the hand does to a pot, bowl or board.
static func _into_vessel(to: Item, held: Item) -> Dictionary:
	if held == null or held == to:
		return {}
	var pot: String = to.def().name
	if held.kind == "knife" and ThingFacts.can_cut(to):
		return {"text": "%s: cut %s" % [pot, Words.plain(to)], "verb": &"cook", "args": {"op": "cut", "vessel": to.id}}
	if held.kind == "spoon" and not ThingFacts.lots(to).is_empty():
		return {"text": "%s: stir" % pot, "verb": &"cook", "args": {"op": "stir", "vessel": to.id}}
	if ThingFacts.goes_in_pot(held):
		var much: float = minf(float(held.def().get("portion", held.amount)), held.amount)
		if Ingredients.kinds[held.kind].has("seas"):
			much = minf(float(Ingredients.kinds[held.kind].get("u", much)) * 3.0, held.amount)  # a pinch, not a cupful
		return {"text": "%s: add %s, %s" % [pot, Words.plain(held), Words.amount(held, much)], "verb": &"cook", "args": {"op": "add", "vessel": to.id, "item": held.id, "amount": much}}
	if ThingFacts.is_vessel(held) and not (ThingFacts.lots(held).is_empty() and ThingFacts.water_in(held) < 1.0):
		return {"text": "%s: pour in %s" % [pot, Words.plain(held)], "verb": &"cook", "args": {"op": "pour", "vessel": held.id, "into": to.id, "share": ThingFacts.helping(held)}}
	return {}


static func _fixture(me: Person, t: Dictionary, held: Item) -> Dictionary:
	var sim: Sim = World.sim
	var f: String = t.id
	var name: String = Words.FIXTURES[t.kind]
	var empty: Dictionary = {"text": name, "no": Words.NOTHING.hand}
	if has_kitchen(t):
		return {"act": {"text": "%s: lean in" % name, "own": "kitchen"}}
	match t.kind:
		"stove":
			var state: Dictionary = sim.fixture_state.get(f, {})
			var pot: Item = _in_hands(me, held, ThingFacts.goes_on_stove)
			if pot != null and (pot == held or sim.item(int(state.get("vessel", 0))) == null):
				return {"act": {"text": "Stove: put on %s" % Words.plain(pot), "verb": &"use", "args": {"object": f, "item": pot.id}}}
			var heat: int = int(state.get("heat", 0))
			if heat == 0:
				return {"act": {"text": "%s: light" % name, "verb": &"use", "args": {"object": f, "set": 1}}}
			var so: String = "%s, %s" % [name, Words.HEATS[heat]]
			var up: Dictionary = {"text": "%s: turn up" % so, "verb": &"use", "args": {"object": f, "set": heat + 1}}
			return {"act": up if heat < 3 else {"text": so, "no": Words.NOTHING.highest},
				"other": {"text": "%s: turn %s" % [so, "off" if heat == 1 else "down"], "verb": &"use", "args": {"object": f, "set": heat - 1}}}
		"tap":
			var out: Dictionary = {"other": {"text": "%s: drink" % name, "verb": &"drink", "args": {"object": f}}}
			var into: Item = _in_hands(me, held, ThingFacts.is_vessel)
			if into != null:  # the water runs for as long as the key is held
				var ml: float = ThingFacts.water_in(into)
				out.act = {"text": "%s: fill %s%s" % [name, String(into.def().name).to_lower(), ", %d ml" % roundi(ml) if ml >= 1.0 else ""], "verb": &"use", "args": {"object": f, "item": into.id}, "hold": true}
			else:
				out.act = {"text": "%s: wash" % name, "verb": &"use", "args": {"object": f}}
			return out
		"counter":
			if held != null:
				var top: Vector3 = t.at
				var at: Vector3 = Vector3(clampf(me.pos.x, top.x - 0.75, top.x + 0.75), top.y, top.z)
				return _or_work({"text": "%s: put down %s" % [name, Words.plain(held)], "verb": &"put", "args": {"item": held.id, "pos": at}}, me, t, name)
			return {"act": _work(me, t.place, name)} if t.place == "tea_stall" else {"act": empty}
		"bed": return {"act": {"text": "%s: lie down" % name, "verb": &"sleep", "args": {"object": f}}}
		"desk":
			return {"act": {"text": "%s: be treated, %s" % [name, Words.coins(int(Data.dict("illness").clinic.fee))], "verb": &"visit_clinic", "args": {}}}
		"cabinet", "field": return {"act": _work(me, t.place, name)}
		"stall":
			var shop: String = "shop:" + String(t.place)
			if held != null:
				var much: float = float(held.def().get("portion", held.amount))
				var price: int = (sim.system(&"economy") as Object).call("offer_for", sim, shop, held, much)
				if price > 0:
					return _or_work({"text": "%s: sell %s, %s" % [name, Words.plain(held), Words.coins(price)], "verb": &"sell", "args": {"item": held.id, "shop": shop, "amount": much}}, me, t, name)
				var work: Dictionary = _work(me, t.place, name)
				return {"act": work if not work.has("no") else {"text": name, "no": Words.NO.not_wanted}}
			return {"act": _work(me, t.place, name)}
		"seat": return {"act": {"text": "%s: sit" % name, "verb": &"play", "args": {"kind": "sit", "object": f}}}
		"water":
			if f.ends_with("jetty"):
				return {"act": {"text": "Jetty: fish", "verb": &"play", "args": {"kind": "fish", "object": f}}}
			return {"act": {"text": "%s: swim" % name, "verb": &"play", "args": {"kind": "swim", "object": f}}}
		"ball": return {"act": {"text": "%s: kick" % name, "verb": &"play", "args": {"kind": "ball"}}}
		"door": return {"act": {"text": Words.door(t.place), "own": "door"}}
	return {}


## The picked thing if it will do, else one in the hands that does: both hands may hold a pot while
## something from the bag is picked.
static func _in_hands(me: Person, held: Item, fits: Callable) -> Item:
	if held != null and fits.call(held):
		return held
	for i: Item in World.sim.carried(me.id, "hands"):
		if fits.call(i):
			return i
	return null


## Work stays on the other key where there is some, whatever is in the hand.
static func _or_work(act: Dictionary, me: Person, t: Dictionary, name: String) -> Dictionary:
	var w: Dictionary = _work(me, t.place, name) if t.place in ["market", "tea_stall"] else {"no": ""}
	return {"act": act} if w.has("no") else {"act": act, "other": w}


## True when cooking by hand has its own view here (game/kitchen). Without it the prompts do the work.
static func has_kitchen(t: Dictionary) -> bool:
	return t.place == "home" and t.kind in ["stove", "counter"] and ResourceLoader.exists(KITCHEN)


static func _work(me: Person, place: String, name: String) -> Dictionary:
	var w: Dictionary = ThingFacts.work_at(me, place)
	if w.is_empty():
		return {"text": name, "no": Words.NOTHING.work_none}
	return {"text": "%s: work, %s an hour" % [name, Words.coins(roundi(w.wage))], "verb": &"work", "args": {}}


static func _reach() -> float:
	return float(Data.dict("body").reach_m)
