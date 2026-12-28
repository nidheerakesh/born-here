extends RefCounted
## How goods come and go without a customer at the counter: what staff make,
## what is delivered, and what people from outside the town buy.
## Every kind is looked at once an hour, each at its own minute.

const Stacks: GDScript = preload("res://sim/economy/stacks.gd")
const Shops: GDScript = preload("res://sim/economy/shops.gd")
const Prices: GDScript = preload("res://sim/economy/prices.gd")

## All keyed "shop:market/rice".
var asked: Dictionary = {}
var made_at: Dictionary = {}
var delivered: Dictionary = {}


## `effort` is the good work done so far in minutes, by job.
func minute(sim: Sim, m: int, shops: Shops, effort: Dictionary) -> void:
	var n: int = m % 60
	for key: String in Shops.stores():
		var goods: Dictionary = Shops.stores()[key].goods
		if n < goods.size():
			_tend(sim, key, goods.keys()[n], m, m % 60, shops, effort)
			return
		n -= goods.size()


func _tend(sim: Sim, key: String, kind: String, m: int, n: int, shops: Shops, effort: Dictionary) -> void:
	var g: Dictionary = Shops.stores()[key].goods[kind]
	var box: Item = shops.box_for(sim, key, kind)
	if box == null:
		return
	var is_open: bool = shops.open.get(key, false)
	if is_open:
		for i: Item in sim.contents(box.id):
			if i.kind == kind and i.owner == key and i.state.get("spoiled", false):
				sim.destroy_item(i, "thrown_out")
	if g.has("per_hour"):
		_make(sim, shops, key, kind, g, box, float(effort.get(g.made_by, 0.0)))
	if is_open:
		if Shops.stores()[key].get("trades_surplus", false):
			_trade(sim, shops, key, kind, float(g.keep))
		else:
			_visitors(sim, shops, key, kind, g)
		if g.has("from"):
			_deliver(sim, shops, key, kind, g, box, m, n)
		if Shops.stores()[key].sells and not g.get("pantry", false):
			shops.prices.ease_level(key, kind, shops.amount_of(sim, key, kind), g, 1.0 / _open_hours(key))


static func _open_hours(key: String) -> float:
	return float(Shops.stores()[key].to) - float(Shops.stores()[key].from)


static func _step_of(kind: String) -> float:
	var d: Dictionary = Data.dict("items")[kind]
	return 1.0 if d.unit == "count" else float(d.get("piece_g", 0.0))


## Whole pieces only. Loose goods can be any amount.
static func _whole(kind: String, amount: float) -> float:
	var piece: float = _step_of(kind)
	return floorf(amount / piece + 0.0001) * piece if piece > 0.0 else amount


func _make(sim: Sim, shops: Shops, key: String, kind: String, g: Dictionary, box: Item, effort: float) -> void:
	var k: String = key + "/" + kind
	var since: float = effort - float(made_at.get(k, 0.0))
	if since <= 0.0:
		return
	var space: float = float(g.keep) * float(Data.dict("shops").pricing.overstock) - shops.amount_of(sim, key, kind)
	var could: float = since / 60.0 * float(g.per_hour)
	var amount: float = minf(could, space)
	var uses: Dictionary = g.get("uses", {})
	for need: String in uses:
		amount = minf(amount, shops.amount_of(sim, key, need) / float(uses[need]))
	amount = _whole(kind, amount)
	if amount < 1.0:
		# Less than one piece is kept for the next hour. Work nobody could use is not.
		made_at[k] = effort if could >= maxf(_step_of(kind), 1.0) else float(made_at.get(k, 0.0))
		return
	made_at[k] = effort - fmod(could, _step_of(kind)) / float(g.per_hour) * 60.0 if _step_of(kind) > 0.0 else effort
	for need: String in uses:
		use_up(sim, shops.stacks_of(sim, key, need), amount * float(uses[need]), "used")
	Stacks.settle(sim, sim.make_item(kind, amount, Sim.in_item(box), key, "made"), Sim.in_item(box))


