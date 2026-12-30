class_name NpcVisit extends RefCounted
## Going to see people: friends, the ill and the grieving, sometimes with food.

static var _all: Dictionary = Data.dict("npc")
static var _d: Dictionary = _all.care


static func options(n: NpcSystem, sim: Sim, p: Person, m: Dictionary, all: Array[Dictionary]) -> void:
	if p.activity.get("verb", "") == "work" or not sim.clock.between(float(_d.bring_from), 19.0) or NpcMind.illness(p) > 15.0:
		return
	for o: Person in sim.living():
		if o == p or o.home == p.home:
			continue
		var warm: float = NpcMemory.warmth(p, o.id)
		if warm < -10.0:
			continue
		var ill: Dictionary = NpcMemory.latest(p, "ill", o.id)
		var knows: bool = not ill.is_empty() and sim.clock.t - float(ill.t) < 3.0 * Clock.per_day()
		var owed: float = NpcMemory.owes(sim, p, o.id) if knows else 0.0
		if knows and _may_bring(n, sim, p, m, o, warm, owed):
			all.append({"do": "bring", "who": o.id, "score": 56.0 + minf(owed * 0.3, 14.0), "owe": owed > 20.0})
		if not NpcMind.ready(sim, m, "visit_%d" % o.id) or NpcWork.shift_now(sim, o) and not knows:
			continue
		var grieving: bool = warm >= float(_all.relations.warm) and known_loss(sim, p, o) != null
		if warm >= float(_all.relations.warm) or knows and warm > 14.0:
			var score: float = 20.0 + warm * 0.18 + NpcMind.trait_of(p, "social") * 9.0 + (14.0 if knows else 0.0) + (16.0 if grieving else 0.0)
			all.append({"do": "visit", "who": o.id, "score": score + NpcMind.noise(sim)})


## Who brings food to somebody ill outside the family: the kind ones, those who
## are fond of them, and those who have not forgotten a good turn. Not every day.
static func _may_bring(n: NpcSystem, sim: Sim, p: Person, m: Dictionary, o: Person, warm: float, owed: float) -> bool:
	if owed < 20.0 and (NpcMind.trait_of(p, "kind") < float(_d.bring_kind) or warm < 0.0):
		return false
	if not NpcMind.ready(sim, m, "bring_%d" % o.id) or p.money < 40 or sim.clock.hour() > float(_d.bring_to) - 1.0:
		return false
	var lately: int = 0
	for t: float in n.brought.get(o.id, []):
		if sim.clock.t - t < float(_d.bring_days) * Clock.per_day():
			lately += 1
	return lately < int(_d.bring_most) or owed >= 20.0 and lately < int(_d.bring_most) * 2


## Whom this person has lost lately, as far as `p` has heard. Null for nobody.
static func known_loss(sim: Sim, p: Person, o: Person) -> Person:
	for g: Dictionary in p.memories:
		if g.what == "died" and sim.clock.t - float(g.t) < 5.0 * Clock.per_day():
			var dead: Person = sim.person(g.who)
			if dead != null and (dead.home == o.home or NpcMemory.is_family(o, dead.id)):
				return dead
	return null


## Something to eat for somebody ill: bought if there is time, else from the shelf.
static func bring(n: NpcSystem, sim: Sim, p: Person, m: Dictionary, t: Dictionary) -> bool:
	var o: Person = sim.person(t.who)
	if o == null or not o.alive:
		return false
	if not t.has("item"):
		return _get_gift(sim, p, m, t)
	var gift: Item = sim.item(t.item)
	if gift == null:
		return false
	if not NpcWalk.reach(sim, p, o.pos if o.place == o.home and o.path.is_empty() else sim.map.centre(o.home)):
		return true
	if o.place != p.place or not sim.near(p, o.pos, 1.95):
		return _not_there(sim, m, t, "bring_%d" % o.id)
	if not o.is_awake():
		if not t.get("called", false):  # once is enough for a sleeper
			t.called = true
			_call_softly(n, sim, p, o)
		return _not_there(sim, m, t, "bring_%d" % o.id, true)
	var r: Dictionary = sim.submit(p.id, &"give", {"item": gift.id, "to": o.id})
	if r.ok:
		if not n.brought.has(o.id):
			n.brought[o.id] = []
		n.brought[o.id].append(sim.clock.t)
		if n.brought[o.id].size() > 6:
			n.brought[o.id].pop_front()
		NpcTalk.soon(n, sim, p, o, "bring.owe" if t.get("owe", false) else "bring")
		NpcMemory.add(sim, o, "visited", p.id, o.id)
		m.cool.visit = 0.0
	NpcMind.cool(sim, m, "bring_%d" % o.id, 2.6 * Clock.per_day())
	NpcMind.wait(sim, m, 12.0)
	return false


