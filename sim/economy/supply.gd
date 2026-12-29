extends RefCounted
## How goods come and go without a customer at the counter: what staff make,
## what is delivered, and what people from outside the town buy.
## Every kind in every store has its own minute of the hour, and that minute is
## split in three parts so that no single tick does much.

const Stacks: GDScript = preload("res://sim/economy/stacks.gd")
const Shops: GDScript = preload("res://sim/economy/shops.gd")
const Prices: GDScript = preload("res://sim/economy/prices.gd")

## All keyed "shop:market/rice".
var asked: Dictionary = {}
var made_at: Dictionary = {}
var delivered: Dictionary = {}

## [[store, kind], ...], the minute of the hour being the place in the list.
var _turns: Array[Array] = []


static func rules() -> Dictionary:
	return Data.dict("shops").trade


## [] when nothing has its turn in this minute.
func _turn(m: int) -> Array:
	if _turns.is_empty():
		for key: String in Shops.stores():
			for kind: String in Shops.stores()[key].goods:
				_turns.append([key, kind])
	return _turns[m % 60] if m % 60 < _turns.size() else []


## First part: throw out what is spoiled and sell to people from outside.
func sell_outside(sim: Sim, m: int, shops: Shops) -> void:
	var turn: Array = _turn(m)
	if turn.is_empty() or not shops.open.get(turn[0], false):
		return
	var key: String = turn[0]
	var kind: String = turn[1]
	var g: Dictionary = Shops.stores()[key].goods[kind]
	var box: Item = shops.box_for(sim, key, kind)
	if box == null:
		return
	var have: Array[Item] = []
	for i: Item in sim.contents(box.id):
		if i.kind == kind and i.owner == key:
			if not i.state.has("spoiled"):
				have.append(i)
			else:
				sim.destroy_item(i, "thrown_out")
	if Shops.stores()[key].get("trades_surplus", false):
		_trade(sim, key, kind, float(g.keep), have)
	else:
		_visitors(sim, shops, key, kind, g, have)


## Second part: the price follows the shelf.
func set_price(sim: Sim, m: int, shops: Shops) -> void:
	var turn: Array = _turn(m)
	if turn.is_empty() or not shops.open.get(turn[0], false):
		return
	var g: Dictionary = Shops.stores()[turn[0]].goods[turn[1]]
	if Shops.stores()[turn[0]].sells and not g.get("pantry", false):
		shops.prices.ease_level(turn[0], turn[1], shops.amount_of(sim, turn[0], turn[1]), g, 1.0 / _open_hours(turn[0]))


## Third part: what staff made, or what was delivered. No kind is both.
## `effort` is the good work done so far in minutes, by job.
func bring_in(sim: Sim, m: int, shops: Shops, effort: Dictionary) -> void:
	var turn: Array = _turn(m)
	if turn.is_empty():
		return
	var g: Dictionary = Shops.stores()[turn[0]].goods[turn[1]]
	if g.has("per_hour"):
		_make(sim, shops, turn[0], turn[1], g, float(effort.get(g.made_by, 0.0)))
	elif shops.open.get(turn[0], false):
		_deliver(sim, m, shops, turn[0], turn[1], g)


## Fills the shelf up again on delivery days. The shop pays for it.
func _deliver(sim: Sim, m: int, shops: Shops, key: String, kind: String, g: Dictionary) -> void:
	var day: int = m / int(Clock.per_day())
	var every: int = int(g.every_days)
	var k: String = key + "/" + kind
	if every <= 0 or (day + m % 60) % every != 0 or delivered.get(k, -1) == day or fmod(m, Clock.per_day()) < float(g.hour) * 60.0:
		return
	var box: Item = shops.box_for(sim, key, kind)
	if box == null:
		return
	var each: float = Prices.base(kind) * float(Data.dict("shops").pricing.cost_share)
	var pays_for: float = float(sim.balance(key)) * (1.0 - float(rules().keep_money_share)) / each
	var need: float = float(g.keep) - shops.amount_of(sim, key, kind)
	var one_each: bool = Data.dict("items")[kind].unit == "count"
	var amount: float = minf(need, pays_for)
	if not one_each:
		amount = minf(amount, float(box.def().holds_g) - Stacks.load_in(sim, box))
	amount = _whole(kind, amount)
	if g.from != Sim.OUTSIDE:
		if need - _fetch(sim, shops, key, kind, String(g.from), box, amount, each) <= float(g.keep) * float(rules().close_enough):
			delivered[k] = day
		return
	delivered[k] = day
	if amount < 1.0 or not sim.pay(key, Sim.OUTSIDE, maxi(1, ceili(amount * each)), "supply " + kind):
		return
	for c: int in (int(amount) if one_each else 1):
		Stacks.settle(sim, sim.make_item(kind, 1.0 if one_each else amount, Sim.in_item(box), key, "delivered"), Sim.in_item(box))


