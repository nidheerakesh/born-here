class_name DishNames extends RefCounted
## Works out what somebody has made. Never fails: food nobody has a name for gets an honest description.

static var _kinds: Dictionary = Ingredients.kinds
static var _r: Dictionary = Ingredients.all.read
static var _fr: Dictionary = Ingredients.all.fry

## Limits that several dishes share.
const HOT_C: float = 45.0
const FRIED_MIN: float = 0.5
const STEAMED_MIN: float = 1.0
const DONE: float = 0.75
const RICE_DONE: float = 0.8
const VEG_DONE: float = 0.7
const SWEET_G: float = 4.0
const OILY_ML: float = 4.0
## Water per gram of dry rice: below, the grains are dry. Above, they float.
const DRY_RICE: float = 0.5
const WET_RICE: float = 1.6


## The facts about a vessel that names and scores are built from.
## Seasonings and a sensible amount of flavouring (garlic, curry leaves) are not main ingredients.
## `without` leaves one kind out, as if it were a flavouring.
static func read(v: Dictionary, without: String = "") -> Dictionary:
	var m: float = maxf(1.0, KitchenRules.mass(v))
	var solid: float = KitchenRules.solids(v)
	var strong: bool = _aroma_is_the_food(v)
	var mains: Array[Dictionary] = []
	var total: float = 0.0
	for i: Dictionary in v.items:
		var d: Dictionary = _kinds[i.k]
		if d.has("seas") or i.k == without or (d.has("aroma") and not strong):
			continue
		mains.append(i)
		total += i.g
	var brown: float = _mean(mains if not mains.is_empty() else v.items, "brown")
	var raws: Array[Dictionary] = []
	for i: Dictionary in mains:
		if i.g > total * _r.main_share:
			brown = maxf(brown, i.brown)
		if i.cook < _r.raw and not _kinds[i.k].has("eaten_raw"):
			raws.append(i)
	var sweet: float = v.milk * _r.milk_sweet
	var spice: float = 0.0
	for i: Dictionary in v.items:
		sweet += i.g * Ingredients.num(i.k, "sweet")
		spice += i.g * Ingredients.num(i.k, "hot")
	return {
		"m": m, "mains": mains, "M": total, "ks": _by_weight(v, mains), "raws": raws, "brown": brown,
		"free": v.water / maxf(1.0, total),
		"oil": v.oil / maxf(1.0, solid + v.water),
		"deep": v.water < _r.deep_water_ml and (v.df > _r.deep_min or (v.oil > solid * _fr.deep_share and v.oil > _fr.deep_ml)),
		"milky": (v.milk > v.water * _r.milky_water and v.milk > _r.milky_ml) or (v.milk > _r.milky_much_ml and v.milk > total * _r.milky_food),
		"sweet": sweet / m * 100.0,
		"salt": KitchenRules.grams(v, "salt") / m * 100.0,
		"spice": spice / m * 100.0,
		"cooked": _mean(mains, "cook"),
		"scr": KitchenRules.avg(v, "egg", "scr"),
		"beat": KitchenRules.avg(v, "egg", "beat"),
	}


## The name of a dish people know, or "".
static func dish(v: Dictionary, r: Dictionary) -> String:
	var ks: Array = r.ks
	var plate: Array = side_by_side(v)
	if not plate.is_empty():
		return cap(join(plate).to_lower())
	if ks.is_empty():
		return _no_solids(v, r)
	if KitchenRules.avg(v, "egg", "shell") > 0.0:
		if ks != ["egg"]:
			return ""
		var c: float = KitchenRules.avg(v, "egg", "cook")
		return "Boiled egg" if c >= 0.95 else "Soft boiled egg" if c >= 0.45 else "Raw egg in its shell"
	if ks.has("tea"):
		return _tea(v, ks)
	if ks.has("banana"):
		return _banana(v, r)
	if ks.has("chicken"):
		return _chicken(v, r)
	if _is_tomato_broth(v, r):
		return "Peppery tomato broth"
	if ks.has("lentils"):
		return _lentils(v, r)
	if ks.has("coconut"):
		return _coconut(v, r)
	if v.water > 20.0 and ks.all(func(k: String) -> bool: return _kinds[k].has("aroma")):
		if r.milky:
			return cap(_words(ks)) + " milk"
		if v.milk == 0.0:
			return cap(_words(ks)) + " water"
	return _classic(v, r)


