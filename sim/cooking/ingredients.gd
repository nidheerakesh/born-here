class_name Ingredients extends RefCounted
## Everything in data/ingredients.json, read once.

static var all: Dictionary = Data.dict("ingredients")
static var kinds: Dictionary = all.kinds


static func has(kind: String) -> bool:
	return kinds.has(kind)


## A number from an ingredient's row, 0 when the row does not have it.
static func num(kind: String, field: String) -> float:
	return float(kinds[kind].get(field, 0.0))


static func yes(kind: String, field: String) -> bool:
	return kinds[kind].has(field)


## The name inside a sentence: "onion", "chilli".
static func word(kind: String) -> String:
	return kinds[kind].get("name", String(kinds[kind].n).to_lower())


## Grams (or ml) in one piece or spoon.
static func unit(kind: String) -> float:
	return float(kinds[kind].u)
