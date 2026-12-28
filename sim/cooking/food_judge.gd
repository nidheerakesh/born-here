class_name FoodJudge extends RefCounted
## Scores food from 0 to 100 and says why.

static var _kinds: Dictionary = Ingredients.kinds
static var _j: Dictionary = Ingredients.all.judge
static var _s: Dictionary = Ingredients.all.status
static var _sp: Dictionary = Ingredients.all.spoil

const NOT_A_MEAL: Array[String] = ["Raw ", "Dry flour", "Dry lentils", "Dry tea", "Lumpy", "Under", "A spoon", "Hot oil", "A pile", "Tea leaves in", "Lentils soaking"]
## Names that already say the flour is not cooked.
const SAYS_RAW: Array[String] = ["Raw", "Dry", "Lumpy"]


## {name, known, taste, fill, gentle, safe, kcal, why, read}, or {} when the vessel is empty.
## A serving is scored for what it holds itself. Only its name comes from the whole batch.
static func judge(v: Dictionary) -> Dictionary:
	if KitchenRules.empty(v):
		return {}
	var r: Dictionary = DishNames.read(v)
	var batch: Dictionary = KitchenRules.batch(v)
	var of: Dictionary = r if is_same(batch, v) else DishNames.read(batch)
	var ks: Array = r.ks
	var known: String = DishNames.dish(batch, of)
	var why: Array[String] = []
	var b: float = r.brown
	var salt: float = r.salt
	var savoury: bool = ks.any(func(k: String) -> bool: return _kinds[k].has("savoury")) or (ks.has("coconut") and ks.size() > 1)
	var sweet: bool = r.sweet > _j.sweet_from

	var taste: float = _j.known if known != "" else _j.unknown
	if NOT_A_MEAL.any(func(s: String) -> bool: return known.begins_with(s)):
		taste = _j.not_a_meal
	if savoury and not sweet:
		if salt < _j.salt_low:
			taste -= _j.salt_bad
			why.append("It tastes flat.")
		elif salt <= _j.salt_high:
			taste += _j.salt_good
			why.append("The salt is right.")
	if salt > _j.salt_high:
		taste -= (salt - _j.salt_high) * _j.salt_over
		why.append("Too much salt.")
	if sweet and not ks.has("fish") and not ks.has("onion"):
		taste += _j.sweet_good
	if r.sweet > _j.sweet_high:
		taste -= _j.sweet_over
		why.append("Painfully sweet.")
	if r.spice > 0.0 and not sweet:
		if r.spice <= _j.spice_high:
			taste += _j.spice_good
		else:
			taste -= (r.spice - _j.spice_high) * _j.spice_over
			why.append("Your mouth is on fire.")
	if v.fry > _j.fried_min and b > _j.browned_from and b < _j.browned_to:
		taste += _j.browned
		why.append("Nicely browned.")
	if b > _j.dark:
		taste -= (b - _j.dark) * _j.bitter
		why.append("It tastes of smoke and ash." if b > _j.burnt else "A little bitter from the heat.")
	var fights: Array = _clashes(v)
	if not fights.is_empty():
		taste -= _j.clash * fights.size()
		why.append("%s and %s fight each other." % [DishNames.cap(Ingredients.word(fights[0][0])), Ingredients.word(fights[0][1])])
	var raw: Array = r.raws.filter(func(i: Dictionary) -> bool: return not _kinds[i.k].has("raw_ok"))
	var told: Array[String] = []
	for i: Dictionary in raw:
		if i.k in told:
			continue
		told.append(i.k)
		var c: float = KitchenRules.avg(v, i.k, "cook")
		why.append(DishNames.cap(Ingredients.word(i.k)) + (" are" if _kinds[i.k].has("plural") else " is") + (" raw." if c < _j.raw_c else " mostly raw." if c < _j.half_c else " not quite done."))
		taste -= _j.raw if c < _j.half_c else _j.nearly
	if r.oil > _j.greasy_from and not r.deep:
		taste -= _j.greasy
		why.append("Greasy.")
	if KitchenRules.avg(v, "rice", "mush") > _j.mushy and r.free > _j.wet:
		why.append("The grains have gone soft and broken.")
	taste += _flavour(v, r, savoury, sweet, why)
	if ks == ["tea"] and known.ends_with("ea"):
		taste += _brew(v, known, why)

	var gone: Dictionary = _gone_off(v)
	taste -= gone.taste
	if gone.why != "":
		why.push_front(gone.why)

	var risk: float = _risk(v, r) + gone.safe
	var safe: float = roundf(clampf(100.0 - risk, 0.0, 100.0))
	var gentle: float = _j.gentle + (_j.gentle_wet if r.free > _j.wet else 0.0) - r.oil * _j.gentle_oil - r.spice * _j.gentle_spice - (_j.gentle_brown if b > _j.gentle_brown_from else 0.0)
	gentle -= maxf(0.0, salt - _j.gentle_salt_from) * _j.gentle_salt + (100.0 - safe) * _j.gentle_unsafe
	for k: String in _kinds:
		if _kinds[k].has("gentle") and KitchenRules.has(v, k):
			gentle += _kinds[k].gentle
	gentle -= fights.size() * _j.gentle_clash + (_j.gentle_deep if r.deep else 0.0)
	if not savoury and r.M == 0.0 and v.milk == 0.0:
		gentle = minf(gentle, _j.gentle_no_food)
	if not raw.is_empty():
		gentle -= _j.gentle_raw

	var energy: float = kcal(v, r)
	if why.is_empty():
		why.append("Nothing wrong with it, nothing special either.")
	return {
		"name": _full_name(batch, of, known), "known": known != "",
		"taste": roundf(clampf(taste, 0.0, 100.0)), "fill": roundf(clampf(energy / _j.full_kcal * 100.0, 0.0, 100.0)),
		"gentle": roundf(clampf(gentle, 0.0, 100.0)), "safe": safe,
		"kcal": energy, "why": why.slice(0, 4), "read": r,
	}


