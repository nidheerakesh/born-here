extends SimSystem
## Things, shops, money and work. The rules are in the small files beside this
## one, the numbers in data/shops.json, prices.json, jobs.json and items.json.
##
## Slow work runs once per game minute, counted by the clock and not by ticks.
## Each minute is done in four parts so that no single tick is heavy.

const Stacks: GDScript = preload("res://sim/economy/stacks.gd")
const Hands: GDScript = preload("res://sim/economy/hands.gd")
const Prices: GDScript = preload("res://sim/economy/prices.gd")
const Shops: GDScript = preload("res://sim/economy/shops.gd")
const Supply: GDScript = preload("res://sim/economy/supply.gd")
const Jobs: GDScript = preload("res://sim/economy/jobs.gd")
const Rent: GDScript = preload("res://sim/economy/rent.gd")
const Accounts: GDScript = preload("res://sim/economy/accounts.gd")
const Spoilage: GDScript = preload("res://sim/economy/spoilage.gd")
const Wear: GDScript = preload("res://sim/economy/wear.gd")

const MOVES_THINGS: Array[StringName] = [&"item_made", &"item_gone", &"took", &"put", &"gave", &"bought", &"sold", &"theft", &"ate"]

var shops: Shops = Shops.new()
var supply: Supply = Supply.new()
var jobs: Jobs = Jobs.new()
var rent: Rent = Rent.new()
var wear: Wear = Wear.new()

## What was on the shelves when someone last looked. Forgotten when a thing
## moves and every quarter of a minute, so it is never saved.
var _shelves: Dictionary = {}
## Quarters of a game minute done so far.
var _quarter: int = -1


# --- For screens and minds: reading only ---

## Coins for this much of a thing at the shop that has it, or at the market.
func price_of(_sim: Sim, i: Item, amount: float = 0.0) -> int:
	var shop: String = i.owner if Shops.stores().has(i.owner) else "shop:market"
	return shops.prices.cost_of(shop, i, Stacks.portion(i, amount if amount > 0.0 else Stacks.usual(i)))


## [{item, kind, name, amount, portion, price, fresh}] for "shop:market" and the like.
func stock(sim: Sim, shop: String) -> Array[Dictionary]:
	if not _shelves.has(shop):
		_shelves[shop] = shops.stock(sim, shop)
	return (_shelves[shop] as Array).duplicate()


## Coins the shop would give for it. 0 when it is worth nothing to them.
func offer_for(_sim: Sim, shop: String, i: Item, amount: float = 0.0) -> int:
	return shops.prices.offer_of(shop, i, Stacks.portion(i, amount if amount > 0.0 else i.amount))


func is_open(sim: Sim, shop: String) -> bool:
	return Shops.stores().get(shop, {}).get("sells", false) and shops.is_open(sim, shop)


## True when someone who works at this place is at work there now.
func staffed(sim: Sim, place: String) -> bool:
	return Shops.staffed(sim, place)


## [{job, name, wage_per_hour, from, to, free}], the facts on a notice.
func vacancies(sim: Sim, place: String) -> Array[Dictionary]:
	return jobs.vacancies(sim, place)


## Rent this home is behind with, in coins.
func rent_owed(home: String) -> int:
	return rent.owed(home)


## Everything counts: the pot, the curry in it, the basket and all it holds.
func weight_of(sim: Sim, i: Item) -> float:
	return Stacks.weight(sim, i)


# --- The system ---

func verbs() -> Array[StringName]:
	return [&"take", &"put", &"give", &"buy", &"sell", &"work", &"use"]


func setup(sim: Sim) -> void:
	for shop: String in Shops.stores():
		shops.boxes(sim, shop)
	_quarter = _now(sim)


func apply(sim: Sim, actor: Person, verb: StringName, args: Dictionary) -> Dictionary:
	match verb:
		&"take": return Hands.take(sim, actor, args)
		&"put": return Hands.put(sim, actor, args)
		&"give": return Hands.give(sim, actor, args)
		&"buy": return shops.buy(sim, actor, args)
		&"sell": return shops.sell(sim, actor, args)
		&"use": return _use(sim, actor, args)
	var r: Dictionary = jobs.work(sim, actor, args.get("stop", false))
	if r.ok:
		shops.watch_doors(sim)
	return r


