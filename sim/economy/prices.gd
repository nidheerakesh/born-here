extends RefCounted
## What things cost. Each shop has a level per kind that rises when it runs short
## or sells fast, and eases back when it does not.

const Wear: GDScript = preload("res://sim/economy/wear.gd")

## {"shop:market/rice": 1.0}
var level: Dictionary = {}
## How much was asked for in about the last working day, by the same keys.
var wanted: Dictionary = {}


static func base(kind: String) -> float:
	var row: Dictionary = Data.dict("prices").get(kind, {})
	return row.get("each", row.get("per_g", 0.0))


func level_of(shop: String, kind: String) -> float:
	return level.get(shop + "/" + kind, 1.0)


## Rupees to buy this much from a shop now.
func cost(shop: String, kind: String, amount: float) -> int:
	return maxi(1, ceili(base(kind) * level_of(shop, kind) * amount - 0.01))


## Rupees the shop gives for it. Never more than it could ever be bought back for.
func offer(shop: String, kind: String, amount: float) -> int:
	return floori(base(kind) * minf(level_of(shop, kind), 1.0) * float(Data.dict("shops").pricing.buy_share) * amount + 0.01)


func note_demand(shop: String, kind: String, amount: float) -> void:
	var k: String = shop + "/" + kind
	wanted[k] = float(wanted.get(k, 0.0)) + amount


## The same for one thing, which is worth less the more it is worn.
func cost_of(shop: String, i: Item, amount: float) -> int:
	return cost(shop, i.kind, amount * Wear.left(i))


func offer_of(shop: String, i: Item, amount: float) -> int:
	return offer(shop, i.kind, amount * Wear.left(i))


## Once per open hour and kind. `part` is how much of the working day that hour is.
func ease_level(shop: String, kind: String, have: float, goods: Dictionary, part: float) -> void:
	var r: Dictionary = Data.dict("shops").pricing
	var k: String = shop + "/" + kind
	var normal: float = goods.get("usual", 0.0)
	var lately: float = wanted.get(k, normal)
	var short: float = clampf(1.0 - have / (float(r.enough) * float(goods.keep)), 0.0, 1.0)
	var rush: float = clampf(lately / normal - 1.0, -1.0, 1.0) if normal > 0.0 else 0.0
	var target: float = clampf(1.0 + float(r.short_pull) * short + float(r.demand_pull) * rush, float(r.lowest), float(r.highest))
	level[k] = lerpf(level_of(shop, kind), target, float(r.ease_per_hour))
	wanted[k] = lately * (1.0 - part)
