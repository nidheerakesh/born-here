class_name NpcHome extends RefCounted
## What people know about their own home: who lives there, what is on the shelf,
## and what is ready to eat. Reading only.


static func members(sim: Sim, home: String) -> Array[Person]:
	var out: Array[Person] = []
	for p: Person in sim.people.values():
		if p.alive and p.home == home:
			out.append(p)
	return out


static func is_home(place: String) -> bool:
	return place != "street" and Data.dict("places").places.get(place, {}).get("kind", "") in ["home", "house"]


static func homes() -> Array[String]:
	var out: Array[String] = []
	for place: String in Data.dict("places").places:
		if is_home(place):
			out.append(place)
	return out


static func shelf(sim: Sim, home: String) -> Item:
	for i: Item in sim.lying_in(home):
		if i.kind == "shelf":
			return i
	return null


## Everything of the household that lies at home, on the shelf, or is with this person.
static func things(sim: Sim, p: Person) -> Array[Item]:
	var keys: Dictionary = {"": true}  # looked at often, so no words are taken apart here
	for o: Person in sim.people.values():
		if o.home == p.home:
			keys[o.key()] = true
	var out: Array[Item] = sim.carried(p.id)
	for i: Item in sim.lying_in(p.home):
		if i.kind in ["shelf", "basket"]:
			for o: Item in sim.contents(i.id):
				if keys.has(o.owner):
					out.append(o)
		if i.kind != "shelf" and keys.has(i.owner):
			out.append(i)
	return out


## {kind: how much} of what is still good.
static func stock(sim: Sim, p: Person) -> Dictionary:
	var out: Dictionary = {}
	for i: Item in things(sim, p):
		if not i.state.get("spoiled", false):
			out[i.kind] = float(out.get(i.kind, 0.0)) + i.amount
	return out


static func stock_seen(n: NpcSystem, sim: Sim, p: Person) -> Dictionary:
	if not n.seen.has("stock"):
		n.seen["stock"] = stock(sim, p)
	return n.seen["stock"]


static func find(sim: Sim, p: Person, kind: String) -> Item:
	for i: Item in things(sim, p):
		if i.kind == kind and not i.state.get("spoiled", false):
			return i
	return null


static func has_food(i: Item) -> bool:
	if not i.state.has("vessel"):
		return false
	var v: Dictionary = i.state.vessel
	if v.items.is_empty():
		return v.milk > 1.0 or v.oil > 1.0
	return KitchenRules.mass(v) - float(v.water) > 3.0


## The last spoonfuls in a pot or bowl: too little for a meal, but good, and in the way.
static func scraps(sim: Sim, p: Person) -> Item:
	var most: float = float(Data.dict("npc").home.scraps_kcal)
	var hot: int = on_fire(sim, p.home)
	for i: Item in things(sim, p):
		if i.id != hot and has_food(i) and KitchenRules.solids(i.state.vessel) < float(Data.dict("npc").home.scraps_g) and (i.where.in != "person" or i.where.id == p.id):
			var f: Dictionary = sim.system(&"cooking").call("facts", sim, i)
			if not f.is_empty() and f.kcal < most and f.safe >= float(Data.dict("npc").home.clean_safe):
				return i
	return null


## An empty pot, bowl or board of the household.
static func empty_vessel(sim: Sim, p: Person, kinds: Array) -> Item:
	for kind: String in kinds:
		for i: Item in things(sim, p):
			if i.kind == kind and not has_food(i):
				return i
	return null


## What stands on a lit stove is still being cooked by somebody.
static func on_fire(sim: Sim, home: String) -> int:
	var f: Dictionary = sim.fixture_state.get(home + "/stove", {})
	return int(f.get("vessel", 0)) if int(f.get("heat", 0)) > 0 else 0


## The best cooked food at home, or null. `gentle` first when they are ill.
static func meal(n: NpcSystem, sim: Sim, p: Person, gentle: bool = false) -> Item:
	var cooking: Dictionary = n.homes.get(p.home, {}).get("cook", {})
	var busy: int = int(cooking.get("vessel", 0)) if float(cooking.get("until", 0.0)) > sim.clock.t else 0
	var hot: int = on_fire(sim, p.home)
	var best: Item = null
	var most: float = 0.0
	for i: Item in things(sim, p):
		if i.id in [busy, hot] or not has_food(i) or i.where.in == "person" and i.where.id != p.id:
			continue
		var worth: float = worth_eating(sim, i, float(p.needs.hunger) < 25.0)
		if gentle and worth > 0.0:
			worth += float(sim.system(&"cooking").call("facts", sim, i).gentle)
		if worth > most:
			most = worth
			best = i
	return best