## The names of dishes that were put beside each other on a plate, while both are still there.
## They stop counting when most of one is gone, or when the plate is flooded.
static func side_by_side(v: Dictionary) -> Array:
	if v.served.is_empty():
		return []
	var limit: Dictionary = Ingredients.all.side_by_side
	var least: float = INF
	var most: float = 0.0
	for k: String in v.served.g:
		var left: float = KitchenRules.grams(v, k) / v.served.g[k]
		least = minf(least, left)
		most = maxf(most, left)
	if most == 0.0 or least < most * limit.least_left:
		return []
	if v.water + v.oil - v.served.wet * most > KitchenRules.mass(v) * limit.splash:
		return []
	return v.served.names


## What to remember in `served` about a plate that holds these dishes.
static func serve(v: Dictionary, names: Array) -> Dictionary:
	var g: Dictionary = {}
	for i: Dictionary in v.items:
		if not _kinds[i.k].has("seas") and not _kinds[i.k].has("aroma"):
			g[i.k] = g.get(i.k, 0.0) + i.g
	return {"names": names, "g": g, "wet": v.water + v.oil}


## What it honestly is, when it has no name: "Fish, chocolate and rice porridge".
static func honest(v: Dictionary, r: Dictionary) -> String:
	var names: Array = r.ks.map(Ingredients.word).slice(0, 4)
	var body: float = KitchenRules.grams(v, "rice") * KitchenRules.avg(v, "rice", "cook") + KitchenRules.grams(v, "flour")
	for k: String in ["potato", "lentils"]:
		body += KitchenRules.grams(v, k) * KitchenRules.avg(v, k, "mush")
	var cold: bool = r.cooked < 0.12 and v.fry < 0.3
	var form: String
	if r.free > 2.2:
		form = "porridge" if body > r.M * 0.3 else "water" if cold else "soup"
	elif r.free > 0.5:
		if body > r.M * 0.2:
			form = "slop" if cold else "porridge"
		else:
			form = "mix in liquid" if cold else "stew"
	elif v.fry > FRIED_MIN:
		form = "deep fry" if r.deep else "stir fry" if r.scr > 0.3 or v.mixed > 0.0 else "fry"
	elif v.stm > STEAMED_MIN:
		form = "steamed mix"
	else:
		form = "mix" if cold else "mash"
	var words: Array = ["sugary" if r.sweet > 5.0 else "", "milky" if r.milky else "", join(names), form]
	return cap(" ".join(words.filter(func(w: String) -> bool: return w != "")))


static func join(a: Array) -> String:
	if a.size() < 2:
		return "".join(a)
	return ", ".join(a.slice(0, -1)) + " and " + a[-1]


static func cap(s: String) -> String:
	return s.left(1).to_upper() + s.substr(1)


# --- Dishes of the prototype, with the same rules ---

static func _no_solids(v: Dictionary, r: Dictionary) -> String:
	var sugar: float = KitchenRules.grams(v, "sugar")
	var hot: bool = v.T > HOT_C
	var chilli: bool = KitchenRules.has(v, "chilli")
	if v.water < 1.0 and v.oil > 0.0:
		return "Hot oil" if hot else "A spoon of oil"
	if sugar > SWEET_G and v.water < sugar * 0.3:
		return "Caramel" if KitchenRules.avg(v, "sugar", "brown") > 0.2 else "A pile of sugar"
	if r.milky:
		var with: Array = ["chilli"] if chilli else []
		if KitchenRules.has(v, "turmeric"):
			with.append("turmeric")
		return ("Warm" if hot else "Cold") + (" sweet milk" if sugar > SWEET_G else " milk") + (" with " + join(with) if with else "")
	if v.water > 1.0:
		if sugar > SWEET_G:
			return "Sugar syrup"
		if KitchenRules.has(v, "salt"):
			return "Salt water"
		if chilli:
			return "Chilli water"
		if _spiced(v):
			return "Spiced water"
		return "Hot water" if hot else "Water"
	var names: Array = []
	for i: Dictionary in v.items:
		if Ingredients.word(i.k) not in names:
			names.append(Ingredients.word(i.k))
	return cap(join(names))


