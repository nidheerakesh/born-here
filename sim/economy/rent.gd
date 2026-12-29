extends RefCounted
## Rent for each home. Missing it never throws anyone out. It stays owed, grows
## a late fee, then the collector comes daily, and at last he takes things away.

const Stacks: GDScript = preload("res://sim/economy/stacks.gd")
const Wear: GDScript = preload("res://sim/economy/wear.gd")

## {home: {owed, since}} for homes that are behind. `since` is a day.
var late: Dictionary = {}


static func rules() -> Dictionary:
	return Data.dict("shops").rent


func owed(home: String) -> int:
	return late.get(home, {}).get("owed", 0)


func minute(sim: Sim, m: int) -> void:
	var r: Dictionary = rules()
	var per_day: int = int(Clock.per_day())
	# One home a minute.
	var n: int = m % per_day - int(r.minute_of_day)
	if n >= 0 and n < r.homes.size():
		_call_at(sim, r.homes.keys()[n], m / per_day)


static func adults_of(sim: Sim, home: String) -> Array[Person]:
	var out: Array[Person] = []
	for p: Person in sim.living():
		if p.home == home and not p.is_child():
			out.append(p)
	return out


func _call_at(sim: Sim, home: String, day: int) -> void:
	var r: Dictionary = rules()
	var due_day: bool = day > 0 and day % int(r.every_days) == 0
	var adults: Array[Person] = adults_of(sim, home)
	if adults.is_empty():
		late.erase(home)
	elif due_day:
		var before: int = owed(home)
		_collect(sim, home, adults, int(r.homes[home]) + before + ceili(before * float(r.late_fee)), day)
	elif late.has(home) and day - int(late[home].since) >= int(r.patience_days):
		_collect(sim, home, adults, owed(home), day)


## A home that is behind pays on payday too, before the money can be spent.
func payday(sim: Sim, p: Person, wage: int) -> void:
	if not late.has(p.home) or p.is_child():
		return
	var part: int = mini(mini(int(wage * float(rules().payday_share)), owed(p.home)), p.money)
	if part > 0 and sim.pay(p.key(), rules().to, part, "rent"):
		late[p.home].owed -= part
		if late[p.home].owed <= 0:
			late.erase(p.home)
		sim.emit_event(&"paid", p.id, {"amount": part, "why": "rent", "from": p.key(), "to": rules().to})


func _collect(sim: Sim, home: String, adults: Array[Person], due: int, day: int) -> void:
	var have: int = 0
	for p: Person in adults:
		have += p.money
	var left: int = due
	if have >= due:
		left -= _take(sim, adults, due, 0)
		late.erase(home)
		return
	var since: int = late.get(home, {}).get("since", day)
	if day - since >= int(rules().patience_days):
		left -= _take(sim, adults, due, int(rules().leave_each))
	var days: int = day - since
	if left > 0 and days >= int(rules().seize_after_days) and (days - int(rules().seize_after_days)) % int(rules().seize_every_days) == 0:
		left -= _seize(sim, home, left)
	if left <= 0:
		late.erase(home)
		return
	late[home] = {"owed": left, "since": since}
	for p: Person in adults:
		sim.emit_event(&"unpaid", p.id, {"amount": left, "why": "rent", "from": p.key(), "to": rules().to, "home": home, "days_late": days})


## Each pays in line with what they have, so nobody is left with nothing while
## another has plenty. Returns what was paid.
func _take(sim: Sim, adults: Array[Person], due: int, leave: int) -> int:
	var paid: Dictionary = {}
	var have: int = 0
	for p: Person in adults:
		have += maxi(0, p.money - leave)
	var left: int = mini(due, have)
	var share: float = float(left) / maxf(have, 1.0)
	for p: Person in adults:
		var part: int = mini(ceili((p.money - leave) * share), left)
		if part > 0 and sim.pay(p.key(), rules().to, part, "rent"):
			left -= part
			paid[p] = part
	for p: Person in paid:
		sim.emit_event(&"paid", p.id, {"amount": paid[p], "why": "rent", "from": p.key(), "to": rules().to})
	return mini(due, have) - left


## The collector takes one thing from the home, never the pot. He picks the
## cheapest that covers the debt, else the dearest, and gives change.
func _seize(sim: Sim, home: String, left: int) -> int:
	var best: Item = null
	for i: Item in sim.items.values():
		if i.kind not in rules().seize or not i.owner.begins_with("p:") or sim.person(int(i.owner.substr(2))).home != home:
			continue
		if sim.item_place(i) != home or _is_carried(sim, i) or Stacks.has_food(i) or not sim.contents(i.id).is_empty() or _worth(i) < 1:
			continue
		if best == null or _better(_worth(i), _worth(best), left):
			best = i
	if best == null:
		return 0
	var worth: int = _worth(best)
	var owner: Person = sim.person(int(best.owner.substr(2)))
	sim.destroy_item(best, "taken_for_rent")
	if worth > left:
		sim.pay(rules().to, owner.key() if owner.alive else adults_of(sim, home)[0].key(), worth - left, "change")
	return mini(worth, left)


static func _better(a: int, b: int, left: int) -> bool:
	if a >= left and b >= left:
		return a < b
	return a > b


static func _worth(i: Item) -> int:
	return int(float(Data.dict("prices")[i.kind].each) * float(rules().seize_share) * Wear.left(i))


static func _is_carried(sim: Sim, i: Item) -> bool:
	var w: Dictionary = i.where
	while w.in == "item":
		w = sim.item(w.id).where
	return w.in == "person"
