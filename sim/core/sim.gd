class_name Sim extends RefCounted
## The whole world with no graphics. Clients send intents with submit() and
## watch events. Nothing outside sim/ may change what is in here.

signal event(e: Dictionary)

const OUTSIDE: String = "outside"
const LEDGER_KEEP: int = 500

var clock: Clock = Clock.new()
var map: TownMap = TownMap.shared()
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var people: Dictionary = {}
var items: Dictionary = {}
var systems: Dictionary = {}
var accounts: Dictionary = {}
var ledger: Array[Dictionary] = []
## Small per-fixture state, for example {"home/stove": {"heat": 2}}.
var fixture_state: Dictionary = {}
var tick_min: float = float(Data.dict("time").tick_min)

var _next_item: int = 1
var _owed_min: float = 0.0
var _by_verb: Dictionary = {}
var _holds: Dictionary = {}


func _init(seed_value: int = 1) -> void:
	rng.seed = seed_value
	for row: Dictionary in Data.list("systems"):
		var s: SimSystem = load(row.script).new()
		systems[StringName(row.name)] = s
		for v: StringName in s.verbs():
			if not _by_verb.has(v):
				_by_verb[v] = []
			_by_verb[v].append(s)


static func new_game(seed_value: int = 1) -> Sim:
	var sim: Sim = Sim.new(seed_value)
	sim._fill_start()
	for s: SimSystem in sim.systems.values():
		s.setup(sim)
	return sim


# --- Asking for things ---

func submit(actor: int, verb: StringName, args: Dictionary) -> Dictionary:
	var p: Person = person(actor)
	if p == null:
		return SimSystem.fail("no_such_person")
	if not p.alive:
		return SimSystem.fail("dead")
	var bad: String = Intents.check(verb, args)
	if bad != "":
		return SimSystem.fail(bad)
	if not p.is_awake() and verb != &"sleep":
		return SimSystem.fail("asleep")
	for s: SimSystem in _by_verb.get(verb, []):
		var r: Dictionary = s.apply(self, p, verb, args)
		if r.why != "not_mine":
			return r
	return SimSystem.fail("cannot")


func step(game_min: float) -> void:
	_owed_min += game_min
	while _owed_min >= tick_min - 0.000001:
		_owed_min -= tick_min
		# Rounded, or tiny errors add up and 7:00 comes a hair late.
		clock.t = roundf((clock.t + tick_min) * 1000.0) / 1000.0
		for s: SimSystem in systems.values():
			s.step(self, tick_min)


func emit_event(type: StringName, actor: int, data: Dictionary = {}) -> void:
	var p: Person = person(actor)
	var e: Dictionary = {"type": type, "t": clock.t, "actor": actor, "place": p.place if p else "", "data": data}
	for s: SimSystem in systems.values():
		s.on_event(self, e)
	event.emit(e)


func system(name: StringName) -> SimSystem:
	return systems.get(name)


# --- People ---

func person(id: int) -> Person:
	return people.get(id)


func living() -> Array[Person]:
	var out: Array[Person] = []
	for p: Person in people.values():
		if p.alive:
			out.append(p)
	return out


func add_person(d: Dictionary) -> Person:
	var p: Person = Person.from_dict(self, d)
	people[p.id] = p
	return p


func near(p: Person, pos: Vector3, metres: float) -> bool:
	return Vector2(p.pos.x - pos.x, p.pos.z - pos.z).length() <= metres


## Living, awake people in the same place who are close enough to notice.
func witnesses(of: Person) -> Array[Person]:
	var out: Array[Person] = []
	for p: Person in living():
		if p != of and p.is_awake() and p.place == of.place and near(p, of.pos, float(Data.dict("body").see_m)):
			out.append(p)
	return out


# --- Things ---

func item(id: int) -> Item:
	return items.get(id)


func make_item(kind: String, amount: float, where: Dictionary, owner: String = "", why: String = "made") -> Item:
	assert(Data.dict("items").has(kind), "Unknown item kind " + kind)
	var i: Item = Item.new()
	i.id = _next_item
	_next_item += 1
	i.kind = kind
	i.amount = amount
	i.owner = owner
	items[i.id] = i
	_place(i, where)
	emit_event(&"item_made", -1, {"item": i.id, "kind": kind, "amount": amount, "why": why})
	return i


## The item must already be empty. Its contents never vanish with it.
func destroy_item(i: Item, why: String) -> void:
	assert(contents(i.id).is_empty(), "Destroying an item that holds things")
	_unplace(i)
	items.erase(i.id)
	emit_event(&"item_gone", -1, {"item": i.id, "kind": i.kind, "amount": i.amount, "why": why})


func move_item(i: Item, where: Dictionary) -> void:
	assert(not _inside(where, i.id), "An item cannot go inside itself")
	_unplace(i)
	_place(i, where)


## Splits off part of a stack as a new item in the same place.
func split_item(i: Item, amount: float) -> Item:
	assert(amount > 0.0 and amount < i.amount)
	i.amount -= amount
	var n: Item = Item.from_dict(i.to_dict())
	n.id = _next_item
	_next_item += 1
	n.amount = amount
	items[n.id] = n
	_place(n, i.where.duplicate())
	return n


## Pours `from` into `into`. Both must be the same kind. `from` stops existing.
func merge_items(into: Item, from: Item) -> void:
	assert(into.kind == from.kind and into != from)
	into.amount += from.amount
	_unplace(from)
	items.erase(from.id)


func contents(container: int) -> Array[Item]:
	return _held("item:%d" % container)


func carried(person_id: int, slot: String = "") -> Array[Item]:
	return _held("person:%d" % person_id).filter(func(i: Item) -> bool: return slot == "" or i.where.slot == slot)