static func _classic(v: Dictionary, r: Dictionary) -> String:
	var ks: Array = r.ks
	var free: float = r.free
	var milky: bool = r.milky
	var sug: bool = KitchenRules.grams(v, "sugar") > SWEET_G
	var hot: bool = v.T > HOT_C
	var dry: bool = v.fry > FRIED_MIN
	var oily: bool = v.oil > OILY_ML or v.ol > 0
	var db: int = KitchenRules.dough(v)
	if ks.has("rice"):
		if _c(v, "rice") < RICE_DONE:
			if ks.size() == 1 and free > 0.5:
				return "Undercooked rice in water" if hot else "Rice soaking in water"
			return ""
		if KitchenRules.grams(v, "rice") > r.M * 0.3:
			return _rice(v, r, sug, dry, oily)
	if ks.has("egg") and (milky or (v.milk > 25.0 and db == 0)) and _only(ks, ["egg", "choc"]) and v.water > KitchenRules.grams(v, "egg") * 0.35:
		if not _done(v, "egg"):
			return "Warm eggnog, egg still raw" if hot else ""
		if r.beat > 0.5 and r.scr < 0.5 and v.stm > STEAMED_MIN:
			return "Chocolate custard" if ks.has("choc") else "Custard" if sug else "Plain egg custard"
		return "Curdled egg in milk" if r.scr > 0.3 or r.beat == 0.0 else "Runny custard"
	if ks.has("flour"):
		if db != 0:
			return _dough(v, r, db, sug, dry)
		if ks.size() == 1:
			if v.water < 2.0:
				return "Roasted flour" if KitchenRules.avg(v, "flour", "brown") > 0.15 else "Dry flour"
			if _c(v, "flour") > 0.6:
				return "White sauce" if milky else "Sweet flour porridge" if sug else "Flour porridge"
			return "Lumpy flour water"
	if ks == ["egg"]:
		return _egg(v, r, hot)
	if ks.has("egg") and _only(ks, ["egg", "onion", "tomato", "potato"]) and not milky and not sug and _all_done(v, ks):
		var rest: Array = _less(ks, ["egg"])
		if free > 0.45:
			return "Egg curry"
		if r.scr > 0.25:
			return "Scrambled egg with potato" if rest == ["potato"] else "Spiced scrambled egg"
		if r.beat > 0.4:
			return cap(_words(rest)) + " omelette"
		return "Egg roast with " + _words(rest)
	if ks == ["choc"]:
		if milky:
			return "Hot chocolate" if hot else "Chocolate in cold milk"
		if v.water > 20.0:
			return "Thin chocolate water"
		return "Melted chocolate" if _c(v, "choc") > 0.5 else "Chocolate"
	if milky or sug:
		return ""
	if ks == ["potato"]:
		return _potato(v, r, dry, oily)
	if ks == ["fish"]:
		if not _done(v, "fish"):
			return "Raw fish" if _c(v, "fish") < 0.15 else ""
		if v.stm > STEAMED_MIN and not dry:
			return "Steamed fish"
		if dry:
			return "Fish fry" if oily else "Dry roasted fish"
		if free > 0.6:
			return "Thin fish curry" if _spiced(v) else "Fish soup"
		return "Boiled fish"
	if _only(ks, ["onion", "tomato", "potato", "fish"]):
		return _vegetables(v, r, dry, oily)
	return ""


static func _rice(v: Dictionary, r: Dictionary, sug: bool, dry: bool, oily: bool) -> String:
	var ks: Array = r.ks
	var wet: float = r.free * r.M / KitchenRules.grams(v, "rice")
	if _only(ks, ["rice", "choc"]) and r.milky:
		return "Chocolate rice pudding" if ks.has("choc") else "Rice pudding" if sug else "Milk rice"
	if ks == ["rice"]:
		if KitchenRules.grams(v, "sugar") > 8.0:
			return "Sweet rice porridge" if wet > 1.2 else "Sweet rice"
		if wet > WET_RICE:
			return "Rice porridge"
		if oily and dry:
			return "Fried rice"
		if wet > 0.35:
			return "Soggy rice"
		return "Mushy rice" if KitchenRules.avg(v, "rice", "mush") > 0.55 else "Plain rice"
	if not _only(ks, ["rice", "egg", "onion", "tomato", "potato", "fish"]) or r.milky or sug:
		return ""
	var rest: Array = _less(ks, ["rice"])
	if not _all_done(v, rest):
		return ""
	if wet < DRY_RICE and (oily or dry):
		if ks.has("egg"):
			return "Egg fried rice" + (" with " + _words(_less(rest, ["egg"])) if rest.size() > 1 else "")
		if ks.has("tomato"):
			return "Tomato rice"
		if ks.has("fish"):
			return "Fish fried rice"
		return "Fried rice with " + _words(rest)
	return ("Rice porridge with " if wet > WET_RICE else "Rice with ") + _words(rest)


