class_name KitchenRules extends RefCounted
## What happens to food in one vessel. Knows nothing about the town.
##
## A vessel is a plain Dictionary:
##   id      pot, pan, steam, bowl, plate or board
##   items   lots of solid food, see below
##   water, milk, oil     ml. Milk also counts as 0.87 water, `milk` says how milky it is
##   T, heat              °C, and the stove level under it (0 to 3)
##   mixed, flat          stirred, rolled flat
##   fry, boil, stm, df   minutes spent frying, boiling, steaming, deep frying
##   ol      1 once fried in oil. age, stir_at: minutes. next: next lot id. owed: time not stepped yet
##   part    how much of the batch that was cooked is here, so a serving keeps the name of the dish
##   served  names of the dishes put side by side on a plate, when there is more than one
## A lot is one kind of food in one condition:
##   id, k (kind), g (raw grams), size (1 whole to 0.1 fine), cook (1 = done), brown (1 = burnt),
##   hyd (water soaked up per gram), out (water given off per gram), mush, scr (scrambled),
##   beat (beaten), shell (still in it), s (a number for its looks)

static var _heated: Array = Ingredients.all.heated_vessels
static var _cracks: Array = Ingredients.all.cracks_eggs
static var _step_min: float = Ingredients.all.step_min
static var _h: Dictionary = Ingredients.all.heat
static var _ev: Dictionary = Ingredients.all.evaporate
static var _ri: Dictionary = Ingredients.all.rice
static var _fl: Dictionary = Ingredients.all.flour
static var _eg: Dictionary = Ingredients.all.egg
static var _co: Dictionary = Ingredients.all.cook
static var _br: Dictionary = Ingredients.all.brown
static var _kinds: Dictionary = Ingredients.kinds

## How alike two lots of the same food must be to become one.
const ALIKE: Dictionary = {"cook": 0.08, "brown": 0.08, "hyd": 0.12, "scr": 0.3, "beat": 0.1, "mush": 0.15}
const BLEND: Array[String] = ["cook", "brown", "hyd", "mush", "scr", "beat", "out"]
## A share this close to 1 means all of it.
const ALL: float = 0.999
const LEAST: float = 0.001


static func vessel(kind: String) -> Dictionary:
	return {"id": kind, "items": [], "water": 0.0, "milk": 0.0, "oil": 0.0, "T": float(_h.room_c), "heat": 0, "mixed": 0.0, "flat": 0, "fry": 0.0, "boil": 0.0, "stm": 0.0, "df": 0.0, "ol": 0, "age": 0.0, "stir_at": -99.0, "part": 1.0, "served": [], "next": 1, "owed": 0.0}


# --- Looking ---

static func heated(v: Dictionary) -> bool:
	return v.id in _heated


static func has(v: Dictionary, kind: String) -> bool:
	for i: Dictionary in v.items:
		if i.k == kind:
			return true
	return false


static func grams(v: Dictionary, kind: String) -> float:
	var sum: float = 0.0
	for i: Dictionary in v.items:
		if i.k == kind:
			sum += i.g
	return sum


## The average of a lot field over one kind, by weight.
static func avg(v: Dictionary, kind: String, field: String) -> float:
	var total: float = grams(v, kind)
	if total == 0.0:
		return 0.0
	var sum: float = 0.0
	for i: Dictionary in v.items:
		if i.k == kind:
			sum += i.g * i[field]
	return sum / total


static func solids(v: Dictionary) -> float:
	var sum: float = 0.0
	for i: Dictionary in v.items:
		sum += i.g * (1.0 + i.hyd)
	return sum


static func mass(v: Dictionary) -> float:
	return solids(v) + v.water + v.oil


## The true weight: mass() leaves out milk solids and counts the juice food gives off twice.
static func weight(v: Dictionary) -> float:
	var sum: float = v.water + v.oil + v.milk * (1.0 - float(_kinds.milk.water))
	for i: Dictionary in v.items:
		sum += i.g * (1.0 + i.hyd - i.out * float(_co.weep_water))
	return sum


static func empty(v: Dictionary) -> bool:
	return v.items.is_empty() and v.water < 1.0 and v.oil < 1.0