func lying_in(place: String) -> Array[Item]:
	return _held("place:" + place)


## Where a thing really is in the town, however deeply it is packed.
func item_pos(i: Item) -> Vector3:
	match i.where.in:
		"person": return person(i.where.id).pos
		"item": return item_pos(item(i.where.id))
	return i.where.pos


func item_place(i: Item) -> String:
	match i.where.in:
		"person": return person(i.where.id).place
		"item": return item_place(item(i.where.id))
	return i.where.place


## Close enough to touch, and not in someone else's hands or bag.
func can_reach(p: Person, i: Item) -> bool:
	var top: Item = i
	while top.where.in == "item":
		top = item(top.where.id)
	if top.where.in == "person":
		return top.where.id == p.id
	return item_place(i) == p.place and near(p, item_pos(i), float(Data.dict("body").reach_m))


func can_reach_fixture(p: Person, fixture: String) -> bool:
	var f: Dictionary = map.fixtures.get(fixture, {})
	return not f.is_empty() and near(p, f.pos, float(Data.dict("body").reach_m))


static func in_hands(p: Person) -> Dictionary:
	return {"in": "person", "id": p.id, "slot": "hands"}


static func in_bag(p: Person) -> Dictionary:
	return {"in": "person", "id": p.id, "slot": "bag"}


static func in_item(i: Item) -> Dictionary:
	return {"in": "item", "id": i.id}


static func at_place(place: String, pos: Vector3) -> Dictionary:
	return {"in": "place", "place": place, "pos": pos}


# --- Money ---

func balance(key: String) -> int:
	return accounts.get(key, 0)


## The only way money moves. OUTSIDE is the world beyond the town and may go negative.
func pay(from: String, to: String, amount: int, why: String) -> bool:
	if amount <= 0 or from == to or (from != OUTSIDE and balance(from) < amount):
		return false
	accounts[from] = balance(from) - amount
	accounts[to] = balance(to) + amount
	ledger.append({"t": clock.t, "from": from, "to": to, "amount": amount, "why": why})
	if ledger.size() > LEDGER_KEEP:
		ledger.pop_front()
	return true


# --- Saving ---

func to_dict() -> Dictionary:
	var d: Dictionary = {"t": clock.t, "owed": _owed_min, "rng_seed": rng.seed, "rng_state": rng.state, "next_item": _next_item, "accounts": accounts.duplicate(), "ledger": ledger.duplicate(true), "fixtures": fixture_state.duplicate(true), "people": [], "items": [], "systems": {}}
	for p: Person in people.values():
		d.people.append(p.to_dict())
	for i: Item in items.values():
		d.items.append(i.to_dict())
	for n: StringName in systems:
		d.systems[String(n)] = systems[n].to_dict()
	return d


func from_dict(d: Dictionary) -> void:
	clock.t = d.t
	_owed_min = d.owed
	rng.seed = d.rng_seed
	rng.state = d.rng_state
	_next_item = d.next_item
	accounts = (d.accounts as Dictionary).duplicate()
	ledger.assign((d.ledger as Array).duplicate(true))
	fixture_state = (d.fixtures as Dictionary).duplicate(true)
	people.clear()
	items.clear()
	_holds.clear()
	for row: Dictionary in d.people:
		add_person(row)
	for row: Dictionary in d.items:
		var i: Item = Item.from_dict(row)
		items[i.id] = i
		_place(i, i.where)
	for n: StringName in systems:
		systems[n].from_dict(d.systems.get(String(n), {}))


# --- Inside ---

func _fill_start() -> void:
	for row: Dictionary in Data.list("people"):
		var d: Dictionary = row.duplicate(true)
		d.id = int(d.id)
		d.pos = map.centre(d.home)
		d.place = d.home
		var full: Dictionary = Person.new().needs
		full.merge(d.get("needs", {}), true)
		d.needs = full
		var known: Dictionary = {}
		for k: Variant in d.get("relations", {}):
			known[int(k)] = d.relations[k]
		d.relations = known
		add_person(d)
		pay(OUTSIDE, "p:%d" % d.id, int(d.money), "start")
	var start: Dictionary = Data.dict("start")
	for key: String in start.accounts:
		pay(OUTSIDE, key, int(start.accounts[key]), "start")
	var named: Dictionary = {}
	for row: Dictionary in start.items:
		var where: Dictionary = in_item(named[row.in]) if row.has("in") else at_place(row.place, Data.vec(row.pos))
		var one_each: bool = Data.dict("items")[row.kind].get("unit", "g") == "count"
		for n: int in (int(row.amount) if one_each else 1):
			var i: Item = make_item(row.kind, 1.0 if one_each else float(row.amount), where, row.get("owner", ""), "start")
			if row.has("name"):
				named[row.name] = i


func _spot(where: Dictionary) -> String:
	return "%s:%s" % [where.in, where.place if where.in == "place" else where.id]


func _place(i: Item, where: Dictionary) -> void:
	i.where = where
	var k: String = _spot(where)
	if not _holds.has(k):
		_holds[k] = {}
	_holds[k][i.id] = true


func _unplace(i: Item) -> void:
	_holds[_spot(i.where)].erase(i.id)


func _held(k: String) -> Array[Item]:
	var out: Array[Item] = []
	var ids: Array = _holds.get(k, {}).keys()
	ids.sort()  # the same order before and after a save
	for id: int in ids:
		out.append(items[id])
	return out


func _inside(where: Dictionary, id: int) -> bool:
	var w: Dictionary = where
	while w.in == "item":
		if w.id == id:
			return true
		w = item(w.id).where
	return false
