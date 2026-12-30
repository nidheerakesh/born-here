class_name NpcShop extends RefCounted
## Money and shopping: what a home lacks, what they can spare, and small pleasures.

static var _d: Dictionary = Data.dict("npc")
const MARKET: String = "shop:market"
const CAFE: String = "shop:tea_stall"


# --- Money ---

## What they like to keep: their part of the next rent, something for a bad day,
## and for the careful ones a good deal more.
static func reserve(sim: Sim, p: Person) -> int:
	var r: Dictionary = Data.dict("shops").rent
	var adults: int = 0
	for o: Person in NpcHome.members(sim, p.home):
		adults += 0 if o.is_child() else 1
	var days: int = sim.clock.day() % int(r.every_days) + 1
	var rent: float = float(r.homes.get(p.home, 0)) / maxi(adults, 1) * days / float(r.every_days)
	return int(rent + float(_d.money.keep) + float(_d.money.thrift_keep) * NpcMind.trait_of(p, "thrift"))


## Coins they feel free to spend on something nice.
static func spare(sim: Sim, p: Person) -> int:
	return maxi(0, p.money - reserve(sim, p))


## What a treat may cost today. The more there is over, the looser the purse.
static func treat_money(sim: Sim, p: Person) -> int:
	return int(spare(sim, p) * float(_d.money.treat_share) * (1.4 - NpcMind.trait_of(p, "thrift")))


# --- Choosing ---

static func options(n: NpcSystem, sim: Sim, p: Person, m: Dictionary, all: Array[Dictionary]) -> void:
	if p.activity.get("verb", "") == "work":
		return
	var h: Dictionary = n.home_of(p.home)
	if p.place == p.home and _loose_load(sim, p) > float(_d.home.tidy_g):
		all.append({"do": "stow", "score": 60.0})
	if not p.is_child() and _open_hours(sim, MARKET) and float(h.shop.get("until", 0.0)) < sim.clock.t and NpcMind.ready(sim, m, "shop"):
		if _far_ok(sim, p, "market", MARKET) and p.money >= 25:
			if NpcHome.is_low(sim, p, NpcHome.stock_seen(n, sim, p)):
				all.append({"do": "shop", "score": 63.0})
			elif p.place == "market" or p.job == "" or sim.clock.hour() > 13.0:
				var lacks: int = NpcHome.wants(sim, p).size()
				if lacks >= 4:
					all.append({"do": "shop", "score": 34.0 + lacks * 1.5 + NpcMind.noise(sim)})
	if _far_ok(sim, p, "tea_stall", CAFE) and NpcMind.ready(sim, m, "cafe") and treat_money(sim, p) >= int(_d.money.cafe_least):
		all.append({"do": "cafe", "score": 33.0 + 10.0 * NpcMind.trait_of(p, "social") + NpcMind.noise(sim)})


## Bought food for the hungry who have nothing at hand.
static func food_options(sim: Sim, p: Person, hunger: float, score: float, all: Array[Dictionary]) -> void:
	if p.money >= 12 and _far_ok(sim, p, "tea_stall", CAFE) and (hunger < 45.0 or p.place == "tea_stall" or treat_money(sim, p) >= int(_d.money.cafe_least)):
		all.append({"do": "cafe", "score": score - 2.0, "hungry": true})
	elif p.money >= 12 and _far_ok(sim, p, "market", MARKET) and hunger < 42.0:
		all.append({"do": "shop", "score": score - 1.0, "hungry": true})


static func _open_hours(sim: Sim, shop: String) -> bool:
	var s: Dictionary = Data.dict("shops").stores[shop]
	return sim.clock.between(float(s.from), float(s.to))


## Still open when they get there.
static func _far_ok(sim: Sim, p: Person, place: String, shop: String) -> bool:
	if not _open_hours(sim, shop):
		return false
	var walk_h: float = NpcWalk.metres(p, sim.map.centre(place)) * 1.3 / float(Data.dict("body").walk_m_per_min) / 60.0
	return sim.clock.hour() + walk_h + 0.25 < float(Data.dict("shops").stores[shop].to)


static func _loose_load(sim: Sim, p: Person) -> float:
	var sum: float = 0.0
	for i: Item in sim.carried(p.id):
		sum += i.grams()
	return sum


# --- The market ---

static func shop(n: NpcSystem, sim: Sim, p: Person, m: Dictionary, t: Dictionary) -> bool:
	if not t.has("list"):
		t.list = NpcHome.wants(sim, p)
		n.home_of(p.home).shop = {"by": p.id, "until": sim.clock.t + 100.0}
		_add_treats(sim, p, t.list)
		if t.get("hungry", false):
			t.list = {"banana": 300.0}.merged(t.list)
		t.stalls = _stalls_for(sim, t.list)
	if t.stalls.is_empty():
		n.home_of(p.home).shop = {"by": p.id, "until": sim.clock.t + 60.0}  # until it is on the shelf
		NpcMind.cool(sim, m, "shop", 75.0 if t.get("hungry", false) else 200.0)
		m.cool.erase("cook")
		return false
	var stall: int = t.stalls[0]
	if not NpcWalk.reach(sim, p, sim.map.fixtures["market/stall_%d" % (stall + 1)].pos):
		return true
	var economy: SimSystem = sim.system(&"economy")
	if not economy.call("is_open", sim, MARKET):
		t.waited = int(t.get("waited", 0)) + 1
		NpcMind.wait(sim, m, 6.0)
		if int(t.waited) > 4:
			t.stalls = []
		return true
	var goods: Dictionary = Data.dict("shops").stores[MARKET].goods
	for s: Dictionary in economy.call("stock", sim, MARKET):
		if not t.list.has(s.kind) or int(goods[s.kind].box) != stall:
			continue
		var amount: float = t.list[s.kind]
		var must: bool = s.kind in _d.home.must or _d.home.tools.has(s.kind) or t.get("hungry", false)
		var price: int = economy.call("price_of", sim, sim.item(s.item), amount)
		t.list.erase(s.kind)
		var hold: float = reserve(sim, p) * float(_d.money.hold_share)
		if _d.home.keep.has(s.kind):
			hold = minf(hold, p.money * float(_d.money.food_hold))  # food comes before saving
		if price > p.money - (0 if must else int(hold)):
			continue
		var r: Dictionary = sim.submit(p.id, &"buy", {"item": s.item, "amount": amount})
		if r.why == "too_heavy":
			t.stalls = []
			return true
		NpcMind.wait(sim, m, 1.0)
		return true
	t.stalls.remove_at(0)
	return true


