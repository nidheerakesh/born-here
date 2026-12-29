extends RefCounted
## Picking up, putting down and handing over.

const Stacks: GDScript = preload("res://sim/economy/stacks.gd")
const Shops: GDScript = preload("res://sim/economy/shops.gd")


static func take(sim: Sim, p: Person, args: Dictionary) -> Dictionary:
	var i: Item = sim.item(args.item)
	var slot: String = args.get("slot", "hands")
	if slot not in ["hands", "bag"] or float(args.get("amount", 1.0)) <= 0.0:
		return SimSystem.fail("bad_args")
	if i == null:
		return SimSystem.fail("no_such_item")
	if not sim.can_reach(p, i):
		return SimSystem.fail("too_far")
	if i.def().get("fixed", false):
		return SimSystem.fail("fixed")
	if Stacks.would_spill(sim, i):
		slot = "hands"  # a pot of curry does not go in a bag
	var where: Dictionary = Sim.in_hands(p) if slot == "hands" else Sim.in_bag(p)
	var amount: float = Stacks.portion(i, args.get("amount", i.amount))
	if i.where == where:
		return SimSystem.done({"item": i.id, "amount": i.amount, "slot": slot})
	var why: String = Stacks.room(sim, i, amount, where, p.key() if i.owner == "" else i.owner)
	if why != "":
		return SimSystem.fail(why)
	var had: bool = Stacks.has(sim, p, i)
	var stolen: Item = null if had else _not_theirs(sim, p, i)
	var whose: String = stolen.owner if stolen != null else ""
	var kind: String = i.kind
	var part: Item = Stacks.detach(sim, i, amount)
	if part.owner == "":
		part.owner = p.key()
	part = Stacks.settle(sim, part, where)
	sim.emit_event(&"took", p.id, {"item": part.id, "kind": kind, "amount": amount, "to": slot})
	if stolen != null:
		var inside: bool = stolen != i
		_tell_theft(sim, p, stolen if inside else part, stolen.amount if inside else amount, whose, [p.place])
	return SimSystem.done({"item": part.id, "amount": amount, "slot": slot})


## The first thing here that is not theirs to take, or null. Staff may handle the
## tools of the place while they work, but nothing that is for sale. Those tools
## are marked, and carrying one out of the door is theft (see left_place).
static func _not_theirs(sim: Sim, p: Person, i: Item) -> Item:
	for o: Item in Stacks.with_contents(sim, i):
		if Stacks.may_have(sim, p, o.owner):
			continue
		if not _works_with(sim, p, o):
			return o
		o.state["lent"] = Data.dict("jobs")[p.job].place
	return null


static func _works_with(sim: Sim, p: Person, i: Item) -> bool:
	return Stacks.is_count(i) and p.job != "" and p.activity.get("verb", "") == "work" and Data.dict("jobs")[p.job].payer == i.owner and not Shops.on_sale(sim, i)


static func _tell_theft(sim: Sim, p: Person, i: Item, amount: float, owner: String, places: Array) -> void:
	var saw: Array[int] = []
	for w: Person in sim.living():
		if w != p and w.is_awake() and w.place in places and sim.near(w, p.pos, float(Data.dict("body").see_m)):
			saw.append(w.id)
	sim.emit_event(&"theft", p.id, {"item": i.id, "kind": i.kind, "amount": amount, "owner": owner, "seen_by": saw})


## Walking out with a tool of the workplace. Those inside and outside may see it.
static func left_place(sim: Sim, p: Person, from: String) -> void:
	for held: Item in sim.carried(p.id):
		for i: Item in Stacks.with_contents(sim, held):
			if i.state.get("lent", "") == from:
				i.state.erase("lent")
				_tell_theft(sim, p, i, i.amount, i.owner, [from, p.place])


## Someone who is carried away to be nursed leaves the tools of the place there.
static func leave_tools(sim: Sim, p: Person) -> void:
	for held: Item in sim.carried(p.id):
		for i: Item in Stacks.with_contents(sim, held):
			var from: String = i.state.get("lent", "")
			if from != "":
				i.state.erase("lent")
				sim.move_item(i, Sim.at_place(from, sim.map.centre(from)))