static func _dough(v: Dictionary, r: Dictionary, db: int, sug: bool, dry: bool) -> String:
	var ks: Array = r.ks
	var c: float = _c(v, "flour")
	var hyd: float = KitchenRules.avg(v, "flour", "hyd")
	if _only(ks, ["flour", "egg", "choc", "onion", "potato"]):
		if v.stm > STEAMED_MIN and c > 0.7:
			return "Steamed chocolate cake" if ks.has("choc") else "Steamed cake" if sug else "Steamed dumpling"
		if v.boil > 2.0 and v.id != "pan" and not dry and c > 0.6:
			return "Boiled dumplings" if r.free < 1.0 else "Flour porridge"
		if dry and c > 0.25:
			if v.flat == 1:
				return "Puri" if r.deep else "Paratha" if r.oil > 0.06 else "Potato flatbread" if ks.has("potato") else "Flatbread"
			if hyd <= 1.0:
				return "Fried dough balls" if r.deep else "Thick pan bread"
			if ks.has("onion") or ks.has("potato"):
				return "Savoury pancake with " + _words(_less(ks, ["flour", "egg"]))
			if ks.has("choc"):
				return "Chocolate pancake"
			return "Pancake" if ks.has("egg") or v.milk > 10.0 or sug else "Crepe"
		if c < 0.3:
			if ks.size() > 1:
				return ""
			if hyd < 0.9 and v.water < KitchenRules.grams(v, "flour") * 0.22:
				return "Raw flat dough" if v.flat == 1 else "Raw dough"
			return "Raw batter"
	if c > 0.7 and v.water > 5.0 and ks == ["flour"]:
		return "White sauce" if r.milky else "Flour porridge"
	return ""


static func _egg(v: Dictionary, r: Dictionary, hot: bool) -> String:
	if not _done(v, "egg"):
		return "Runny egg" if hot and _c(v, "egg") > 0.3 else "Beaten raw egg" if r.beat > 0.0 else "Raw egg"
	if v.water > KitchenRules.grams(v, "egg"):
		return "Egg drop soup" if r.scr > 0.2 or r.beat > 0.0 else "Poached egg"
	if v.stm > STEAMED_MIN:
		return "Steamed egg"
	if r.scr > 0.3:
		return "Scrambled egg"
	return "Omelette" if r.beat > 0.5 else "Fried egg"


static func _potato(v: Dictionary, r: Dictionary, dry: bool, oily: bool) -> String:
	if not _done(v, "potato"):
		return ""
	if KitchenRules.avg(v, "potato", "mush") > 0.4:
		return "Potato soup" if r.free > 0.7 else "Mashed potato"
	if dry and r.deep:
		return "Chips" if KitchenRules.avg(v, "potato", "size") < 0.6 else "Whole fried potato"
	if dry and oily:
		return "Potato fry"
	return "Steamed potato" if v.stm > STEAMED_MIN else "Boiled potato" if v.boil > 1.0 else "Dry roasted potato"


