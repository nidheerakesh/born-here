extends RefCounted
## Small helpers for stacks, weights and room. Everything here is a plain function.

## Rounding error, not a rule: amounts closer than this are the same.
const EPS: float = 0.001


static func rules() -> Dictionary:
	return Data.dict("shops").carry


static func is_count(i: Item) -> bool:
	return i.def().get("unit", "g") == "count"


## How much really moves when someone asks for `asked`. Things that come in
## pieces move in whole pieces, and whatever is there is the most you can get.
static func portion(i: Item, asked: float) -> float:
	var least: float = rules().least
	if is_count(i) or asked >= i.amount - least:
		return i.amount
	var piece: float = i.def().get("piece_g", 0.0)
	var a: float = maxf(roundf(asked / piece), 1.0) * piece if piece > 0.0 else maxf(asked, least)
	return a if a < i.amount - least else i.amount  # no crumbs are left behind


## The usual amount someone buys or picks when they do not say.
static func usual(i: Item) -> float:
	return i.def().get("portion", i.amount)


## Weight of the food inside a pot or bowl.
static func food_in(i: Item) -> float:
	var v: Dictionary = i.state.get("vessel", {})
	if v.is_empty():
		return 0.0
	var sum: float = float(v.get("water", 0.0)) + float(v.get("oil", 0.0))
	for lot: Dictionary in v.get("items", []):
		sum += float(lot.get("g", 0.0)) * (1.0 + float(lot.get("hyd", 0.0)))
	return sum


## A pot of soup, or a basket with one in it: something that has to stay upright.
static func would_spill(sim: Sim, i: Item) -> bool:
	if has_food(i):
		return true
	return i.def().has("holds_g") and sim.contents(i.id).any(func(o: Item) -> bool: return would_spill(sim, o))


static func has_food(i: Item) -> bool:
	return i.state.has("vessel") and food_in(i) > float(rules().clean_g)


## The thing itself and everything packed in it, however deep.
static func with_contents(sim: Sim, i: Item) -> Array[Item]:
	var out: Array[Item] = [i]
	if i.def().has("holds_g"):
		for o: Item in sim.contents(i.id):
			out.append_array(with_contents(sim, o))
	return out


## Everything counts: the thing, the food cooked in it and all it holds.
static func weight(sim: Sim, i: Item) -> float:
	var d: Dictionary = i.def()
	var sum: float = i.amount if d.unit != "count" else i.amount * float(d.get("weight_g", 0.0))
	if i.state.has("vessel"):
		sum += food_in(i)
	if d.has("holds_g"):
		sum += load_in(sim, i)
	return sum


static func load_in(sim: Sim, box: Item) -> float:
	return _sum(sim, sim.contents(box.id))


static func load_on(sim: Sim, p: Person, slot: String) -> float:
	return _sum(sim, sim.carried(p.id, slot))


static func _sum(sim: Sim, things: Array[Item]) -> float:
	var sum: float = 0.0
	var defs: Dictionary = Data.dict("items")
	for i: Item in things:  # most things are plain, and only a few hold others
		var d: Dictionary = defs[i.kind]
		if d.has("holds_g") or i.state.has("vessel"):
			sum += weight(sim, i)
		else:
			sum += i.amount if d.unit != "count" else i.amount * float(d.get("weight_g", 0.0))
	return sum


## True when this person has it, even at the bottom of a basket they carry.
static func has(sim: Sim, p: Person, i: Item) -> bool:
	var w: Dictionary = _top(sim, i.where)
	return w.in == "person" and w.id == p.id


static func _top(sim: Sim, where: Dictionary) -> Dictionary:
	var w: Dictionary = where
	while w.in == "item":
		w = sim.item(w.id).where
	return w


static func is_inside(sim: Sim, i: Item, box: Item) -> bool:
	var w: Dictionary = i.where
	while w.in == "item":
		if w.id == box.id:
			return true
		w = sim.item(w.id).where
	return false


## People who live together share what they own. Nobody's things are everybody's.
static func may_have(sim: Sim, p: Person, owner: String) -> bool:
	if owner == "" or owner == p.key():
		return true
	if not owner.begins_with("p:"):
		return false
	var o: Person = sim.person(int(owner.substr(2)))
	return o != null and o.home == p.home


## "" when `amount` of a thing may go there, else the reason it may not.
## `owner` is whose it will be, when that changes on the way.
static func room(sim: Sim, i: Item, amount: float, where: Dictionary, owner: String = "") -> String:
	var w: float = amount if amount < i.amount else weight(sim, i)
	var at: Dictionary = where
	while at.in == "item":
		var box: Item = sim.item(at.id)
		if not box.def().has("holds_g") or box == i or is_inside(sim, box, i):
			return "cannot"
		if not is_inside(sim, i, box) and load_in(sim, box) + w > float(box.def().holds_g) + EPS:
			return "full"
		at = box.where
	if at.in != "person":
		return ""
	if at.slot == "bag" and would_spill(sim, i):
		return "cannot"
	var p: Person = sim.person(at.id)
	var from: Dictionary = _top(sim, i.where)
	var same_slot: bool = from.in == "person" and from.id == p.id and from.slot == at.slot
	if not same_slot and load_on(sim, p, at.slot) + w > float(rules()[at.slot + "_g"]) + EPS:
		return "too_heavy"
	if where.in == "person" and at.slot == "hands" and partner(sim, i, where, owner) == null:
		var used: int = int(i.def().get("hands", 1))
		for held: Item in sim.carried(p.id, "hands"):
			if held != i:
				used += int(held.def().get("hands", 1))
		if used > int(rules().hand_slots):
			return "hands_full"
	return ""


## A stack already there that this one would join, or null.
static func partner(sim: Sim, i: Item, where: Dictionary, owner: String) -> Item:
	if is_count(i):
		return null
	var whose: String = owner if owner != "" else i.owner
	for o: Item in _there(sim, where):
		if o != i and o.kind == i.kind and o.owner == whose and alike(o, i):
			return o
	return null


static func _there(sim: Sim, where: Dictionary) -> Array[Item]:
	match where.in:
		"person": return sim.carried(where.id, where.slot)
		"item": return sim.contents(where.id)
	var pile: float = rules().pile_m
	return sim.lying_in(where.place).filter(func(o: Item) -> bool: return (o.where.pos as Vector3).distance_to(where.pos) <= pile)


## Same freshness, and nothing else different about them.
static func alike(a: Item, b: Item) -> bool:
	if a.state == b.state:
		return true
	if absf(fresh(a) - fresh(b)) > float(Data.dict("shops").spoil.merge_within):
		return false
	for one: Array in [[a.state, b.state], [b.state, a.state]]:
		for key: String in one[0]:
			if key != "fresh" and (not one[1].has(key) or one[1][key] != one[0][key]):
				return false
	return true


static func fresh(i: Item) -> float:
	return i.state.get("fresh", 1.0)


## Takes `amount` off a stack as its own thing. The whole stack stays itself.
static func detach(sim: Sim, i: Item, amount: float) -> Item:
	return sim.split_item(i, amount) if amount < i.amount else i


## Moves a thing and joins it to a stack like it. Returns the thing that is there now.
static func settle(sim: Sim, i: Item, where: Dictionary) -> Item:
	var o: Item = partner(sim, i, where, "")
	if o == null:
		sim.move_item(i, where)
		return i
	if fresh(o) != fresh(i):
		o.state["fresh"] = (fresh(o) * o.amount + fresh(i) * i.amount) / (o.amount + i.amount)
	sim.merge_items(o, i)
	return o