static func put(sim: Sim, p: Person, args: Dictionary) -> Dictionary:
	var i: Item = sim.item(args.item)
	if float(args.get("amount", 1.0)) <= 0.0:
		return SimSystem.fail("bad_args")
	if i == null or not Stacks.has(sim, p, i):
		return SimSystem.fail("not_carrying")
	var where: Dictionary
	if args.has("into"):
		var box: Item = sim.item(args.into)
		if box == null:
			return SimSystem.fail("no_such_item")
		if not sim.can_reach(p, box):
			return SimSystem.fail("too_far")
		where = Sim.in_item(box)
	else:
		var pos: Vector3 = args.get("pos", p.pos)
		pos.y = clampf(pos.y, 0.0, float(Stacks.rules().max_height_m))
		if not sim.near(p, pos, float(Data.dict("body").reach_m)) or sim.map.place_at(pos) != p.place or args.get("place", p.place) != p.place:
			return SimSystem.fail("too_far")
		where = Sim.at_place(p.place, pos)
	var amount: float = Stacks.portion(i, args.get("amount", i.amount))
	var why: String = Stacks.room(sim, i, amount, where)
	if why != "":
		return SimSystem.fail(why)
	var kind: String = i.kind
	var part: Item = Stacks.settle(sim, Stacks.detach(sim, i, amount), where)
	if not Stacks.has(sim, p, part):
		for o: Item in Stacks.with_contents(sim, part):
			o.state.erase("lent")
	sim.emit_event(&"put", p.id, {"item": part.id, "kind": kind, "amount": amount, "to": args.get("into", 0)})
	return SimSystem.done({"item": part.id, "amount": amount})


static func give(sim: Sim, p: Person, args: Dictionary) -> Dictionary:
	var i: Item = sim.item(args.item)
	var to: Person = sim.person(args.to)
	if float(args.get("amount", 1.0)) <= 0.0:
		return SimSystem.fail("bad_args")
	if to == null:
		return SimSystem.fail("no_such_person")
	if i == null or not Stacks.has(sim, p, i):
		return SimSystem.fail("not_carrying")
	if to == p:
		return SimSystem.fail("cannot")
	if to.place != p.place or not sim.near(p, to.pos, float(Data.dict("body").reach_m)):
		return SimSystem.fail("too_far")
	if not to.alive:
		return SimSystem.fail("dead")
	if not to.is_awake():
		return SimSystem.fail("asleep")
	var amount: float = Stacks.portion(i, args.get("amount", i.amount))
	# You cannot give away what was never yours: stolen things stay stolen.
	var owner: String = to.key() if Stacks.may_have(sim, p, i.owner) else i.owner
	var where: Dictionary = Sim.in_hands(to)
	if Stacks.room(sim, i, amount, where, owner) != "":
		where = Sim.in_bag(to)
		if Stacks.room(sim, i, amount, where, owner) != "":
			return SimSystem.fail("too_heavy")
	var kind: String = i.kind
	var part: Item = Stacks.detach(sim, i, amount)
	part.owner = owner
	for o: Item in Stacks.with_contents(sim, part):
		if o != part and Stacks.may_have(sim, p, o.owner):
			o.owner = to.key()
	part = Stacks.settle(sim, part, where)
	sim.emit_event(&"gave", p.id, {"item": part.id, "kind": kind, "amount": amount, "to": to.id})
	return SimSystem.done({"item": part.id, "amount": amount})


## What the dead owned goes to `heir`, or to nobody. They let go of what they held.
static func died(sim: Sim, p: Person, heir: Person) -> void:
	for i: Item in sim.items.values():
		if i.owner == p.key():
			i.owner = heir.key() if heir != null else ""
	for i: Item in sim.carried(p.id):
		Stacks.settle(sim, i, Sim.at_place(p.place, p.pos))
