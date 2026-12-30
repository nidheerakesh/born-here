class_name NpcCook extends RefCounted
## Cooking a real meal at home, one movement at a time, by the same rules as
## everybody: fetch the pot and the food, fill it at the tap, cut, light, stir,
## look whether it is done, turn the stove off, put things away.

static var _all: Dictionary = Data.dict("npc")
static var _d: Dictionary = _all.cook


static func options(n: NpcSystem, sim: Sim, p: Person, m: Dictionary, all: Array[Dictionary]) -> void:
	var stove: String = p.home + "/stove"
	var h: Dictionary = n.home_of(p.home)
	if p.place == p.home and int(sim.fixture_state.get(stove, {}).get("heat", 0)) > 0 and not _claimed(sim, h):
		all.append({"do": "stove", "score": 90.0})
	if p.is_child() or _claimed(sim, h) or p.activity.get("verb", "") == "work" or not NpcMind.ready(sim, m, "cook"):
		return
	var ill: bool = false
	var hungry: float = 0.0
	for o: Person in NpcHome.members(sim, p.home):
		ill = ill or NpcMind.illness(o) >= float(_all.care.ill_from)
		hungry += clampf((85.0 - float(o.needs.hunger)) / 45.0, 0.0, 1.5)
	var evening: bool = sim.clock.between(16.0, 20.5)
	var time: bool = evening or sim.clock.between(6.0, 8.5) or sim.clock.between(11.0, 13.5)
	if hungry < 0.4 or not (time or ill or float(p.needs.hunger) < 35.0) or sim.clock.t > float(m.bed_at) - 45.0 and float(p.needs.hunger) > 25.0:
		return
	if NpcHome.meal_seen(n, sim, p) != null:
		return
	var score: float = 54.0 + minf(hungry * 5.0, 14.0) + (6.0 if evening else 0.0) + (12.0 if ill else 0.0)
	all.append({"do": "cook", "score": score + NpcMind.noise(sim) * 0.5})


static func _claimed(sim: Sim, h: Dictionary) -> bool:
	return float(h.cook.get("until", 0.0)) > sim.clock.t


static func stove_off(_n: NpcSystem, sim: Sim, p: Person, _m: Dictionary, _t: Dictionary) -> bool:
	if not NpcWalk.to_fixture(sim, p, p.home + "/stove"):
		return true
	sim.submit(p.id, &"use", {"object": p.home + "/stove", "set": 0})
	return false


static func cook(n: NpcSystem, sim: Sim, p: Person, m: Dictionary, t: Dictionary) -> bool:
	if p.place != p.home:
		NpcWalk.reach(sim, p, sim.map.fixtures[p.home + "/counter"].pos)
		return true
	var go_on: bool = true
	match t.get("stage", ""):
		"": go_on = _decide(n, sim, p, m, t)
		"fetch": go_on = _fetch(sim, p, m, t)
		"fill": go_on = _fill(sim, p, t)
		"prepare": go_on = _prepare(sim, p, m, t)
		"tend": go_on = _tend(n, sim, p, m, t)
		"tidy": go_on = _tidy(sim, p, m, t)
	if not go_on and t.get("stage", "") != "tidy":
		NpcMind.cool(sim, m, "cook", 240.0 if t.has("nothing") else 45.0)
		var h: Dictionary = n.home_of(p.home)
		if h.cook.get("by", 0) == p.id:
			h.cook = {}
	return go_on


## What there is decides what is cooked, and nobody wants the same thing two days running.
static func _decide(n: NpcSystem, sim: Sim, p: Person, m: Dictionary, t: Dictionary) -> bool:
	var h: Dictionary = n.home_of(p.home)
	if _claimed(sim, h):
		return false
	var have: Dictionary = NpcHome.stock(sim, p)
	var heads: int = 0
	var ill: bool = false
	for o: Person in NpcHome.members(sim, p.home):
		heads += 1
		ill = ill or NpcMind.illness(o) >= float(_all.care.ill_from)
	var hurry: bool = sim.clock.hour() < 10.0
	var serves: int = clampi(heads if hurry and not ill else heads * 2, 2, int(_all.home.serves_most))
	serves = maxi(serves, heads)
	var best: String = ""
	var most: float = 0.0
	for name: String in _all.recipes:
		var r: Dictionary = _all.recipes[name]
		var vessel: Item = NpcHome.empty_vessel(sim, p, [r["in"]])
		var limit: int = int(r.get("serves_most", serves))
		if vessel == null and r["in"] == "pot":  # a pan does for a small one
			vessel = NpcHome.empty_vessel(sim, p, ["pan"])
			limit = int(_d.pan_serves)
		if vessel == null:
			continue
		var can: int = _serves(r, have, mini(serves, limit))
		if can < 1:
			continue
		var worth: float = 10.0 + sim.rng.randf_range(0.0, 6.0) + float(r.get("treat", 0)) * 2.0 - (serves - can) * 2.5
		if r.has("gentle"):
			worth += 30.0 if ill else -9.0
		if r.has("quick"):
			worth += 7.0 if hurry else -5.0
		for dish: Dictionary in h.dishes:
			if dish.name == name and sim.clock.t - float(dish.t) < float(_all.home.same_dish_h) * 60.0 and not (ill and r.has("gentle")):
				worth -= 6.0
		if worth > most:
			most = worth
			best = name
			t.pot = vessel.id
			t.serves = can
	if best == "":
		t.nothing = true
		return false
	var row: Dictionary = _all.recipes[best]
	t.dish = best
	t.add = {}
	for kind: String in row.add:
		t.add[kind] = _portion(kind, float(row.add[kind]) * int(t.serves))
	h.cook = {"by": p.id, "until": sim.clock.t + float(_all.home.claim_min), "vessel": t.pot}
	h.dishes.append({"name": best, "t": sim.clock.t})
	if h.dishes.size() > 6:
		h.dishes.pop_front()
	NpcMeal.drop_things(sim, p, m)
	t.stage = "fetch"
	return true