static func _stalls_for(_sim: Sim, list: Dictionary) -> Array:
	var goods: Dictionary = Data.dict("shops").stores[MARKET].goods
	var out: Array = []
	for kind: String in list:
		if goods.has(kind) and int(goods[kind].box) not in out:
			out.append(int(goods[kind].box))
	return out


## Something nicer for the pot, or a sweet thing, when there is money for it.
static func _add_treats(sim: Sim, p: Person, list: Dictionary) -> void:
	var left: int = treat_money(sim, p)
	var have: Dictionary = NpcHome.stock(sim, p)
	var kinds: Array = _d.home.treats.keys()
	var from: int = sim.rng.randi_range(0, kinds.size() - 1)
	var count: int = 0
	for n: int in kinds.size():
		var kind: String = kinds[(from + n) % kinds.size()]
		var price: int = int(float(Data.dict("prices")[kind].per_g) * float(_d.home.treats[kind]))
		if price <= left and float(have.get(kind, 0.0)) < float(_d.home.treats[kind]) and count < int(_d.home.treat_kinds_most):
			left -= price
			count += 1
			list[kind] = float(_d.home.treats[kind])


# --- Putting away ---

static func stow(_n: NpcSystem, sim: Sim, p: Person, m: Dictionary, _t: Dictionary) -> bool:
	return unpack(sim, p, m)


## Everything from the bag onto the shelf, a few things a minute.
static func unpack(sim: Sim, p: Person, m: Dictionary) -> bool:
	var mine: Array[Item] = sim.carried(p.id)
	if mine.is_empty():
		return false
	if p.place != p.home:
		NpcWalk.reach(sim, p, sim.map.centre(p.home))
		return true
	var shelf: Item = NpcHome.shelf(sim, p.home)
	if shelf == null:
		return false
	if not NpcWalk.reach(sim, p, sim.item_pos(shelf)):
		return true
	for i: Item in mine.slice(0, 4):
		if not sim.submit(p.id, &"put", {"item": i.id, "into": shelf.id}).ok and not sim.submit(p.id, &"put", {"item": i.id}).ok:
			NpcMind.cool(sim, m, "stow", 60.0)
			return false
	return mine.size() > 4


# --- The cafe ---

## Something to eat and a cup of tea, and time to sit down with whoever is there.
static func cafe(_n: NpcSystem, sim: Sim, p: Person, m: Dictionary, t: Dictionary) -> bool:
	var counter: Vector3 = sim.map.fixtures["tea_stall/counter"].pos
	if t.has("spot"):
		if not NpcWalk.go(sim, p, t.spot):
			return true
		NpcMind.wait(sim, m, 5.0)
		if sim.clock.t < float(t.until) and sim.clock.between(5.5, 14.5):
			return true
		NpcMind.cool(sim, m, "cafe", 260.0)
		return false
	if not NpcWalk.reach(sim, p, counter):
		return true
	var economy: SimSystem = sim.system(&"economy")
	if not economy.call("is_open", sim, CAFE):
		t.waited = int(t.get("waited", 0)) + 1
		NpcMind.wait(sim, m, 5.0)
		if int(t.waited) > 3:
			NpcMind.cool(sim, m, "cafe", 120.0)
			return false
		return true
	if not t.has("menu"):
		t.budget = maxi(mini(int(_d.money.cafe_most), treat_money(sim, p)), mini(p.money, 30) if t.get("hungry", false) else 0)
		var main: String = ["samosa", "bun"][sim.rng.randi_range(0, 1)]
		t.menu = [main, "tea_cup", "sweet"] if float(p.needs.hunger) < 80.0 else ["tea_cup", "sweet"]
		if t.get("hungry", false):
			t.menu = [main, main, "tea_cup"]
	if t.menu.is_empty():
		if p.activity.get("verb", "") == "work":
			return false  # a bite at work, and on with it
		t.spot = NpcWalk.wander_spot(sim, p, "tea_stall")
		t.until = sim.clock.t + sim.rng.randf_range(10.0, 40.0) * (0.5 + NpcMind.trait_of(p, "social"))
		return true
	var kind: String = t.menu.pop_front()
	for s: Dictionary in economy.call("stock", sim, CAFE):
		if s.kind != kind:
			continue
		var amount: float = float(s.portion) * (2.0 if kind in ["samosa", "bun"] and float(p.needs.hunger) < 60.0 else 1.0)
		var price: int = economy.call("price_of", sim, sim.item(s.item), amount)
		if price > int(t.budget) or price > p.money:
			break
		var r: Dictionary = sim.submit(p.id, &"buy", {"item": s.item, "amount": amount})
		if r.ok:
			t.budget -= price
			var verb: StringName = &"drink" if kind == "tea_cup" else &"eat"
			sim.submit(p.id, verb, {"item": r.data.item, "ml": 200.0} if verb == &"drink" else {"item": r.data.item})
			NpcMind.wait(sim, m, 4.0)
		break
	return true