static func _get_gift(sim: Sim, p: Person, m: Dictionary, t: Dictionary) -> bool:
	for i: Item in sim.carried(p.id):
		if _d.bring_g.has(i.kind) and not i.state.get("spoiled", false) and i.amount >= 60.0:
			t.item = i.id
			return true
	for shop: Array in [["shop:tea_stall", "tea_stall", "bun"], ["shop:market", "market", "banana"]]:
		if not NpcShop._far_ok(sim, p, shop[1], shop[0]) or t.get("no_" + shop[1], false):
			continue
		var at: String = "tea_stall/counter" if shop[1] == "tea_stall" else "market/stall_1"
		if not NpcWalk.to_fixture(sim, p, at):
			return true
		t["no_" + shop[1]] = true
		for s: Dictionary in sim.system(&"economy").call("stock", sim, shop[0]):
			if s.kind == shop[2]:
				var r: Dictionary = sim.submit(p.id, &"buy", {"item": s.item, "amount": float(_d.bring_g[s.kind])})
				if r.ok:
					t.item = r.data.item
					return true
		return true
	NpcMind.cool(sim, m, "bring", 300.0)
	return false


## Food in hand and nobody to take it: they sit a while by a sleeper, less long in
## an empty room, and look in again later the same day.
static func _not_there(sim: Sim, m: Dictionary, t: Dictionary, what: String, asleep: bool = false) -> bool:
	t.waited = float(t.get("waited", 0.0)) + 5.0
	NpcMind.wait(sim, m, 5.0)
	if float(t.waited) < float(_d.by_bed_min if asleep else _d.nobody_min):
		return true
	NpcMind.cool(sim, m, what, float(_d.again_min))
	return false


static func _call_softly(n: NpcSystem, sim: Sim, p: Person, o: Person) -> void:
	NpcTalk.soon(n, sim, p, o, "greet.day")


## A call at a friend's house: knock, sit, talk.
static func visit(n: NpcSystem, sim: Sim, p: Person, m: Dictionary, t: Dictionary) -> bool:
	var o: Person = sim.person(t.who)
	if o == null or not o.alive:
		return false
	if not t.has("spot"):
		t.spot = NpcWalk.wander_spot(sim, p, o.home)
	if not t.has("until"):
		if not NpcWalk.go(sim, p, t.spot):
			return true
		t.until = sim.clock.t + sim.rng.randf_range(35.0, 80.0)
		if o.place != p.place:
			t.until = sim.clock.t + 12.0
			NpcMind.cool(sim, m, "visit_%d" % o.id, 300.0)
		else:
			t.met = true
			NpcSenses.look(sim, p, o)
			NpcMind.cool(sim, m, "visit_%d" % o.id, float(_d.visit_every_h) * 60.0 * sim.rng.randf_range(0.7, 1.5))
			if NpcMind.illness(o) > 20.0:
				NpcMemory.add(sim, o, "visited", p.id, o.id)
	if t.get("met", false) and o.place == p.place and not sim.near(p, o.pos, 4.0) and o.path.is_empty():
		NpcWalk.go(sim, p, NpcWalk.spot(sim, p, o.pos, 1.6))
		return true
	NpcMind.wait(sim, m, 3.0)
	return sim.clock.t < float(t.until)
