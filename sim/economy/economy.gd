extends SimSystem
## STUB. Things, shops, money and work. Moves whole items only.


func verbs() -> Array[StringName]:
	return [&"take", &"put", &"give", &"buy", &"sell", &"work"]


func apply(sim: Sim, actor: Person, verb: StringName, args: Dictionary) -> Dictionary:
	if verb == &"work":
		if actor.job == "":
			return fail("no_job")
		actor.activity = {} if args.get("stop", false) else {"verb": "work", "since": sim.clock.t}
		return done()
	var i: Item = sim.item(args.item)
	if i == null:
		return fail("no_such_item")
	if not sim.can_reach(actor, i):
		return fail("too_far")
	match verb:
		&"take":
			sim.move_item(i, Sim.in_hands(actor))
		&"put":
			var into: Item = sim.item(args.get("into", 0))
			sim.move_item(i, Sim.in_item(into) if into else Sim.at_place(actor.place, args.get("pos", actor.pos)))
		&"give":
			var to: Person = sim.person(args.to)
			if to == null or not sim.near(actor, to.pos, float(Data.dict("body").reach_m)):
				return fail("too_far")
			sim.move_item(i, Sim.in_hands(to))
			i.owner = to.key()
			sim.emit_event(&"gave", actor.id, {"to": to.id, "item": i.id, "kind": i.kind})
		&"buy":
			var unit: Dictionary = i.def()
			var amount: float = minf(args.get("amount", unit.get("piece_g", 100.0)), i.amount)
			var price: int = maxi(1, roundi(amount * float(Data.dict("prices").get(i.kind, {"per_g": 1.0}).per_g)))
			if not i.owner.begins_with("shop:"):
				return fail("not_for_sale")
			if not sim.pay(actor.key(), i.owner, price, "buy " + i.kind):
				return fail("no_money")
			var part: Item = sim.split_item(i, amount) if amount < i.amount else i
			part.owner = actor.key()
			sim.move_item(part, Sim.in_bag(actor))
			return done({"item": part.id, "price": price})
		&"sell":
			return fail("not_wanted")
	return done({"item": i.id})