## Working the field with your hands is farm work. Other fixtures are not ours.
func _use(sim: Sim, actor: Person, args: Dictionary) -> Dictionary:
	var f: Dictionary = sim.map.fixtures.get(args.object, {})
	if f.is_empty() or f.kind != "field":
		return not_mine()
	if actor.place != f.place or not sim.can_reach_fixture(actor, args.object):
		return fail("too_far")
	var r: Dictionary = apply(sim, actor, &"work", {"stop": float(args.get("set", 1.0)) <= 0.0})
	return r if r.ok else fail("cannot", {"because": r.why})


func step(sim: Sim, game_min: float) -> void:
	jobs.tick(sim, game_min)
	var now: int = _now(sim)
	if now < _quarter or _quarter < 0:
		_quarter = now
	while _quarter < now:
		_quarter += 1
		_shelves.clear()
		_each_quarter(sim, _quarter / 4, _quarter % 4)


func _now(sim: Sim) -> int:
	return floori(sim.clock.t * 4.0 + 0.0001)


func _each_quarter(sim: Sim, m: int, part: int) -> void:
	match part:
		0:
			jobs.minute(sim, m)
			shops.watch_doors(sim)
		1:
			supply.sell_outside(sim, m, shops)
		2:
			Spoilage.minute(sim, m)
			supply.set_price(sim, m, shops)
		3:
			wear.minute(sim)
			supply.bring_in(sim, m, shops, jobs.effort)
			rent.minute(sim, m)
			Accounts.minute(sim, m)


func on_event(sim: Sim, e: Dictionary) -> void:
	if e.type in MOVES_THINGS:
		_shelves.clear()
	match e.type:
		&"entered":
			Hands.left_place(sim, sim.person(e.actor), e.data.from)
		&"rescued":
			Hands.leave_tools(sim, sim.person(e.actor))
		&"cooked":
			wear.cooked(sim, e)
		&"ate":
			wear.ate(sim, e)
		&"paid":
			if e.data.why == "wage":
				rent.payday(sim, sim.person(e.actor), e.data.amount)
		&"died":
			var p: Person = sim.person(e.actor)
			var heirs: Array[Person] = Rent.adults_of(sim, p.home)
			var heir: Person = heirs[0] if not heirs.is_empty() else null
			jobs.died(sim, p, heir)
			Accounts.inherit(sim, p, heirs)
			Hands.died(sim, p, heir)


# --- Saving ---

func to_dict() -> Dictionary:
	return {
		"quarter": _quarter,
		"level": shops.prices.level.duplicate(), "wanted": shops.prices.wanted.duplicate(), "open": shops.open.duplicate(),
		"asked": supply.asked.duplicate(), "made_at": supply.made_at.duplicate(), "delivered": supply.delivered.duplicate(),
		"staff": jobs.staff.duplicate(true), "owed": jobs.owed.duplicate(true), "unpaid_min": jobs.unpaid_min.duplicate(),
		"effort": jobs.effort.duplicate(), "practised": jobs.practised.duplicate(true), "fired": jobs.fired.duplicate(true),
		"late": rent.late.duplicate(true), "breaking": wear.breaking.duplicate(),
	}


func from_dict(d: Dictionary) -> void:
	shops.forget_boxes()
	_shelves.clear()
	wear.breaking.assign(d.get("breaking", []))
	_quarter = d.get("quarter", -1)
	for row: Array in [[shops.prices, "level"], [shops.prices, "wanted"], [shops, "open"], [supply, "asked"], [supply, "made_at"], [supply, "delivered"], [jobs, "staff"], [jobs, "owed"], [jobs, "unpaid_min"], [jobs, "effort"], [jobs, "practised"], [jobs, "fired"], [rent, "late"]]:
		(row[0] as RefCounted).set(row[1], (d.get(row[1], {}) as Dictionary).duplicate(true))