## The batch this serving came from, for rules that ask "is there more than a spoon of sugar in it".
static func batch(v: Dictionary) -> Dictionary:
	if v.part >= ALL:
		return v
	var all: Dictionary = v.duplicate(true)
	for q: String in ["water", "milk", "oil"]:
		all[q] /= v.part
	for i: Dictionary in all.items:
		i.g /= v.part
	return all


static func lot(v: Dictionary, id: int) -> Dictionary:
	for i: Dictionary in v.items:
		if i.id == id:
			return i
	return {}


## 0 no dough, 1 a ball of dough, 2 batter.
static func dough(v: Dictionary) -> int:
	var f: float = grams(v, "flour")
	if f < 10.0:
		return 0
	var hyd: float = avg(v, "flour", "hyd")
	if v.mixed == 0.0 or hyd < 0.33:
		return 0
	var big: float = 0.0
	for i: Dictionary in v.items:
		if i.k != "flour" and not _kinds[i.k].has("seas"):
			big += i.g
	if big > f * 1.6:
		return 0
	var wet: float = v.water
	if avg(v, "egg", "cook") < 0.3:
		wet += grams(v, "egg") * 0.7
	wet /= f
	if wet < 0.24 and hyd < 0.95:
		return 1
	return 2 if wet < 4.0 else 0


# --- Hands ---

## Adds grams or ml of something raw. Returns the id of the lot it went to, 0 for a liquid.
## `looks` is any whole number, kept so each lot can look a little different.
static func add(v: Dictionary, kind: String, q: float, looks: int = 0) -> int:
	var d: Dictionary = _kinds[kind]
	if v.part < 1.0:
		var before: float = mass(v)
		v.part = minf(1.0, v.part * (before + q) / before) if before > 0.0 else 1.0
	if kind == "oil":
		v.oil += q
		return 0
	if kind == "water" or kind == "milk":
		v.water += q * float(d.water)
		if kind == "milk":
			v.milk += q
		v.T -= (v.T - _h.room_c) * q / (mass(v) + _h.add_liquid_g)
		return 0
	var shell: int = 1 if kind == "egg" and v.id not in _cracks and v.milk == 0.0 else 0
	v.T -= (v.T - _h.room_c) * minf(1.0, q / (mass(v) + _h.add_solid_g))
	if not d.has("seas"):
		v.served = []
		if v.items.size() > 1:
			v.mixed *= 0.5
	for o: Dictionary in v.items:
		if o.k == kind and o.size == 1.0 and o.shell == shell and o.cook < 0.03 and o.brown < 0.03 and o.hyd < 0.05 and o.beat == 0.0:
			o.g += q
			return o.id
	v.items.append({"id": _new_id(v), "k": kind, "g": q, "size": 1.0, "cook": 0.0, "brown": 0.0, "hyd": 0.0, "out": 0.0, "mush": 0.0, "scr": 0.0, "beat": 0.0, "shell": shell, "s": looks})
	return v.next - 1


## Halves the pieces of one lot, or of everything. Eggs crack. Returns whether anything changed.
static func cut(v: Dictionary, only: int = 0) -> bool:
	var changed: bool = false
	for i: Dictionary in v.items:
		if only != 0 and i.id != only:
			continue
		if i.shell == 1:
			i.shell = 0
			changed = true
		elif _kinds[i.k].has("cuts") and i.size > 0.1:
			i.size = 0.5 if i.size > 0.9 else 0.25 if i.size > 0.4 else 0.1
			changed = true
	return changed


static func crack(v: Dictionary, only: int = 0) -> bool:
	var changed: bool = false
	for i: Dictionary in v.items:
		if i.shell == 1 and (only == 0 or i.id == only):
			i.shell = 0
			changed = true
	return changed


static func stir(v: Dictionary) -> void:
	v.mixed = 1.0
	v.flat = 0
	for i: Dictionary in v.items:
		if i.shell == 1:
			continue
		if i.k == "egg":
			if i.cook < _eg.beat_until:
				i.beat = 1.0
			else:
				i.scr = clampf(i.scr + (_eg.scramble if i.cook < _eg.scramble_until else _eg.scramble_set), 0.0, 1.0)
		elif i.k == "flour":
			var w: float = minf(v.water, maxf(0.0, _fl.stir_hyd - i.hyd) * i.g)
			v.water -= w
			i.hyd += w / i.g
		elif i.cook > _co.stir_mush_from and _kinds[i.k].has("stir_mush"):
			i.mush = clampf(i.mush + _kinds[i.k].stir_mush, 0.0, 1.0)
	v.stir_at = v.age