static func _vegetables(v: Dictionary, r: Dictionary, dry: bool, oily: bool) -> String:
	var ks: Array = r.ks
	if r.cooked < 0.12 and not ks.has("fish") and not ks.has("potato"):
		if ks.size() == 2:
			return "Onion tomato salad"
		if ks.has("onion"):
			return "Chopped raw onion" if KitchenRules.avg(v, "onion", "size") < 1.0 else "Raw onion"
		return "Chopped tomato" if KitchenRules.avg(v, "tomato", "size") < 1.0 else "Tomato"
	if not _all_done(v, ks, VEG_DONE):
		return ""
	if ks.has("fish"):
		return "Fish curry" if r.free > 0.15 or ks.has("tomato") else "Fish fry with " + _words(_in_order(ks, ["onion", "tomato", "potato"]))
	if ks == ["onion"]:
		return "Fried onions" if dry or oily else "Onion soup" if r.free > 1.0 else "Boiled onion"
	if ks == ["tomato"]:
		return "Tomato soup" if r.free > 0.75 and v.boil > 1.0 else "Tomato chutney"
	if ks.has("potato"):
		return "Potato curry" if r.free > 0.2 else "Potato fry with " + _words(_in_order(ks, ["onion", "tomato"]))
	return "Tomato onion soup" if r.free > 1.2 else "Tomato onion curry"


# --- Dishes with the newer ingredients ---

static func _tea(v: Dictionary, ks: Array) -> String:
	if ks != ["tea"]:
		return ""
	if v.water < 5.0:
		return "Dry tea leaves"
	var milk: bool = v.milk > 10.0
	if _c(v, "tea") < 0.5:
		return "Weak tea" if v.T > HOT_C else "Tea leaves in cold " + ("milk" if milk else "water")
	return "Milk tea" if milk else "Tea"


static func _banana(v: Dictionary, r: Dictionary) -> String:
	var ks: Array = r.ks
	var dry: bool = v.fry > FRIED_MIN
	var done: bool = _done(v, "banana")
	if _only(ks, ["banana", "coconut"]):
		var with: String = " with coconut" if ks.has("coconut") else ""
		if r.milky or (with != "" and r.free > 0.3):
			if v.T > HOT_C and KitchenRules.grams(v, "sugar") > SWEET_G:
				return "Banana pudding"
			return ("Banana in milk" if v.T <= HOT_C else "Banana in warm milk") + with if r.milky else ""
		if with != "":
			return "Banana" + with if v.water < 5.0 and not dry else ""
		if dry and (done or r.brown > 0.1):
			return "Banana fry" if v.oil > OILY_ML or v.ol > 0 else "Roasted banana"
		if done:
			return "Steamed banana" if v.stm > STEAMED_MIN else "Boiled banana"
		if v.water < 5.0:
			return "Banana" if KitchenRules.avg(v, "banana", "size") >= 1.0 else "Sliced banana"
		return ""
	if ks.has("flour") and _only(ks, ["banana", "flour", "egg", "coconut"]):
		if dry and KitchenRules.dough(v) != 0 and _c(v, "flour") > 0.6:
			return "Banana fritters" if r.deep else "Banana pancake"
		if v.stm > STEAMED_MIN and _c(v, "flour") > 0.7:
			return "Steamed coconut roll with banana" if ks.has("coconut") else "Steamed banana cake"
	if _only(ks, ["banana", "rice", "coconut"]) and ks.size() == 3 and v.stm > STEAMED_MIN and _c(v, "rice") >= RICE_DONE:
		return "Steamed coconut roll with banana"
	return ""


static func _chicken(v: Dictionary, r: Dictionary) -> String:
	var ks: Array = r.ks
	var dry: bool = v.fry > FRIED_MIN
	var oily: bool = v.oil > OILY_ML or v.ol > 0
	var c: float = _c(v, "chicken")
	if r.milky or KitchenRules.grams(v, "sugar") > 9.0:
		return ""
	if ks.has("rice"):
		var rest: Array = _less(ks, ["rice"])
		if not _only(rest, ["chicken", "egg", "onion", "tomato", "potato", "coconut"]) or _c(v, "rice") < RICE_DONE or not _all_done(v, _less(rest, ["coconut"]), VEG_DONE) or c < 0.8:
			return ""
		var wet: float = r.free * r.M / KitchenRules.grams(v, "rice")
		if wet < DRY_RICE and dry and oily:
			return "Chicken fried rice"
		return ("Rice porridge with " if wet > WET_RICE else "Rice with ") + _words(rest)
	if ks.has("flour"):
		return "Crispy fried chicken" if _only(ks, ["chicken", "flour", "egg"]) and dry and r.deep and c >= 0.8 else ""
	if not _only(ks, ["chicken", "onion", "tomato", "potato", "coconut"]):
		return ""
	var plain: bool = ks.size() == 1
	if c < 0.15:
		return "Raw chicken" if plain else ""
	if not _all_done(v, _less(ks, ["chicken", "coconut"]), VEG_DONE):
		return ""
	var name: String = "Chicken curry"
	if v.stm > STEAMED_MIN and not dry:
		name = "Steamed chicken"
	elif plain and dry:
		name = "Chicken fry" if oily else "Dry roasted chicken"
	elif plain and not _spiced(v):
		name = "Chicken soup" if r.free > 0.6 else "Boiled chicken"
	elif not plain and r.free <= 0.15 and not ks.has("tomato"):
		name = "Chicken fry with " + _words(_less(ks, ["chicken"]))
	return name if c >= 0.8 else "Undercooked " + name.to_lower()