## The dishes on a plate, for remembering them when another one is put beside them.
## Empty when it holds something without a name, or nothing to eat.
static func dishes(v: Dictionary) -> Array:
	var plate: Array = DishNames.side_by_side(v)
	if not plate.is_empty():
		return plate.duplicate()
	if KitchenRules.empty(v):
		return []
	var whole: Dictionary = KitchenRules.batch(v)
	var r: Dictionary = DishNames.read(whole)
	var name: String = DishNames.dish(whole, r)
	if name == "" or r.ks.is_empty() or NOT_A_MEAL.any(func(s: String) -> bool: return name.begins_with(s)):
		return []
	return [name]


## Most of the oil food was deep fried in is not eaten.
static func kcal(v: Dictionary, r: Dictionary) -> float:
	var sum: float = v.milk * Ingredients.num("milk", "kcal")
	for i: Dictionary in v.items:
		sum += i.g * Ingredients.num(i.k, "kcal")
	return sum + (r.m * _j.deep_oil_eaten if r.deep else v.oil) * Ingredients.num("oil", "kcal")


## Free water and the water inside the food.
static func water_ml(v: Dictionary) -> float:
	var sum: float = v.water
	for i: Dictionary in v.items:
		sum += i.g * maxf(0.0, Ingredients.num(i.k, "water") + i.hyd - i.out * float(Ingredients.all.cook.weep_water))
	return sum


## A few words for someone looking at the vessel: "98°C, boiling, 200 ml liquid".
static func status(v: Dictionary) -> String:
	if KitchenRules.empty(v):
		return "Empty and very hot" if v.T > _s.very_hot_c else "Empty, hot" if v.T > _s.hot_c else "Empty"
	var a: Array[String] = []
	if KitchenRules.heated(v):
		var t: int = roundi(v.T)
		a.append("%d°C" % t)
		if v.id == "steam" and t > _s.steam_c:
			a.append("steaming")
		elif v.water > _s.wet_ml and t > _s.boil_c:
			a.append("boiling")
		elif v.water > _s.wet_ml and t > _s.simmer_c:
			a.append("simmering")
		elif v.heat > 0 and v.water <= _s.wet_ml and v.fry > _s.fry_min:
			a.append("frying")
	if v.water >= _s.wet_ml:
		a.append("%d ml liquid" % (roundi(v.water / _s.round_ml) * int(_s.round_ml)))
	if not a.is_empty():
		return ", ".join(a)
	match KitchenRules.dough(v):
		1: return "Flat dough" if v.flat == 1 else "Dough"
		2: return "Batter"
	return ""