## How many servings of a dish there is food for.
static func _serves(r: Dictionary, have: Dictionary, want: int) -> int:
	for count: int in range(want, 0, -1):
		var enough: bool = true
		for kind: String in r.add:
			if float(have.get(kind, 0.0)) < _portion(kind, float(r.add[kind]) * count) * 0.6 and kind not in ["turmeric", "chilli", "garlic", "coriander"]:
				enough = false
				break
		if enough:
			return count
	return 0


## Whole onions and whole eggs.
static func _portion(kind: String, grams: float) -> float:
	var piece: float = float(Data.dict("items")[kind].get("piece_g", 0.0))
	return maxf(roundf(grams / piece), 1.0) * piece if piece > 0.0 else grams


## Pot in the hands, board and food in the bag. A few things a minute.
static func _fetch(sim: Sim, p: Person, m: Dictionary, t: Dictionary) -> bool:
	var pot: Item = sim.item(t.pot)
	if pot == null or NpcHome.has_food(pot):
		return false
	for part: int in 3:
		var next: Item = null
		var amount: float = 0.0
		for kind: String in t.add:
			var got: float = _in_bag(sim, p, kind)
			if got < float(t.add[kind]) - 0.5:
				next = _at_home(sim, p, kind)
				amount = float(t.add[kind]) - got
				if next != null:
					break
		if next == null and not t.has("board") and _all.recipes[t.dish].has("cut"):
			next = _at_home(sim, p, "board")
			t.board = next.id if next != null else 0
			amount = 1.0
		if next == null:
			if pot.where.in != "person":
				if not NpcWalk.reach(sim, p, sim.item_pos(pot)):
					return true
				if not sim.submit(p.id, &"take", {"item": pot.id}).ok:
					NpcMeal.drop_things(sim, p, m)
					t.tries = int(t.get("tries", 0)) + 1
					return int(t.tries) < 4
			t.stage = "fill" if float(_all.recipes[t.dish].water) > 0.0 else "prepare"
			return true
		if not NpcWalk.reach(sim, p, sim.item_pos(next)):
			if next.kind == "board":
				t.erase("board")
			return true
		if not sim.submit(p.id, &"take", {"item": next.id, "amount": amount, "slot": "bag"}).ok:
			if next.kind == "board":
				t.board = 0
			else:
				t.add.erase(next.kind)
	return true


static func _in_bag(sim: Sim, p: Person, kind: String) -> float:
	var sum: float = 0.0
	for i: Item in sim.carried(p.id):
		if i.kind == kind and not i.state.get("spoiled", false):
			sum += i.amount
	return sum


## Good food that lies at home and is not in anybody's bag. Boards must be clean.
static func _at_home(sim: Sim, p: Person, kind: String) -> Item:
	for i: Item in NpcHome.things(sim, p):
		if i.kind == kind and i.where.in != "person" and not i.state.get("spoiled", false) and not NpcHome.has_food(i):
			return i
	return null


static func _fill(sim: Sim, p: Person, t: Dictionary) -> bool:
	var tap: String = p.home + "/tap"
	if not NpcWalk.to_fixture(sim, p, tap):
		return true
	var r: Dictionary = sim.submit(p.id, &"use", {"object": tap, "item": int(t.pot), "set": float(_all.recipes[t.dish].water) * int(t.serves)})
	t.stage = "prepare"
	return r.ok