## The same, worked out once for everything they weigh up in one moment.
static func meal_seen(n: NpcSystem, sim: Sim, p: Person, gentle: bool = false) -> Item:
	if not n.seen.has(gentle):
		n.seen[gentle] = meal(n, sim, p, gentle)
	return n.seen[gentle]


## 0 when it is no meal: raw, spoiled, burnt or only a spoonful.
static func worth_eating(sim: Sim, i: Item, starving: bool) -> float:
	var d: Dictionary = Data.dict("npc").home
	if KitchenRules.mass(i.state.vessel) < 40.0:
		return 0.0
	var f: Dictionary = sim.system(&"cooking").call("facts", sim, i)
	if f.is_empty() or f.kcal < float(d.scraps_kcal) or f.safe < float(d.clean_safe) or f.taste < float(d.taste_least) and not starving:
		return 0.0
	for k: String in f.raw:
		if f.raw[k] < 0.8:
			return 0.0
	return f.taste + minf(f.kcal / 20.0, 40.0)


static func temp_c(i: Item) -> float:
	return float(i.state.vessel.T)


## Something that can be eaten as it is: {item, grams}.
static func snack(sim: Sim, p: Person) -> Dictionary:
	var kinds: Dictionary = Data.dict("npc").home.snacks
	for i: Item in things(sim, p):
		if kinds.has(i.kind) and not i.state.get("spoiled", false) and i.amount >= 40.0:
			return {"item": i.id, "grams": minf(float(kinds[i.kind]), i.amount)}
	return {}


static func beds(sim: Sim, home: String) -> Array[String]:
	var out: Array[String] = []
	for f: String in sim.map.fixtures:
		if sim.map.fixtures[f].place == home and sim.map.fixtures[f].kind == "bed":
			out.append(f)
	return out


## The bed that is usually theirs, else a free one, else "".
static func bed_of(sim: Sim, p: Person) -> String:
	var all: Array[String] = beds(sim, p.home)
	var mine: int = 0
	var taken: Array[String] = []
	for o: Person in members(sim, p.home):
		if o.id < p.id:
			mine += 1
		if o != p and o.activity.has("bed"):
			taken.append(o.activity.bed)
	if mine < all.size() and all[mine] not in taken:
		return all[mine]
	for b: String in all:
		if b not in taken:
			return b
	return ""


## What a home of this size likes to have and does not: {kind: amount}.
static func wants(sim: Sim, p: Person) -> Dictionary:
	var d: Dictionary = Data.dict("npc").home
	var heads: int = members(sim, p.home).size()
	var have: Dictionary = stock(sim, p)
	var out: Dictionary = {}
	for kind: String in d.keep:
		var full: float = float(d.keep[kind]) * heads
		var lack: float = full - float(have.get(kind, 0.0))
		if lack > full * 0.3:
			out[kind] = maxf(lack, float(Data.dict("items")[kind].get("piece_g", 1.0)))
	for i: Item in things(sim, p):  # a pot nobody would eat from is no use
		if d.tools.has(i.kind) and has_food(i) and worth_eating(sim, i, true) <= 0.0 and sim.system(&"cooking").call("facts", sim, i).get("kcal", 0.0) >= float(d.scraps_kcal):
			have[i.kind] = float(have[i.kind]) - 1.0
	for kind: String in d.tools:
		var lack: float = float(d.tools[kind]) - float(have.get(kind, 0.0))
		if lack > 0.0:
			out[kind] = lack
	return out


## True when something the kitchen cannot do without is running out.
static func is_low(sim: Sim, p: Person, have: Dictionary) -> bool:
	var d: Dictionary = Data.dict("npc").home
	var heads: int = members(sim, p.home).size()
	for kind: String in d.must:
		if float(have.get(kind, 0.0)) < float(d.keep[kind]) * heads * float(d.low):
			return true
	return not have.has("pot") or not have.has("bowl")