static func _lentils(v: Dictionary, r: Dictionary) -> String:
	var ks: Array = r.ks
	var c: float = _c(v, "lentils")
	var sug: bool = KitchenRules.grams(v, "sugar") > 9.0
	if ks == ["lentils"] and c < 0.8:
		if v.water < 2.0 and c < 0.15:
			return "Roasted lentils" if r.brown > 0.15 else "Dry lentils"
		if r.free > 0.3:
			return "Undercooked lentil stew" if v.T > HOT_C or c > 0.2 else "Lentils soaking in water"
		return ""
	if c < 0.8:
		return ""
	if sug:
		return "Sweet lentil pudding" if _only(ks, ["lentils", "coconut", "rice"]) else ""
	if r.milky:
		return ""
	if ks.has("rice"):
		var rest: Array = _less(ks, ["rice", "lentils", "coconut"])
		if _only(rest, ["onion", "tomato", "potato", "egg"]) and _c(v, "rice") >= RICE_DONE and _all_done(v, rest, VEG_DONE):
			return "Rice and lentil stew" + (" with " + _words(rest) if rest else "")
		return ""
	var veg: Array = _less(ks, ["lentils", "coconut"])
	if not _only(veg, ["onion", "tomato", "potato", "egg"]) or not _all_done(v, veg, VEG_DONE) or KitchenRules.grams(v, "lentils") < r.M * 0.2:
		return ""
	if r.free > 4.0:
		return "Lentil soup"
	if r.free < 0.1 and v.fry > FRIED_MIN:
		return "Fried lentils" if v.oil > OILY_ML or v.ol > 0 else "Thick lentils"
	# Sour lentil and vegetable stew is sour with tomato, has vegetables in it, and its powder is mostly coriander and chilli.
	if veg.has("tomato") and (veg.has("onion") or veg.has("potato")) and not veg.has("egg") and KitchenRules.has(v, "coriander") and _hot(v):
		return "Sour lentil and vegetable stew"
	var extra: Array = _in_order(veg, ["potato", "egg"])
	return "Lentil stew with " + _words(extra) if extra else "Lentil stew"


## A thin, sour, peppery broth: tomato soup has neither the heat nor the leaves and garlic.
static func _is_tomato_broth(v: Dictionary, r: Dictionary) -> bool:
	var ks: Array = r.ks
	return ks.has("tomato") and _only(ks, ["tomato", "lentils"]) and KitchenRules.grams(v, "lentils") < r.M * 0.35 \
		and r.free > 0.75 and v.boil > 1.0 and not r.milky and _all_done(v, ks, VEG_DONE) and _hot(v) \
		and (KitchenRules.has(v, "garlic") or KitchenRules.has(v, "curry_leaves"))