## At the stove: the pot goes on, still cold, and everything goes in.
static func _prepare(sim: Sim, p: Person, m: Dictionary, t: Dictionary) -> bool:
	var stove: String = p.home + "/stove"
	if not NpcWalk.to_fixture(sim, p, stove):
		return true
	var pot: Item = sim.item(t.pot)
	if pot == null:
		return false
	if not t.has("on"):
		var r: Dictionary = sim.submit(p.id, &"use", {"object": stove, "item": pot.id, "set": 0})
		if not r.ok:
			return _clear_stove(sim, p, m, t, stove)
		t.on = true
		return true
	var cuts: Array = _all.recipes[t.dish].get("cut", [])
	var board: Item = sim.item(int(t.get("board", 0)))
	for kind: String in t.add.keys():
		var i: Item = _carried(sim, p, kind)
		if i == null:
			t.add.erase(kind)
			continue
		var to: Item = board if board != null and kind in cuts and sim.can_reach(p, board) else pot
		sim.submit(p.id, &"cook", {"op": "add", "vessel": to.id, "item": i.id, "amount": float(t.add[kind])})
		t.add.erase(kind)
		if to == board:
			for n: int in 2:
				sim.submit(p.id, &"cook", {"op": "cut", "vessel": board.id})
			sim.submit(p.id, &"cook", {"op": "pour", "vessel": board.id, "into": pot.id})
		NpcMind.wait(sim, m, 1.0)
		return true
	if board == null and not cuts.is_empty():
		for n: int in 2:
			sim.submit(p.id, &"cook", {"op": "cut", "vessel": pot.id})
	if not _wet(t):
		sim.submit(p.id, &"cook", {"op": "crack", "vessel": pot.id})
		sim.submit(p.id, &"cook", {"op": "stir", "vessel": pot.id})
	if not NpcHome.has_food(pot):
		t.stage = "tidy"
		return true
	sim.submit(p.id, &"use", {"object": stove, "set": int(_all.recipes[t.dish].heat)})
	t.lit = sim.clock.t
	t.stage = "tend"
	return true


static func _carried(sim: Sim, p: Person, kind: String) -> Item:
	for i: Item in sim.carried(p.id):
		if i.kind == kind and not i.state.get("spoiled", false):
			return i
	return null


## Something else stands on the stove: it goes on the shelf first.
static func _clear_stove(sim: Sim, p: Person, _m: Dictionary, t: Dictionary, stove: String) -> bool:
	t.tries = int(t.get("tries", 0)) + 1
	var other: Item = sim.item(sim.fixture_state.get(stove, {}).get("vessel", 0))
	if other == null or int(t.tries) > 3:
		return false
	sim.submit(p.id, &"put", {"item": int(t.pot)})
	sim.submit(p.id, &"take", {"item": other.id})
	sim.submit(p.id, &"put", {"item": other.id, "pos": sim.map.fixtures[p.home + "/counter"].pos if sim.near(p, sim.map.fixtures[p.home + "/counter"].pos, 1.9) else p.pos})
	return true


static func _tend(n: NpcSystem, sim: Sim, p: Person, m: Dictionary, t: Dictionary) -> bool:
	var stove: String = p.home + "/stove"
	if not NpcWalk.to_fixture(sim, p, stove):
		return true
	var pot: Item = sim.item(t.pot)
	if pot == null or not sim.can_reach(p, pot):
		return false  # somebody walked off with it
	var v: Dictionary = pot.state.vessel
	var over: bool = sim.clock.t - float(t.lit) > float(_d.most_min)
	if _done(v) or over:
		sim.submit(p.id, &"use", {"object": stove, "set": 0})
		t.stage = "tidy"
		var h: Dictionary = n.home_of(p.home)
		h.cook = {}
		NpcTalk.murmur(n, sim, p, "meal.ready")
		return true
	if float(v.water) < float(_d.dry_ml) and _wet(t) and not t.get("wetted", false):
		t.wetted = true
		sim.submit(p.id, &"use", {"object": stove, "set": 1})
	if _wet(t):
		sim.submit(p.id, &"cook", {"op": "stir", "vessel": pot.id})
	if sim.rng.randf() < float(_d.forgets) * (1.5 - NpcMind.trait_of(p, "thrift")):
		NpcMind.wait(sim, m, float(_d.forgets_min))  # thinking of something else
	else:
		NpcMind.wait(sim, m, float(_d.stir_min) if _wet(t) else 1.0)
	return true


## Boiled in water, not fried.
static func _wet(t: Dictionary) -> bool:
	return float(_all.recipes[t.dish].water) > 0.0


static func _done(v: Dictionary) -> bool:
	for i: Dictionary in v.items:
		if not Ingredients.yes(i.k, "seas") and i.cook < float(_d.done):
			return false
	return true


## Board and leftovers go back on the shelf.
static func _tidy(sim: Sim, p: Person, m: Dictionary, _t: Dictionary) -> bool:
	return NpcShop.unpack(sim, p, m)