## Things really leave the world here, oldest first.
static func use_up(sim: Sim, from: Array[Item], amount: float, why: String) -> void:
	var left: float = amount
	for i: Item in from:
		if left <= Stacks.EPS:
			return
		var part: float = i.amount if left >= i.amount - Stacks.EPS else left
		left -= part
		sim.destroy_item(Stacks.detach(sim, i, part), why)


## Traders take what the farm cannot keep.
func _trade(sim: Sim, shops: Shops, key: String, kind: String, keep: float) -> void:
	var have: Array[Item] = shops.stacks_of(sim, key, kind)
	var amount: float = _whole(kind, Shops.total(have) - keep)
	var price: int = floori(amount * Prices.base(kind) * float(Data.dict("shops").pricing.cost_share))
	if amount >= 1.0 and price >= 1 and sim.pay(Sim.OUTSIDE, key, price, "sell " + kind):
		use_up(sim, have, amount, "sold_outside")


## People from the villages around buy too, and buy less when it is dear.
func _visitors(sim: Sim, shops: Shops, key: String, kind: String, g: Dictionary) -> void:
	var prices: Prices = shops.prices
	var want: float = float(g.day) / _open_hours(key) * clampf(2.0 - prices.level_of(key, kind), 0.2, 1.2)
	if want <= 0.0:
		return
	prices.note_demand(key, kind, want)
	var k: String = key + "/" + kind
	var lot: float = Data.dict("items")[kind].get("portion", 1.0)
	want += float(asked.get(k, 0.0))
	var have: Array[Item] = shops.stacks_of(sim, key, kind)
	var amount: float = minf(floorf(want / lot + 0.0001) * lot, _whole(kind, Shops.total(have)))
	asked[k] = fmod(want, lot)
	if amount >= 1.0 and sim.pay(Sim.OUTSIDE, key, prices.cost(key, kind, amount), "buy " + kind):
		use_up(sim, have, amount, "sold_outside")


## Fills the shelf up again on delivery days. The shop pays for what arrives.
func _deliver(sim: Sim, shops: Shops, key: String, kind: String, g: Dictionary, box: Item, m: int, n: int) -> void:
	var day: int = m / int(Clock.per_day())
	var every: int = int(g.every_days)
	var k: String = key + "/" + kind
	if every <= 0 or (day + n) % every != 0 or delivered.get(k, -1) == day or fmod(m, Clock.per_day()) < float(g.hour) * 60.0:
		return
	var r: Dictionary = Data.dict("shops").pricing
	var each: float = Prices.base(kind) * float(r.cost_share)
	var need: float = float(g.keep) - shops.amount_of(sim, key, kind)
	var pays_for: float = float(sim.balance(key)) * (1.0 - float(r.keep_money_share)) / each
	var space: float = float(box.def().holds_g) - Stacks.load_in(sim, box)
	var amount: float = minf(minf(need, pays_for), space if _step_of(kind) != 1.0 else need)
	if g.from != Sim.OUTSIDE:
		_fetch(sim, shops, key, kind, String(g.from), box, _whole(kind, amount), each)
		if shops.amount_of(sim, key, kind) >= float(g.keep) * 0.9:
			delivered[k] = day
		return
	delivered[k] = day
	amount = _whole(kind, amount)
	if amount < 1.0 or not sim.pay(key, Sim.OUTSIDE, maxi(1, ceili(amount * each)), "supply " + kind):
		return
	var one_each: bool = Data.dict("items")[kind].unit == "count"
	for c: int in (int(amount) if one_each else 1):
		Stacks.settle(sim, sim.make_item(kind, 1.0 if one_each else amount, Sim.in_item(box), key, "delivered"), Sim.in_item(box))


## The cart from the farm: the same crops that were grown there, if there are any.
func _fetch(sim: Sim, shops: Shops, key: String, kind: String, from: String, box: Item, amount: float, each: float) -> void:
	var left: float = amount
	for i: Item in shops.stacks_of(sim, from, kind):
		var part: float = _whole(kind, minf(i.amount, left))
		if part < 1.0 or not sim.pay(key, from, maxi(1, floori(part * each)), "supply " + kind):
			return
		left -= part
		var moved: Item = Stacks.detach(sim, i, part)
		moved.owner = key
		Stacks.settle(sim, moved, Sim.in_item(box))
