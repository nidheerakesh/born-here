class_name NpcCare extends RefCounted
## Looking after oneself when ill, and after the people of one's own home:
## the clinic, water by the bed, a bowl held for someone too weak.

static var _d: Dictionary = Data.dict("npc").care


static func options(n: NpcSystem, sim: Sim, p: Person, m: Dictionary, all: Array[Dictionary]) -> void:
	var ill: float = NpcMind.illness(p)
	var open: bool = _clinic_hours(sim, p)
	if ill >= float(_d.clinic_from) and open and p.money >= fee() and p.health > 12.0 and _untreated(sim, p):
		all.append({"do": "clinic", "score": 79.0})
	if ill >= float(_d.rest_from):
		return
	var working: bool = p.activity.get("verb", "") == "work"
	for o: Person in NpcHome.members(sim, p.home):
		if o == p or NpcMind.illness(o) < float(_d.ill_from) or not _knows(p, o):
			continue
		var weak: bool = o.health < float(_d.weak_health) or o.activity.get("verb", "") == "faint"
		if open and o.money < fee() and p.money >= fee() + 20 and o.is_awake() and o.health > 15.0 and _untreated(sim, o) and n.minded(o) and p.place == p.home and o.place == p.home:
			all.append({"do": "escort", "who": o.id, "score": 80.0})
		if o.place != p.home:
			continue
		if o.needs.thirst < (60.0 if weak else 35.0) and NpcHome.empty_vessel(sim, p, ["bowl", "plate"]) != null and NpcMind.ready(sim, m, "water_%d" % o.id):
			all.append({"do": "water", "who": o.id, "score": (88.0 if weak else 62.0) - (25.0 if working else 0.0)})
		if o.needs.hunger < float(_d.feed_below) and o.activity.get("verb", "") != "faint" and NpcMind.ready(sim, m, "feed_%d" % o.id) and NpcHome.meal_seen(n, sim, p, true) != null:
			all.append({"do": "feed", "who": o.id, "score": (86.0 if weak else 68.0) - (20.0 if working else 0.0)})


static func fee() -> int:
	return int(Data.dict("illness").clinic.fee)


static func _knows(p: Person, o: Person) -> bool:
	return not NpcMemory.latest(p, "ill", o.id).is_empty() or p.place == o.place


static func _clinic_hours(sim: Sim, p: Person) -> bool:
	var c: Dictionary = Data.dict("illness").clinic
	var walk_h: float = NpcWalk.metres(p, sim.map.centre(c.place)) * 1.4 / float(Data.dict("body").walk_m_per_min) / 60.0
	return sim.clock.hour() + walk_h > float(c.open) and sim.clock.hour() + walk_h * 1.5 + 0.3 < float(c.close)


static func _untreated(sim: Sim, p: Person) -> bool:
	for c: Dictionary in p.conditions:
		if float(c.severity) >= float(_d.clinic_from) and float(c.treated_until) < sim.clock.t + Clock.per_day():
			return true
	return false


## Going to be treated, alone and with one's own money.
static func clinic(_n: NpcSystem, sim: Sim, p: Person, m: Dictionary, t: Dictionary) -> bool:
	if not NpcWalk.to_fixture(sim, p, "clinic/desk"):
		return true
	var r: Dictionary = sim.submit(p.id, &"visit_clinic", {})
	if r.why == "closed" and int(t.get("waited", 0)) < 8:
		t.waited = int(t.get("waited", 0)) + 1
		NpcMind.wait(sim, m, 8.0)
		return true
	NpcMind.cool(sim, m, "clinic", 60.0 if r.why == "closed" else 600.0)
	return false


## Taking somebody of the home to the clinic and paying for them.
static func escort(n: NpcSystem, sim: Sim, p: Person, m: Dictionary, t: Dictionary) -> bool:
	var o: Person = sim.person(t.who)
	if not t.has("asked"):
		t.asked = true
		t.until = sim.clock.t + float(_d.escort_wait_min) + NpcWalk.metres(p, sim.map.centre("clinic")) / 1.6
		var theirs: Dictionary = n.mind(o)
		theirs.task = {"do": "along", "place": "clinic", "with": p.id, "score": 85.0, "since": sim.clock.t, "until": float(t.until) + 20.0}
		theirs.hold = 0.0
	if not NpcWalk.to_fixture(sim, p, "clinic/desk"):
		return true
	if o.alive and o.place == p.place and sim.near(p, o.pos, 3.8):
		var r: Dictionary = sim.submit(p.id, &"visit_clinic", {})
		if r.ok or r.why in ["no_money", "not_needed"]:
			n.mind(o).task = {}
			NpcMind.cool(sim, m, "escort", 900.0)
			return false
	if sim.clock.t > float(t.until):
		NpcMind.cool(sim, m, "escort", 300.0)
		return false
	NpcMind.wait(sim, m, 2.0)
	return true