## Rolls dough flat. Does nothing to anything else.
static func flatten(v: Dictionary) -> bool:
	if dough(v) != 1:
		return false
	v.flat = 1
	return true


## Moves parts of some lots from `a` to `b`. `parts` is [[lot id, share 0 to 1]].
## `liquid` is the share of the water, milk and oil that goes too.
## Returns {lot id in a: lot id in b}.
static func give(a: Dictionary, b: Dictionary, parts: Array, liquid: float = 0.0) -> Dictionary:
	var map: Dictionary = {}
	parts = parts.filter(func(part: Array) -> bool: return part[1] > 0.0)
	var doughy: bool = dough(a) != 0 or dough(b) != 0
	var was_empty: bool = b.items.is_empty() and b.water < 2.0
	var held: float = mass(b)
	var metal: float = _h.vessel_g if heated(b) else 0.0
	var moved: float = 0.0
	for part: Array in parts:
		var l: Dictionary = lot(a, part[0])
		moved += l.g * part[1] * (1.0 + l.hyd)
	var coming: float = mass(a) * liquid if liquid > 0.0 else moved
	var all: float = coming + held + metal
	b.T = (b.T * (held + metal) + a.T * coming) / (all if all != 0.0 else 1.0)
	var share: float = clampf(coming / maxf(mass(a), 0.000001), 0.0, 1.0)
	b.part = clampf(a.part * share + (b.part if held >= 1.0 else 0.0), LEAST, 1.0)
	a.part = clampf(a.part * (1.0 - share), LEAST, 1.0)
	for part: Array in parts:
		map[part[0]] = _give_lot(a, b, part[0], part[1])
	if liquid > 0.0:
		for q: String in ["water", "milk", "oil"]:
			var w: float = a[q] if liquid >= ALL else a[q] * liquid
			b[q] += w
			a[q] -= w
	elif a.oil > 1.0 and a.fry > 0.3:
		var o: float = minf(a.oil, moved * 0.08)
		a.oil -= o
		b.oil += o
	if was_empty:
		b.mixed = a.mixed
		b.flat = a.flat
		b.stm = a.stm
	else:
		b.mixed = maxf(a.mixed, b.mixed) if doughy else minf(a.mixed, b.mixed)
		b.stm = minf(a.stm, b.stm)
	for q: String in ["fry", "boil", "df", "ol"]:
		b[q] = a[q] if was_empty else maxf(a[q], b[q])
	_forget_if_empty(a)
	return map


## Pours everything, or a share of everything, from `a` into `b`.
static func pour(a: Dictionary, b: Dictionary, share: float = 1.0) -> Dictionary:
	var parts: Array = []
	for i: Dictionary in a.items:
		parts.append([i.id, share])
	return give(a, b, parts, share)


## Throws out, or eats, a share of everything.
static func remove(v: Dictionary, share: float) -> void:
	var keep: float = 0.0 if share >= ALL else 1.0 - share
	v.part = maxf(LEAST, v.part * keep)
	for q: String in ["water", "milk", "oil"]:
		v[q] *= keep
	if keep == 0.0:
		v.items = []
	for i: Dictionary in v.items:
		i.g *= keep
	_forget_if_empty(v)


# --- Time ---

## Lets time pass in small fixed steps, so any tick length gives the same food.
static func advance(v: Dictionary, minutes: float) -> void:
	v.owed += minutes
	var n: int = floori(v.owed / _step_min + 0.000001)
	v.owed -= n * _step_min
	if v.owed < 0.000001:
		v.owed = 0.0
	for k: int in n:
		step(v, _step_min)


## True when nothing in it can change until somebody touches it.
static func still(v: Dictionary) -> bool:
	if v.T > _h.room_c + 0.05 or (v.heat > 0 and heated(v)):
		return false
	for i: Dictionary in v.items:
		var d: Dictionary = _kinds[i.k]
		if i.cook > _co.weep_from and d.has("wet") and i.out < d.wet:
			return false
		if i.cook > _co.boil_mush_from and d.has("boil_mush") and i.mush < 1.0:
			return false
	return true