static func _coconut(v: Dictionary, r: Dictionary) -> String:
	var ks: Array = r.ks
	var rest: Array = _less(ks, ["coconut"])
	var sug: bool = KitchenRules.grams(v, "sugar") > SWEET_G
	var fine: bool = KitchenRules.avg(v, "coconut", "size") < 0.3
	if _only(rest, ["onion", "tomato"]) and fine and r.free < 1.5 and not sug and not r.milky and KitchenRules.grams(v, "coconut") > r.M * 0.4 and (_spiced(v) or _flavoured(v)):
		return "Coconut chutney"
	if rest.is_empty():
		if v.water > KitchenRules.grams(v, "coconut") * 1.5:
			return "Coconut in " + ("milk" if r.milky else "water")
		if KitchenRules.avg(v, "coconut", "brown") > 0.15:
			return "Roasted coconut"
		return "Sweet coconut" if sug else "Grated coconut" if fine else "Coconut"
	if rest == ["rice"] and _c(v, "rice") >= RICE_DONE:
		var wet: float = r.free * r.M / KitchenRules.grams(v, "rice")
		if v.stm > STEAMED_MIN:
			return "Steamed coconut roll"
		if sug or r.milky:
			return "Sweet coconut rice" if not r.milky and wet < DRY_RICE else "Rice pudding" if sug else "Milk rice"
		return "Rice porridge with coconut" if wet > WET_RICE else "Coconut rice"
	if rest == ["flour"] and v.stm > STEAMED_MIN and _c(v, "flour") > 0.7:
		return "Steamed coconut roll" if KitchenRules.avg(v, "flour", "hyd") < 1.0 else "Steamed coconut cake"
	if KitchenRules.grams(v, "coconut") > r.M * 0.6:
		return ""
	# Coconut goes into many dishes: a curry stays a curry, anything else is "with coconut".
	var base: String = _classic(v, read(v, "coconut"))
	if base == "" or "curry" in base:
		return base
	if base in ["Fish soup", "Boiled fish"]:
		return "Fish curry"
	if " with " in base:
		return base.replace(" and ", ", ") + " and coconut"
	return base + " with coconut"


# --- Small helpers ---

static func _c(v: Dictionary, kind: String) -> float:
	return KitchenRules.avg(v, kind, "cook")


static func _done(v: Dictionary, kind: String) -> bool:
	return _c(v, kind) >= DONE


static func _all_done(v: Dictionary, ks: Array, at: float = DONE) -> bool:
	return ks.all(func(k: String) -> bool: return _c(v, k) >= at)


static func _only(ks: Array, allowed: Array) -> bool:
	return ks.all(func(k: String) -> bool: return k in allowed)


static func _less(ks: Array, out: Array) -> Array:
	return ks.filter(func(k: String) -> bool: return k not in out)


static func _in_order(ks: Array, order: Array) -> Array:
	return order.filter(func(k: String) -> bool: return k in ks)


static func _words(ks: Array) -> String:
	return join(ks.map(Ingredients.word))


static func _hot(v: Dictionary) -> bool:
	return KitchenRules.has(v, "chilli") or KitchenRules.has(v, "green_chilli")


static func _spiced(v: Dictionary) -> bool:
	return ["chilli", "green_chilli", "coriander", "turmeric"].any(func(k: String) -> bool: return KitchenRules.has(v, k))


static func _flavoured(v: Dictionary) -> bool:
	return ["garlic", "ginger", "curry_leaves"].any(func(k: String) -> bool: return KitchenRules.has(v, k))


## A little garlic flavours a dish. A bowl of garlic is a bowl of garlic.
static func _aroma_is_the_food(v: Dictionary) -> bool:
	var aroma: float = 0.0
	var others: bool = false
	for i: Dictionary in v.items:
		if _kinds[i.k].has("aroma"):
			aroma += i.g * (1.0 + i.hyd)
		elif not _kinds[i.k].has("seas"):
			others = true
	return aroma > 0.0 and (not others or aroma > Ingredients.all.aroma_max * (KitchenRules.mass(v) - aroma))


static func _mean(lots: Array, field: String) -> float:
	var total: float = 0.0
	var sum: float = 0.0
	for i: Dictionary in lots:
		total += i.g
		sum += i.g * i[field]
	return sum / total if total > 0.0 else 0.0


## The kinds among the main ingredients, most first.
static func _by_weight(v: Dictionary, mains: Array[Dictionary]) -> Array:
	var ks: Array = []
	for i: Dictionary in mains:
		if i.k not in ks:
			ks.append(i.k)
	var first: Array = ks.duplicate()
	ks.sort_custom(func(a: String, b: String) -> bool:
		var x: float = KitchenRules.grams(v, a)
		var y: float = KitchenRules.grams(v, b)
		return x > y if x != y else first.find(a) < first.find(b))
	return ks