## What age takes off: {taste, safe, why}. `old` is 0 to 1, `off` the share that has spoiled.
static func ageing(old: float, off: float) -> Dictionary:
	var stale: float = clampf((old - _sp.old_from) / (1.0 - _sp.old_from), 0.0, 1.0)
	var bad: float = clampf(off / _sp.off_all, 0.0, 1.0)
	return {
		"taste": maxf(stale * _sp.old_taste, bad * _sp.off_taste), "safe": maxf(stale * _sp.old_safe, bad * _sp.off_safe),
		"why": "Something in it has gone off." if bad > 0.0 else "It is not very fresh." if stale > _sp.old_says else "",
	}


# --- Inside ---

## Cooking kills no smell: spoiled food stays spoiled, and a little is enough to ruin a pot.
static func _gone_off(v: Dictionary) -> Dictionary:
	var total: float = v.milk
	var old: float = v.milk_old
	var off: float = v.milk_off
	for i: Dictionary in v.items:
		total += i.g
		old += i.g * i.old
		off += i.g * i.off
	return ageing(old / total, off / total) if total > 0.0 else ageing(0.0, 0.0)


static func _full_name(v: Dictionary, r: Dictionary, known: String) -> String:
	var name: String = known if known != "" else DishNames.honest(v, r)
	if r.brown > _j.charcoal:
		var was: String = known.to_lower() if known != "" else DishNames.join(r.ks.map(Ingredients.word))
		return "Charcoal that used to be " + (was if was != "" else "something")
	var pre: Array[String] = []
	if r.brown > _j.burnt:
		pre.append("burnt")
	elif r.brown > _j.dark:
		pre.append("very dark")
	var raw_flour: bool = r.ks.has("flour") and KitchenRules.avg(v, "flour", "cook") < _j.flour_c and not SAYS_RAW.any(func(s: String) -> bool: return known.begins_with(s))
	if (known == "" or raw_flour) and not r.raws.is_empty() and r.cooked > _j.raw_c:
		pre.append("half raw")
	if r.salt > _j.salt_name:
		pre.append("very salty")
	if r.spice > _j.spice_name:
		pre.append("fiery")
	if pre.is_empty():
		return name
	return DishNames.cap(", ".join(pre) + " " + name.left(1).to_lower() + name.substr(1))


## Pairs that ruin each other: [[a, b], ...].
static func _clashes(v: Dictionary) -> Array:
	var out: Array = []
	for c: Array in Ingredients.all.clash:
		if KitchenRules.has(v, c[0]) and (v.milk if c[1] == "milk" else KitchenRules.grams(v, c[1])) > c[2]:
			out.append(c)
	return out


## Uncooked egg, fish and above all chicken make people ill. So does ash.
static func _risk(v: Dictionary, r: Dictionary) -> float:
	var risk: float = _j.burnt_risk if r.brown > _j.burnt_risk_from else 0.0
	var seen: Array[String] = []
	for i: Dictionary in v.items:
		if i.cook >= _j.risk_until:
			continue
		risk += (1.0 - i.cook) * Ingredients.num(i.k, "risk")
		if i.k not in seen:
			seen.append(i.k)
			risk += Ingredients.num(i.k, "risk_once")
	return risk


## Spices and leaves lift a savoury dish until there is too much of them.
static func _flavour(v: Dictionary, r: Dictionary, savoury: bool, sweet: bool, why: Array[String]) -> float:
	var good: float = 0.0
	var bad: float = 0.0
	for k: String in _kinds:
		if not _kinds[k].has("best_pct") or not KitchenRules.has(v, k):
			continue
		var over: float = KitchenRules.grams(v, k) / r.m * 100.0 - _kinds[k].best_pct
		if over > 0.0:
			bad += minf(over * _j.aroma_over, _j.aroma_over_most)
			why.append("Too %s %s." % ["many" if _kinds[k].has("plural") else "much", Ingredients.word(k)])
		elif sweet and _kinds[k].has("not_sweet"):
			bad += _j.aroma_in_sweet
		elif savoury or r.ks.has("coconut") or k in ["ginger", "turmeric"]:
			good += _j.aroma
	if good > _j.aroma:
		why.append("It smells wonderful.")
	return minf(good, _j.aroma_most) - bad


## Tea is best neither thin nor stewed.
static func _brew(v: Dictionary, known: String, why: Array[String]) -> float:
	if known == "Weak tea":
		return -_j.brew
	var strength: float = KitchenRules.grams(v, "tea") / maxf(1.0, v.water) * 100.0
	if strength < _j.brew_low:
		why.append("Thin and watery.")
		return -_j.brew_over
	if strength > _j.brew_high:
		why.append("Bitter and much too strong.")
		return -_j.brew_over
	return _j.brew
