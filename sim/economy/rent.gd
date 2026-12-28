extends RefCounted
## Rent for each home. Missing it never throws anyone out. It stays owed, grows
## a late fee, then the collector comes daily, and at last he takes things away.

const Stacks: GDScript = preload("res://sim/economy/stacks.gd")

## {home: {owed, since}} for homes that are behind. `since` is a day.
var late: Dictionary = {}


static func rules() -> Dictionary:
	return Data.dict("shops").rent


func owed(home: String) -> int:
	return late.get(home, {}).get("owed", 0)


func minute(sim: Sim, m: int) -> void:
	var r: Dictionary = rules()
	var per_day: int = int(Clock.per_day())
	if m % per_day != int(float(r.hour) * 60.0):
		return
	var day: int = m / per_day
	var due_day: bool = day > 0 and day % int(r.every_days) == 0
	for home: String in r.homes:
		var adults: Array[Person] = []
		for p: Person in sim.living():
			if p.home == home and not p.is_child():
				adults.append(p)
		if adults.is_empty():
			late.erase(home)
		elif due_day:
			var before: int = owed(home)
			_collect(sim, home, adults, int(r.homes[home]) + before + ceili(before * float(r.late_fee)), day)
		elif late.has(home) and day - int(late[home].since) >= int(r.patience_days):
			_collect(sim, home, adults, owed(home), day)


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
		sim.emit_event(&"unpaid", p.id, {"amount": left, "why": "rent", "home": home, "days_late": days})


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


## The collector takes one thing from the home, never the pot, and lets it count.
func _seize(sim: Sim, home: String, left: int) -> int:
	for kind: String in rules().seize:
		for i: Item in sim.items.values():
			if i.kind != kind or not i.owner.begins_with("p:") or sim.person(int(i.owner.substr(2))).home != home:
				continue
			if i.where.in == "person" or sim.item_place(i) != home or Stacks.food_in(i) > 0.5 or not sim.contents(i.id).is_empty():
				continue
			var worth: int = int(Data.dict("prices")[kind].each) / 2
			sim.destroy_item(i, "taken_for_rent")
			return mini(worth, left)
	return 0
