class_name NpcMeal extends RefCounted
## Eating: a bowl from the pot at home, something from the bag, or a bite bought.

static var _d: Dictionary = Data.dict("npc").needs.eat


static func options(n: NpcSystem, sim: Sim, p: Person, m: Dictionary, all: Array[Dictionary]) -> void:
	var hunger: float = p.needs.hunger
	var ill: bool = NpcMind.illness(p) >= float(Data.dict("npc").care.rest_from)
	if p.place == p.home and hunger < 92.0 and p.activity.is_empty() and NpcMind.ready(sim, m, "scraps"):
		if NpcHome.scraps(sim, p) != null:
			all.append({"do": "scraps", "score": 46.0})
		else:
			NpcMind.cool(sim, m, "scraps", 60.0)
	var limit: float = float(_d.ill) if ill else float(_d.meal) if meal_time(sim) else float(_d.soon)
	if hunger >= limit or p.activity.get("verb", "") == "work" and hunger > 35.0 and not NpcWork.on_break(sim, p):
		return
	var score: float = 57.0 + (limit - hunger) * 0.35
	if hunger < float(_d.must):
		score = 96.0 - hunger * 0.2
	# At home, or on the way there anyway.
	var pot: Item = NpcHome.meal_seen(n, sim, p, ill)
	if pot != null:
		all.append({"do": "eat", "from": "pot", "score": score + 6.0})
		return
	var bite: Dictionary = NpcHome.snack(sim, p)
	if not bite.is_empty():
		var here: bool = sim.item_place(sim.item(bite.item)) == p.place
		all.append({"do": "eat", "from": "bite", "score": score + (0.0 if here or hunger < 40.0 else -12.0)})
	if not ill:
		NpcShop.food_options(sim, p, hunger, score, all)


static func meal_time(sim: Sim) -> bool:
	for w: Array in _d.meals:
		if sim.clock.between(float(w[0]), float(w[1])):
			return true
	return false


## A bowl with food in it that they are carrying.
static func holds_food(sim: Sim, p: Person) -> Item:
	for i: Item in sim.carried(p.id):
		if NpcHome.has_food(i):
			return i
	return null


static func eat(n: NpcSystem, sim: Sim, p: Person, m: Dictionary, t: Dictionary) -> bool:
	if t.from == "bite":
		return _bite(sim, p, m, t)
	if t.get("ate", false):
		return put_back(sim, p, m)
	var bowl: Item = holds_food(sim, p)
	if bowl != null:
		return _spoon(sim, p, m, t, bowl)
	var pot: Item = sim.item(int(t.get("pot", 0)))
	if pot == null:
		pot = NpcHome.meal(n, sim, p)
		if pot == null:
			return false
		t.pot = pot.id
	bowl = take_bowl(sim, p, m)
	if bowl == null:
		if NpcHome.empty_vessel(sim, p, ["bowl", "plate"]) != null:
			return true  # on the way to the shelf
		return _spoon(sim, p, m, t, pot)  # no bowl in the house: straight from the pot
	if not NpcWalk.reach(sim, p, sim.item_pos(pot)):
		return true
	var f: Dictionary = sim.system(&"cooking").call("facts", sim, pot)
	if f.is_empty():
		t.erase("pot")  # somebody took the last of it
		return true
	var want: float = minf(float(_d.want_kcal), maxf((100.0 - float(p.needs.hunger)) * 14.0, 150.0))
	var share: float = clampf(want / f.kcal, 0.05, 1.0)
	if f.kcal * (1.0 - share) < float(Data.dict("npc").home.scraps_kcal):
		share = 1.0  # not worth leaving
	var r: Dictionary = sim.submit(p.id, &"cook", {"op": "pour", "vessel": pot.id, "into": bowl.id, "share": share})
	if not r.ok:
		NpcMind.cool(sim, m, "eat", 20.0)
		return false
	return true


