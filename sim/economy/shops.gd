extends RefCounted
## Places that sell: when they are open, what is on the shelf, buying and selling.

const Stacks: GDScript = preload("res://sim/economy/stacks.gd")
const Prices: GDScript = preload("res://sim/economy/prices.gd")

var prices: Prices = Prices.new()
var open: Dictionary = {}
## Ids of the boxes of each store. They are fixed, so they are looked up once.
var _boxes: Dictionary = {}


static func stores() -> Dictionary:
	return Data.dict("shops").stores


## Someone who belongs here is at work here right now.
static func staffed(sim: Sim, place: String) -> bool:
	for p: Person in sim.living():
		if p.job != "" and p.place == place and p.activity.get("verb", "") == "work" and Data.dict("jobs")[p.job].place == place:
			return true
	return false


func is_open(sim: Sim, key: String) -> bool:
	var s: Dictionary = stores()[key]
	return sim.clock.between(float(s.from), float(s.to)) and staffed(sim, s.place)


func forget_boxes() -> void:
	_boxes.clear()


## Tells the world when a shop opens or closes.
func watch_doors(sim: Sim) -> void:
	for key: String in stores():
		var now: bool = is_open(sim, key)
		if now != open.get(key, false):
			open[key] = now
			if stores()[key].sells:
				sim.emit_event(&"shop_opened" if now else &"shop_closed", -1, {"shop": key})


## The fixed boxes a store keeps its goods in, in the order of data/start.json.
func boxes(sim: Sim, key: String) -> Array[Item]:
	var out: Array[Item] = []
	if _boxes.get(key, []).is_empty():
		_boxes[key] = []
		for i: Item in sim.lying_in(stores()[key].place):
			if i.owner == key and i.def().get("fixed", false) and i.def().has("holds_g"):
				_boxes[key].append(i.id)
	for id: int in _boxes[key]:
		out.append(sim.item(id))
	return out


func box_for(sim: Sim, key: String, kind: String) -> Item:
	var all: Array[Item] = boxes(sim, key)
	var n: int = int(stores()[key].goods[kind].box)
	return all[n] if n < all.size() else null


## Good stacks of a kind that the store owns, oldest first.
func stacks_of(sim: Sim, key: String, kind: String) -> Array[Item]:
	var box: Item = box_for(sim, key, kind)
	var out: Array[Item] = []
	if box != null:
		for i: Item in sim.contents(box.id):
			if i.kind == kind and i.owner == key and not i.state.get("spoiled", false):
				out.append(i)
	return out


func amount_of(sim: Sim, key: String, kind: String) -> float:
	return total(stacks_of(sim, key, kind))


static func total(things: Array[Item]) -> float:
	var sum: float = 0.0
	for i: Item in things:
		sum += i.amount
	return sum


static func on_sale(sim: Sim, i: Item) -> bool:
	var s: Dictionary = stores().get(i.owner, {})
	if s.is_empty() or not s.sells or i.def().get("fixed", false) or i.state.get("spoiled", false):
		return false
	var g: Dictionary = s.goods.get(i.kind, {})
	if g.is_empty() or g.get("pantry", false) or i.where.in != "item":
		return false
	return sim.item_place(i) == s.place and sim.item(i.where.id).owner == i.owner and sim.contents(i.id).is_empty()


func buy(sim: Sim, p: Person, args: Dictionary) -> Dictionary:
	var i: Item = sim.item(args.item)
	if i == null:
		return SimSystem.fail("not_for_sale")
	var asked: float = args.get("amount", Stacks.usual(i))
	if asked <= 0.0:
		return SimSystem.fail("bad_args")
	if not sim.can_reach(p, i):
		return SimSystem.fail("too_far")
	if not on_sale(sim, i):
		return SimSystem.fail("not_for_sale")
	var shop: String = i.owner
	if not is_open(sim, shop):
		return SimSystem.fail("closed")
	var amount: float = Stacks.portion(i, asked)
	var price: int = prices.cost(shop, i.kind, amount)
	if p.money < price:
		return SimSystem.fail("no_money", {"price": price})
	if Stacks.room(sim, i, amount, Sim.in_bag(p)) != "":
		return SimSystem.fail("too_heavy")
	sim.pay(p.key(), shop, price, "buy " + i.kind)
	var kind: String = i.kind
	var part: Item = Stacks.detach(sim, i, amount)
	part.owner = p.key()
	part = Stacks.settle(sim, part, Sim.in_bag(p))
	prices.note_demand(shop, kind, amount)
	sim.emit_event(&"bought", p.id, {"item": part.id, "kind": kind, "amount": amount, "price": price, "shop": shop})
	return SimSystem.done({"item": part.id, "amount": amount, "price": price})


func sell(sim: Sim, p: Person, args: Dictionary) -> Dictionary:
	var i: Item = sim.item(args.item)
	var shop: String = args.shop
	var s: Dictionary = stores().get(shop, {})
	if float(args.get("amount", 1.0)) <= 0.0:
		return SimSystem.fail("bad_args")
	if s.is_empty() or not s.sells:
		return SimSystem.fail("not_wanted")
	if i == null or not Stacks.has(sim, p, i) or p.place != s.place:
		return SimSystem.fail("too_far")
	if not Stacks.may_have(sim, p, i.owner):
		return SimSystem.fail("not_yours")
	if not is_open(sim, shop):
		return SimSystem.fail("closed")
	var g: Dictionary = s.goods.get(i.kind, {})
	if g.is_empty() or g.get("pantry", false) or i.state.get("spoiled", false) or Stacks.food_in(i) > 0.5 or not sim.contents(i.id).is_empty():
		return SimSystem.fail("not_wanted")
	var amount: float = Stacks.portion(i, args.get("amount", i.amount))
	var price: int = prices.offer(shop, i.kind, amount)
	var most: float = float(g.keep) * float(Data.dict("shops").pricing.overstock)
	if Stacks.is_count(i):
		most = maxf(most, float(g.keep) + 1.0)
	var box: Item = box_for(sim, shop, i.kind)
	if price < 1 or box == null or amount_of(sim, shop, i.kind) + amount > most or Stacks.room(sim, i, amount, Sim.in_item(box)) != "":
		return SimSystem.fail("not_wanted")
	if not sim.pay(shop, p.key(), price, "sell " + i.kind):
		return SimSystem.fail("shop_has_no_money")
	var kind: String = i.kind
	var part: Item = Stacks.detach(sim, i, amount)
	part.owner = shop
	part = Stacks.settle(sim, part, Sim.in_item(box))
	sim.emit_event(&"sold", p.id, {"item": part.id, "kind": kind, "amount": amount, "price": price, "to": shop})
	return SimSystem.done({"item": part.id, "amount": amount, "price": price})


## Everything on the shelf: [{item, kind, name, amount, portion, price, fresh}].
## `price` is for one `portion`, which is what is bought when no amount is given.
func stock(sim: Sim, shop: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for box: Item in boxes(sim, shop):
		for i: Item in sim.contents(box.id):
			if on_sale(sim, i):
				var a: float = Stacks.portion(i, Stacks.usual(i))
				out.append({"item": i.id, "kind": i.kind, "name": i.def().name, "amount": i.amount, "portion": a, "price": prices.cost(shop, i.kind, a), "fresh": Stacks.fresh(i)})
	return out