static func step(v: Dictionary, dt: float) -> void:
	v.age += dt
	var solid: float = solids(v)
	var heat: int = v.heat if heated(v) else 0
	var steamer: bool = v.id == "steam"
	var wet: bool = v.water > maxf(3.0, solid * 0.03)
	if heat > 0:
		var rate: float = _h.warm_rate / (1.0 + (solid + v.water + v.oil) / _h.warm_mass_g)
		v.T += (_h.level_c[heat] - v.T) * (1.0 - exp(-rate * dt))
		if steamer:
			v.T = minf(v.T, _h.steam_low_c if heat == 1 else _h.boil_c)
		elif wet:
			v.T = minf(v.T, _h.simmer_c if heat == 1 else _h.boil_c)
	else:
		v.T += (_h.room_c - v.T) * (1.0 - exp(-_h.cool_rate * dt))
	if empty(v):
		return
	var hot: float = v.T
	if not steamer and hot > _ev.from_c and v.water > 0.0:
		var ml: float = _ev.boil[heat] if hot > _ev.boil_c else _ev.hot if hot > _ev.hot_c else _ev.warm
		v.water = maxf(0.0, v.water - ml * (_ev.pan if v.id == "pan" else 1.0) * dt)
	if heated(v) and hot > 80.0:
		if steamer:
			v.stm += dt
		elif wet:
			v.boil += dt
		elif hot > 115.0:
			v.fry += dt
			if v.oil > 4.0:
				v.ol = 1
			if v.oil > 40.0 and v.oil > solid * 0.55:
				v.df += dt
	if v.items.is_empty():
		return
	var left_alone: bool = v.age - v.stir_at > _br.stirred_min
	var db: int = dough(v)
	for i: Dictionary in v.items:
		var d: Dictionary = _kinds[i.k]
		match i.k:
			"rice": _cook_rice(v, i, hot, wet, steamer, dt)
			"flour": _cook_flour(v, i, float(d.t), float(d.mins), hot, db, dt)
			_:
				if d.has("mins"):
					_cook_lot(v, i, d, hot, wet, steamer, dt)
		if wet and i.cook > _co.boil_mush_from and d.has("boil_mush"):
			i.mush = clampf(i.mush + dt * d.boil_mush, 0.0, 1.0)
		if not steamer and not wet and hot > _br.from_c and i.shell == 0 and d.has("br"):
			var by: float = dt * d.br * clampf((hot - _br.base_c) / _br.span_c, 0.0, _br.max) * (1.0 if v.oil > 2.0 else _br.no_oil) * (1.0 if left_alone else _br.stirred)
			if v.flat == 1 and i.k == "flour":
				by *= _br.flat
			if i.size < 0.2:
				by *= _br.fine
			i.brown += by
			if i.k == "rice" and i.cook < 0.5:
				i.brown += dt * _br.dry_rice


# --- Inside ---

static func _cook_rice(v: Dictionary, i: Dictionary, hot: float, wet: bool, steamer: bool, dt: float) -> void:
	if hot > _ri.from_c and (v.water > 0.0 or steamer):
		var first: bool = i.hyd < _ri.first_hyd
		var rate: float = (_ri.first_rate if first else _ri.full_rate) * clampf((hot - _ri.from_c) / _ri.span_c, 0.0, 1.0)
		var w: float = minf(rate * dt * i.g, ((_ri.first_hyd if first else _ri.full_hyd) - i.hyd) * i.g)
		if v.water > 0.0:
			w = minf(w, v.water)
			v.water -= w
		else:
			w *= _ri.steam_share
		i.hyd += maxf(0.0, w) / i.g
	i.cook = maxf(i.cook, clampf(i.hyd / _ri.hyd_done, 0.0, 1.0))
	if i.cook >= 1.0 and wet and hot > _ri.mush_c:
		i.mush = clampf(i.mush + dt / _ri.mush_min, 0.0, 1.0)


