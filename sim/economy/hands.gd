extends RefCounted
## Picking up, putting down and handing over.

const Stacks: GDScript = preload("res://sim/economy/stacks.gd")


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
	if Stacks.food_in(i) > 0.5:
		slot = "hands"  # a pot of curry does not go in a bag
	var where: Dictionary = Sim.in_hands(p) if slot == "hands" else Sim.in_bag(p)
	var amount: float = Stacks.portion(i, args.get("amount", i.amount))
	if i.where == where:
		return SimSystem.done({"item": i.id, "amount": i.amount, "slot": slot})
	var why: String = Stacks.room(sim, i, amount, where, p.key() if i.owner == "" else i.owner)
	if why != "":
		return SimSystem.fail(why)
	var had: bool = Stacks.has(sim, p, i)
	var whose: String = i.owner
	var kind: String = i.kind
	var part: Item = Stacks.detach(sim, i, amount)
	if whose == "":
		part.owner = p.key()
	part = Stacks.settle(sim, part, where)
	sim.emit_event(&"took", p.id, {"item": part.id, "kind": kind, "amount": amount, "to": slot})
	if not had and not Stacks.may_have(sim, p, whose) and not _works_with(p, whose, part):
		var saw: Array[int] = []
		for w: Person in sim.witnesses(p):
			saw.append(w.id)
		sim.emit_event(&"theft", p.id, {"item": part.id, "kind": kind, "amount": amount, "owner": whose, "seen_by": saw})
	return SimSystem.done({"item": part.id, "amount": amount, "slot": slot})


## Someone at work may handle the pots and tools of the place, but not its goods.
static func _works_with(p: Person, owner: String, i: Item) -> bool:
	return Stacks.is_count(i) and p.job != "" and p.activity.get("verb", "") == "work" and Data.dict("jobs")[p.job].payer == owner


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
		if Stacks.food_in(i) > 0.5 or Stacks.room(sim, i, amount, where, owner) != "":
			return SimSystem.fail("too_heavy")
	var kind: String = i.kind
	var part: Item = Stacks.detach(sim, i, amount)
	part.owner = owner
	part = Stacks.settle(sim, part, where)
	sim.emit_event(&"gave", p.id, {"item": part.id, "kind": kind, "amount": amount, "to": to.id})
	return SimSystem.done({"item": part.id, "amount": amount})


## The dead let go of what they held, so it is not lost with them.
static func drop_all(sim: Sim, p: Person) -> void:
	for i: Item in sim.carried(p.id):
		Stacks.settle(sim, i, Sim.at_place(p.place, p.pos))
