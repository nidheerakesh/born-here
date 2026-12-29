extends RefCounted
## Stands in for the NPC minds: people work, shop, eat at home and spend a
## little of what they can spare. It only uses the actions everyone has.

const DAY_FOOD: Dictionary = {"rice": 300.0, "lentils": 80.0, "potato": 160.0, "onion": 60.0, "tomato": 70.0, "egg": 100.0, "milk": 250.0, "banana": 100.0, "oil": 20.0, "coriander": 10.0}
const TREATS: Array[String] = ["fish", "chicken", "choc", "coconut", "sugar"]
const TOOLS: Array[String] = ["pot", "knife", "board", "spoon", "plate"]
const DAYS_AT_ONCE: float = 2.0

## Money people like to keep. What is over it is partly spent on treats.
var savings: int = 700
var player_works: bool = true
var ate: Dictionary = {}
var full_days: Dictionary = {}
var spent_on_food: Dictionary = {}
var spent_on_tools: int = 0
var _gave_up: Dictionary = {}
var _tries: Dictionary = {}


func run(sim: Sim, minutes: float) -> void:
	for n: int in int(minutes / 10.0):
		for p: Person in sim.living():
			if p.path.is_empty():
				_act(sim, p)
		sim.step(10.0)


func _act(sim: Sim, p: Person) -> void:
	var h: float = sim.clock.hour()
	var day: int = sim.clock.day()
	var turn: float = 11.0 + (p.id / 3) % 3 * 2.0  # one after the other, so the shop stays open
	var lunch: bool = p.job == "shopkeeper" and h >= turn and h < turn + 1.0
	var wants: Array[String] = _wants(sim, p) if _gave_up.get(p.id, -1) != day else ([] as Array[String])
	if player_works and p.job == "" and p.is_player and h >= 7.0 and h < 14.0:
		if p.place == "farm":
			sim.submit(p.id, &"work", {})
		else:
			sim.submit(p.id, &"move_to", {"place": "farm"})
		return
	if p.job != "" and not lunch:
		var j: Dictionary = Data.dict("jobs")[p.job]
		if h >= float(j.from) - 0.6 and h < float(j.to):
			if p.place != j.place:
				sim.submit(p.id, &"move_to", {"place": j.place})
			elif p.activity.is_empty():
				sim.submit(p.id, &"work", {})
			return
	if not wants.is_empty() and h >= 9.0 and h < 17.8:
		_shop(sim, p, wants, day)
		return
	if p.place != p.home:
		sim.submit(p.id, &"move_to", {"place": p.home})
	elif h >= 19.0 and ate.get(p.id, -1) != day:
		ate[p.id] = day
		_eat(sim, p)


func _has(sim: Sim, p: Person, kind: String) -> float:
	var sum: float = 0.0
	for i: Item in sim.carried(p.id):
		if i.kind == kind and not i.state.get("spoiled", false):
			sum += i.amount
	return sum


## Kitchen things that broke at home and were not replaced yet.
func _lacks(sim: Sim, p: Person) -> Array[String]:
	return TOOLS.filter(func(kind: String) -> bool: return _at_home(sim, p, kind) == null)


func _at_home(sim: Sim, p: Person, kind: String) -> Item:
	for i: Item in sim.items.values():
		if i.kind == kind and i.owner.begins_with("p:") and sim.person(int(i.owner.substr(2))).home == p.home:
			return i
	return null


func _wants(sim: Sim, p: Person) -> Array[String]:
	var out: Array[String] = []
	for kind: String in DAY_FOOD:
		if _has(sim, p, kind) < float(DAY_FOOD[kind]) - 1.0:
			out.append(kind)
	return out


func _shop(sim: Sim, p: Person, wants: Array[String], day: int) -> void:
	if p.place != "market":
		sim.submit(p.id, &"move_to", {"place": "market"})
		return
	var stock: Array = sim.system(&"economy").call("stock", sim, "shop:market")
	var next: Item = null
	var lack: Array[String] = _lacks(sim, p)
	for s: Dictionary in stock:
		if s.kind in lack:
			if not sim.can_reach(p, sim.item(s.item)):
				next = sim.item(s.item) if next == null else next
			else:
				var b: Dictionary = sim.submit(p.id, &"buy", {"item": s.item})
				if b.ok:
					lack.erase(s.kind)
					spent_on_tools += int(b.data.price)
			continue
		if s.kind not in wants or _has(sim, p, s.kind) >= float(DAY_FOOD[s.kind]) - 1.0:
			continue
		var i: Item = sim.item(s.item)
		if not sim.can_reach(p, i):
			next = i if next == null else next
			continue
		var r: Dictionary = sim.submit(p.id, &"buy", {"item": s.item, "amount": float(DAY_FOOD[s.kind]) * DAYS_AT_ONCE})
		if r.ok:
			spent_on_food[p.id] = int(spent_on_food.get(p.id, 0)) + int(r.data.price)
	if next != null and _tries.get(p.id, 0) < 4:
		_tries[p.id] = int(_tries.get(p.id, 0)) + 1
		sim.submit(p.id, &"move_to", {"pos": sim.item_pos(next) - Vector3(0, 0, 1)})
		return
	_tries[p.id] = 0
	_gave_up[p.id] = day
	_treat(sim, p, stock)


## Two parts in ten of what is over their savings goes on something nicer.
func _treat(sim: Sim, p: Person, stock: Array) -> void:
	var spare: int = (p.money - savings) / 5
	for s: Dictionary in stock:
		if s.kind in TREATS and s.price <= spare and sim.can_reach(p, sim.item(s.item)):
			var r: Dictionary = sim.submit(p.id, &"buy", {"item": s.item})
			if r.ok:
				spare -= int(r.data.price)
				eat_up(sim, sim.item(r.data.item), r.data.amount)


func _eat(sim: Sim, p: Person) -> void:
	var got: float = 0.0
	for kind: String in DAY_FOOD:
		var left: float = DAY_FOOD[kind]
		for i: Item in sim.carried(p.id):
			if i.kind == kind and left > 0.01 and not i.state.get("spoiled", false):
				var part: float = minf(left, i.amount)
				left -= part
				eat_up(sim, i, part)
		got += 1.0 if left <= 0.5 else 0.0
	# The cooking system is not here, so the driver says what it would: two meals a day.
	var pot: Item = _at_home(sim, p, "pot")
	for n: int in 2:
		if pot != null and sim.living().filter(func(o: Person) -> bool: return o.home == p.home)[0] == p:
			sim.emit_event(&"cooked", p.id, {"vessel": pot.id, "name": "Dinner", "taste": 60.0})
		sim.emit_event(&"ate", p.id, {"food": "Dinner", "fed_by": p.id})
	if got >= DAY_FOOD.size() * 0.7:
		full_days[p.id] = int(full_days.get(p.id, 0)) + 1


static func eat_up(sim: Sim, i: Item, amount: float) -> void:
	sim.destroy_item(sim.split_item(i, amount) if amount < i.amount else i, "eaten")
