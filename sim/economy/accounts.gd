extends RefCounted
## Once a day: money from the government and to the owners beyond the town.


static func minute(sim: Sim, m: int) -> void:
	var r: Dictionary = Data.dict("shops").daily
	if m % int(Clock.per_day()) != int(float(r.hour) * 60.0):
		return
	for key: String in r.grants:
		sim.pay(Sim.OUTSIDE, key, int(r.grants[key]), "grant")
	for key: String in r.money_cap:
		sim.pay(key, Sim.OUTSIDE, sim.balance(key) - int(r.money_cap[key]), "owner")
	# The owners beyond the town keep a shop alive when it has been cleaned out.
	for key: String in r.till_floor:
		sim.pay(Sim.OUTSIDE, key, int(r.till_floor[key]) - sim.balance(key), "owner")
	for p: Person in sim.living():
		if p.job == "" and p.age >= float(r.pension.from_age) and sim.pay(Sim.OUTSIDE, p.key(), int(r.pension.amount), "pension"):
			sim.emit_event(&"paid", p.id, {"amount": int(r.pension.amount), "why": "pension", "from": Sim.OUTSIDE, "to": p.key()})


## What someone leaves behind goes in equal parts to the adults of their home.
static func inherit(sim: Sim, p: Person, heirs: Array[Person]) -> void:
	if heirs.is_empty():
		sim.pay(p.key(), Sim.OUTSIDE, p.money, "left behind")
	for n: int in heirs.size():
		sim.pay(p.key(), heirs[n].key(), ceili(float(p.money) / (heirs.size() - n)), "left behind")