## Coming along with someone, to a place or just behind them.
static func along(n: NpcSystem, sim: Sim, p: Person, m: Dictionary, t: Dictionary) -> bool:
	var o: Person = sim.person(t["with"])
	if o == null or not o.alive or sim.clock.t > float(t.until):
		return false
	if t.get("place", "") != "":
		var goal: Vector3 = sim.map.fixtures["clinic/desk"].pos if t.place == "clinic" else sim.map.centre(t.place)
		if NpcWalk.reach(sim, p, goal):
			NpcMind.wait(sim, m, 2.0)
		return true
	if o.place != "street" and (p.place != o.place or not sim.near(p, o.pos, 3.0)) and o.path.is_empty():
		NpcWalk.go(sim, p, NpcWalk.spot(sim, p, o.pos, 1.5))
		return true
	NpcMind.wait(sim, m, 1.0)
	return n.minded(p)


## A bowl of food carried to the bed and given a spoon at a time.
static func feed(n: NpcSystem, sim: Sim, p: Person, m: Dictionary, t: Dictionary) -> bool:
	var o: Person = sim.person(t.who)
	if t.get("done", false) or o == null or not o.alive:
		return NpcMeal.put_back(sim, p, m)
	var bowl: Item = NpcMeal.holds_food(sim, p)
	if bowl == null:
		var pot: Item = NpcHome.meal(n, sim, p, true)
		bowl = NpcMeal.take_bowl(sim, p, m)
		if pot == null or bowl == null:
			return pot != null and NpcHome.empty_vessel(sim, p, ["bowl", "plate"]) != null
		if not NpcWalk.reach(sim, p, sim.item_pos(pot)):
			return true
		var all: Dictionary = sim.system(&"cooking").call("facts", sim, pot)
		sim.submit(p.id, &"cook", {"op": "pour", "vessel": pot.id, "into": bowl.id, "share": clampf(420.0 / all.kcal, 0.05, 1.0)})
		return true
	var f: Dictionary = sim.system(&"cooking").call("facts", sim, bowl)
	if not NpcWalk.reach(sim, p, o.pos):
		return true
	if f.get("temp_c", 0.0) > 60.0:
		NpcMind.wait(sim, m, 2.0)
		return true
	var r: Dictionary = sim.submit(p.id, &"eat", {"item": bowl.id, "eater": o.id, "share": 1.0})
	NpcMind.cool(sim, m, "feed_%d" % o.id, 200.0 if r.ok else 45.0)
	t.done = true
	NpcMind.wait(sim, m, 5.0)
	return true


static func water(_n: NpcSystem, sim: Sim, p: Person, m: Dictionary, t: Dictionary) -> bool:
	var o: Person = sim.person(t.who)
	if t.get("done", false) or o == null or not o.alive:
		return NpcMeal.put_back(sim, p, m)
	var bowl: Item = sim.item(int(t.get("bowl", 0)))
	if bowl == null:
		bowl = NpcMeal.take_bowl(sim, p, m)
		if bowl == null:
			return NpcHome.empty_vessel(sim, p, ["bowl", "plate"]) != null
		if not NpcWalk.to_fixture(sim, p, p.home + "/tap"):
			return true
		sim.submit(p.id, &"use", {"object": p.home + "/tap", "item": bowl.id, "set": float(_d.water_ml)})
		t.bowl = bowl.id
		return true
	if not NpcWalk.reach(sim, p, o.pos):
		return true
	var r: Dictionary = sim.submit(p.id, &"drink", {"item": bowl.id, "drinker": o.id, "ml": 500.0})
	NpcMind.cool(sim, m, "water_%d" % o.id, float(_d.water_every_min) if r.ok else 40.0)
	t.done = true
	NpcMind.wait(sim, m, 3.0)
	return true
