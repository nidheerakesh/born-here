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
	for p: Person in sim.living():
		if p.job == "" and p.age >= float(r.pension.from_age) and sim.pay(Sim.OUTSIDE, p.key(), int(r.pension.amount), "pension"):
			sim.emit_event(&"paid", p.id, {"amount": int(r.pension.amount), "why": "pension", "from": Sim.OUTSIDE, "to": p.key()})