static func _spoon(sim: Sim, p: Person, m: Dictionary, t: Dictionary, from: Item) -> bool:
	if from.where.in != "person" and not NpcWalk.reach(sim, p, sim.item_pos(from)):
		return true
	if not NpcHome.has_food(from):
		return false
	if NpcHome.temp_c(from) > float(_d.cool_c):
		if from.where.in == "person" and not t.has("seat"):
			t.seat = NpcWalk.wander_spot(sim, p, p.place) if p.place != "street" else p.pos
		if t.has("seat") and not NpcWalk.go(sim, p, t.seat):
			return true
		NpcMind.wait(sim, m, 2.0)
		return true
	var f: Dictionary = sim.system(&"cooking").call("facts", sim, from)
	if f.is_empty():
		return false
	var share: float = 1.0 if from.where.in == "person" else minf(1.0, float(_d.want_kcal) / f.kcal)
	var r: Dictionary = sim.submit(p.id, &"eat", {"item": from.id, "share": share})
	if r.ok:
		m.eaten = sim.clock.t
		t.ate = true
		var cook: Person = sim.person(from.state.get("by", 0))
		if cook != null and cook != p and f.taste > 82.0 and sim.rng.randf() < 0.3:
			NpcMemory.add(sim, p, "good_meal", cook.id, p.id, String(f.name).to_lower())
	else:
		NpcMind.cool(sim, m, "eat", 30.0)
		t.ate = true
	NpcMind.wait(sim, m, 6.0)
	return true


## A clean bowl in the hand, or null while they walk to it or have none.
static func take_bowl(sim: Sim, p: Person, m: Dictionary) -> Item:
	for i: Item in sim.carried(p.id):
		if i.kind in ["bowl", "plate"] and not NpcHome.has_food(i):
			return i
	var bowl: Item = NpcHome.empty_vessel(sim, p, ["bowl", "plate"])
	if bowl == null or not NpcWalk.reach(sim, p, sim.item_pos(bowl)):
		return null
	var r: Dictionary = sim.submit(p.id, &"take", {"item": bowl.id})
	if not r.ok:
		drop_things(sim, p, m)
		return null
	return bowl


## Back on the shelf with what was used.
static func put_back(sim: Sim, p: Person, m: Dictionary) -> bool:
	var held: Array[Item] = sim.carried(p.id, "hands")
	if held.is_empty() or p.place != p.home:
		return false
	var shelf: Item = NpcHome.shelf(sim, p.home)
	if shelf == null:
		drop_things(sim, p, m)
		return false
	if not NpcWalk.reach(sim, p, sim.item_pos(shelf)):
		return true
	for i: Item in held:
		if not sim.submit(p.id, &"put", {"item": i.id, "into": shelf.id}).ok:
			sim.submit(p.id, &"put", {"item": i.id})
	return false


## Hands full: whatever is in them goes down here.
static func drop_things(sim: Sim, p: Person, _m: Dictionary) -> void:
	for i: Item in sim.carried(p.id, "hands"):
		sim.submit(p.id, &"put", {"item": i.id})


## Finishing what is left in a pot or a bowl, so it can be used again.
static func scraps(sim: Sim, p: Person, m: Dictionary) -> bool:
	var i: Item = NpcHome.scraps(sim, p)
	if i == null:
		return put_back(sim, p, m)
	if i.where.in != "person" and not NpcWalk.reach(sim, p, sim.item_pos(i)):
		return true
	if NpcHome.temp_c(i) > float(_d.cool_c):
		NpcMind.wait(sim, m, 2.0)
		return true
	if not sim.submit(p.id, &"eat", {"item": i.id, "share": 1.0}).ok:
		NpcMind.cool(sim, m, "scraps", 200.0)
		return false
	NpcMind.wait(sim, m, 1.0)
	return true


static func _bite(sim: Sim, p: Person, m: Dictionary, t: Dictionary) -> bool:
	var bite: Dictionary = NpcHome.snack(sim, p)
	if bite.is_empty():
		return false
	var i: Item = sim.item(bite.item)
	if i.where.in != "person" and not NpcWalk.reach(sim, p, sim.item_pos(i)):
		return true
	var r: Dictionary = sim.submit(p.id, &"eat", {"item": i.id, "share": minf(1.0, float(bite.grams) / i.amount)})
	if not r.ok:
		NpcMind.cool(sim, m, "eat", 30.0)
		return false
	m.eaten = sim.clock.t
	t.bites = int(t.get("bites", 0)) + 1
	NpcMind.wait(sim, m, 5.0)
	return float(p.needs.hunger) < 70.0 and int(t.bites) < 3
