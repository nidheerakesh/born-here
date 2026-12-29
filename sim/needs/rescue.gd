extends RefCounted
## Players never die. What would have killed them ends with someone finding them:
## they wake at the clinic a day later, weak, and the care is not free.

static var _r: Dictionary = Data.dict("needs").rescue
static var _clinic: Dictionary = Data.dict("illness").clinic


static func nurse(sim: Sim, p: Person, s: Dictionary, cause: String, now: float) -> void:
	p.path.clear()
	p.running = false
	p.place = String(_clinic.place)
	p.pos = sim.map.fixtures[_r.bed].pos
	p.activity = {"verb": "nursed", "since": now, "until": now + float(_r.minutes), "cause": cause}
	for c: Dictionary in p.conditions:
		c.severity = minf(float(c.severity), float(_r.severity_left))
	s.coming.clear()
	s.grave_since = -1.0
	_care(p, s)
	p.health = float(_r.health)
	s.bill += float(_r.bill)
	_settle(sim, p, s, p.money)
	sim.emit_event(&"rescued", p.id, {"cause": cause, "bill": int(_r.bill), "owed": int(s.bill)})


static func pass_time(sim: Sim, p: Person, s: Dictionary, now: float) -> void:
	if p.activity.get("verb", "") != "nursed":
		return
	_care(p, s)
	if now >= float(p.activity.until):
		var slept: float = now - float(p.activity.since)
		p.activity = {}
		sim.emit_event(&"woke", p.id, {"slept_min": slept})


## What is still owed to the clinic comes out of wages, a share at a time.
static func on_paid(sim: Sim, p: Person, s: Dictionary, wage: int) -> void:
	_settle(sim, p, s, mini(p.money, int(wage * float(_r.wage_share))))


static func _care(p: Person, s: Dictionary) -> void:
	for need: String in _r.needs:
		p.needs[need] = maxf(float(p.needs[need]), float(_r.needs[need]))
	s.food = maxf(float(s.food), float(_r.store))
	s.water = maxf(float(s.water), float(_r.store))


static func _settle(sim: Sim, p: Person, s: Dictionary, most: int) -> void:
	var amount: int = mini(most, int(s.bill))
	if amount > 0 and sim.pay(p.key(), _clinic.account, amount, "treatment"):
		s.bill -= float(amount)
