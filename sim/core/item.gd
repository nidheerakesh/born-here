class_name Item extends RefCounted
## One thing in the world. It is always in exactly one place, given by `where`:
##   {in = "place", place = "home", pos = Vector3}
##   {in = "person", id = 3, slot = "hands" or "bag"}
##   {in = "item", id = 12}                      inside a shelf, stall or bag
## Only Sim.move_item changes `where`.

var id: int
var kind: String
## Grams, millilitres or a count, see "unit" in data/items.json.
var amount: float
var state: Dictionary = {}
## Account key: "p:3", "shop:market", or "" for nobody.
var owner: String = ""
var where: Dictionary = {}


func def() -> Dictionary:
	return Data.dict("items").get(kind, {})


func grams() -> float:
	var d: Dictionary = def()
	return amount if d.get("unit", "g") != "count" else amount * float(d.get("weight_g", 0.0))


func to_dict() -> Dictionary:
	return {"id": id, "kind": kind, "amount": amount, "state": state.duplicate(true), "owner": owner, "where": where.duplicate(true)}


static func from_dict(d: Dictionary) -> Item:
	var i: Item = Item.new()
	i.id = d.id
	i.kind = d.kind
	i.amount = d.amount
	i.state = (d.state as Dictionary).duplicate(true)
	i.owner = d.owner
	i.where = (d.where as Dictionary).duplicate(true)
	return i