static func _cook_flour(v: Dictionary, i: Dictionary, from_c: float, mins: float, hot: float, db: int, dt: float) -> void:
	var damp: bool = i.hyd > 0.3 or v.water > 0.0
	if hot > _fl.hot_c and v.water > 0.0 and i.hyd < _fl.hot_hyd:
		var w: float = minf(minf(v.water, _fl.hot_rate * dt * i.g), (_fl.hot_hyd - i.hyd) * i.g)
		v.water -= w
		i.hyd += w / i.g
	if damp and hot > from_c:
		var size: float = i.size
		if db == 1:
			size = _fl.flat_size if v.flat == 1 else _fl.ball_size
		i.cook = clampf(i.cook + dt / mins * _by_size(size) * _fl.cook_rate * clampf((hot - from_c) / _fl.span_c, 0.0, _fl.speed_max), 0.0, _co.max)


static func _cook_lot(v: Dictionary, i: Dictionary, d: Dictionary, hot: float, wet: bool, steamer: bool, dt: float) -> void:
	var size: float = i.size
	var slow: float = 1.0
	if i.k == "egg":
		if i.shell == 1:
			slow = _eg.in_shell
		else:
			size = _eg.size
		if i.beat > 0.0 and v.water > i.g * 0.8:
			slow *= _eg.thin
	if d.has("dry_slow") and not wet and not steamer and v.oil < 3.0:
		slow *= d.dry_slow
	var most: float = _co.max
	if d.has("soak"):
		most = _soak(v, i, d.soak, hot, dt)
	if hot > d.t:
		var done: float = i.cook + dt / d.mins * _by_size(size) * slow * clampf((hot - d.t) / (100.0 - d.t), 0.0, _co.speed_max)
		i.cook = maxf(i.cook, clampf(done, 0.0, most))
	if d.has("wet") and i.cook > _co.weep_from and i.out < d.wet:
		var w: float = minf(d.wet - i.out, dt * _co.weep_rate) * i.g
		i.out += w / i.g
		v.water += w * _co.weep_water


## Dry grains such as lentils take up water, and cannot cook further than they have soaked.
static func _soak(v: Dictionary, i: Dictionary, s: Dictionary, hot: float, dt: float) -> float:
	if hot > s.from_c and v.water > 0.0 and i.hyd < s.cap:
		var w: float = minf(minf(v.water, s.rate * dt * i.g), (s.cap - i.hyd) * i.g)
		v.water -= w
		i.hyd += w / i.g
	return minf(_co.max, i.hyd / s.done)


## Small pieces cook faster.
static func _by_size(size: float) -> float:
	return 1.0 / (_co.size_min + _co.size_part * size)


static func _new_id(v: Dictionary) -> int:
	v.next += 1
	return v.next - 1


static func _give_lot(a: Dictionary, b: Dictionary, id: int, share: float) -> int:
	var from: Dictionary = lot(a, id)
	var n: Dictionary = from.duplicate()
	if share < ALL:
		n.g = from.g * share
		from.g -= n.g
	else:
		for at: int in a.items.size():
			if a.items[at].id == id:
				a.items.remove_at(at)
				break
	if b.id in _cracks:
		n.shell = 0
	for s: Dictionary in b.items:
		if _alike(s, n):
			var total: float = s.g + n.g
			for q: String in BLEND:
				s[q] = (s[q] * s.g + n[q] * n.g) / total
			s.g = total
			return s.id
	n.id = _new_id(b)
	b.items.append(n)
	return n.id


static func _alike(a: Dictionary, b: Dictionary) -> bool:
	if a.k != b.k or a.size != b.size or a.shell != b.shell:
		return false
	for q: String in ALIKE:
		if absf(a[q] - b[q]) >= ALIKE[q]:
			return false
	return true


## An emptied vessel forgets how it was used, but keeps its liquid and its heat.
static func _forget_if_empty(v: Dictionary) -> void:
	if not v.items.is_empty():
		return
	var keep: Dictionary = {"next": v.next, "owed": v.owed, "heat": v.heat, "water": v.water, "milk": v.milk, "oil": v.oil}
	if not empty(v):
		keep["part"] = v.part
	if heated(v) or v.water > 1.0:
		keep["T"] = v.T
	v.merge(vessel(v.id), true)
	v.merge(keep, true)