static func _open_hours(key: String) -> float:
	return float(Shops.stores()[key].to) - float(Shops.stores()[key].from)


static func _step_of(kind: String) -> float:
	var d: Dictionary = Data.dict("items")[kind]
	return 1.0 if d.unit == "count" else float(d.get("piece_g", 0.0))


## Whole pieces only. Loose goods can be any amount.
static func _whole(kind: String, amount: float) -> float:
	var piece: float = _step_of(kind)
	return floorf(amount / piece + Stacks.EPS) * piece if piece > 0.0 else amount


func _make(sim: Sim, shops: Shops, key: String, kind: String, g: Dictionary, effort: float) -> void:
	var k: String = key + "/" + kind
	var since: float = effort - float(made_at.get(k, 0.0))
	var box: Item = shops.box_for(sim, key, kind)
	if since <= 0.0 or box == null:
		return
	var could: float = since / 60.0 * float(g.per_hour)
	var amount: float = minf(could, float(g.keep) * float(Data.dict("shops").pricing.overstock) - shops.amount_of(sim, key, kind))
	var uses: Dictionary = g.get("uses", {})
	var from: Dictionary = shops.read(sim, key, uses.keys()) if not uses.is_empty() else {}
	for need: String in uses:
		amount = minf(amount, Shops.total(from[need]) / float(uses[need]))
	amount = _whole(kind, amount)
	if amount < 1.0:
		# Less than one piece is kept for the next hour. Work nobody could use is not.
		made_at[k] = effort if could >= maxf(_step_of(kind), 1.0) else float(made_at.get(k, 0.0))
		return
	made_at[k] = effort - fmod(could, _step_of(kind)) / float(g.per_hour) * 60.0 if _step_of(kind) > 0.0 else effort
	for need: String in uses:
		use_up(sim, from[need], amount * float(uses[need]), "used")
	Stacks.settle(sim, sim.make_item(kind, amount, Sim.in_item(box), key, "made"), Sim.in_item(box))


## Things really leave the world here, oldest first. No crumbs are left over.
static func use_up(sim: Sim, from: Array[Item], amount: float, why: String) -> void:
	var left: float = amount
	for i: Item in from:
		if left <= Stacks.EPS:
			return
		var part: float = i.amount if left >= i.amount - float(Stacks.rules().crumb) else left
		left -= part
		sim.destroy_item(Stacks.detach(sim, i, part), why)


## Traders take what the farm cannot keep.
func _trade(sim: Sim, key: String, kind: String, keep: float, have: Array[Item]) -> void:
	var amount: float = _whole(kind, Shops.total(have) - keep)
	var price: int = floori(amount * Prices.base(kind) * float(Data.dict("shops").pricing.cost_share))
	if amount >= 1.0 and price >= 1 and sim.pay(Sim.OUTSIDE, key, price, "sell " + kind):
		use_up(sim, have, amount, "sold_outside")


## People from the villages around buy too, and buy less when it is dear.
func _visitors(sim: Sim, shops: Shops, key: String, kind: String, g: Dictionary, have: Array[Item]) -> void:
	var prices: Prices = shops.prices
	var r: Dictionary = rules()
	var keen: float = clampf(float(r.visitors_put_off_at) - prices.level_of(key, kind), float(r.visitors_least), float(r.visitors_most))
	var want: float = float(g.day) / _open_hours(key) * keen
	if want <= 0.0:
		return
	prices.note_demand(key, kind, want)
	var k: String = key + "/" + kind
	var lot: float = Data.dict("items")[kind].get("portion", 1.0)
	want += float(asked.get(k, 0.0))
	var amount: float = minf(floorf(want / lot + Stacks.EPS) * lot, _whole(kind, Shops.total(have)))
	asked[k] = fmod(want, lot)
	if amount >= 1.0 and sim.pay(Sim.OUTSIDE, key, prices.cost(key, kind, amount), "buy " + kind):
		use_up(sim, have, amount, "sold_outside")


## The cart from the farm: the same crops that were grown there, if there are any.
## Returns how much came.
func _fetch(sim: Sim, shops: Shops, key: String, kind: String, from: String, box: Item, amount: float, each: float) -> float:
	var left: float = amount
	for i: Item in shops.stacks_of(sim, from, kind):
		var part: float = _whole(kind, minf(i.amount, left))
		if part < 1.0 or not sim.pay(key, from, maxi(1, floori(part * each)), "supply " + kind):
			break
		left -= part
		var moved: Item = Stacks.detach(sim, i, part)
		moved.owner = key
		Stacks.settle(sim, moved, Sim.in_item(box))
	return amount - left
