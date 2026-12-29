extends RefCounted
## Mood: it settles to what the body feels, and events move it.

const Body: GDScript = preload("res://sim/needs/body.gd")

static var _m: Dictionary = Data.dict("needs").mood


static func pass_time(sim: Sim, needs: SimSystem, p: Person, s: Dictionary, now: float, hours: float) -> void:
	var want: float = float(_m.base)
	for need: String in ["hunger", "thirst", "energy", "hygiene"]:
		var low: float = float(_m[need].below)
		if float(p.needs[need]) < low:
			want -= float(_m[need].cost) * (1.0 - float(p.needs[need]) / low)
	for c: Dictionary in p.conditions:
		want -= float(_m.ill) * float(c.severity)
	p.needs.mood = clampf(lerpf(float(p.needs.mood), want, minf(hours / float(_m.settle_hours), 1.0)), 0.0, 100.0)
	if not s.news.is_empty():
		_hear(sim, needs, p, s, now)


static func feel(sim: Sim, needs: SimSystem, e: Dictionary) -> void:
	var by: Dictionary = _m.events
	var d: Dictionary = e.data
	match e.type:
		&"gave", &"gestured":
			var kind: String = "gave" if e.type == &"gave" else str(d.get("kind", ""))
			_cheer(sim, needs, int(d.get("to", 0)), int(e.actor), float(by.get(kind, 0.0)))
		&"theft":
			for id: int in d.get("seen_by", []):
				if d.get("owner", "") == "p:%d" % id:
					_lift(sim, id, float(by.theft))
		&"unpaid", &"lost_job", &"treated":
			_lift(sim, int(e.actor), float(by[String(e.type)]))
		&"played":
			_enjoy(sim, int(e.actor), d)
		&"remembered":
			_lift(sim, int(e.actor), float(by.remembered) * float(d.feeling))
		&"died":
			var dead: Person = sim.person(e.actor)
			for p: Person in sim.living():
				if p.home == dead.home or p.place == dead.place and sim.near(p, dead.pos, float(Data.dict("body").see_m)):
					_grieve(p, dead.id)
				else:
					needs.call("inner", p).news.append({"who": dead.id, "at": sim.clock.t + float(_m.news_after_min)})


## Fun lifts people, more so in company, but only so far. A swim also gets them clean.
static func _enjoy(sim: Sim, id: int, d: Dictionary) -> void:
	var by: float = float(_m.events.played) * float(d.minutes) / 30.0 * (1.0 if d["with"].is_empty() else float(_m.company))
	_lift(sim, id, clampf(float(_m.fun_most) - float(sim.person(id).needs.mood), 0.0, by))
	if d.kind == "swim":
		Body.add(sim.person(id), "hygiene", float(_m.swim_washes))


## Kindness from the same person means less each time in a row.
static func _cheer(sim: Sim, needs: SimSystem, to: int, from: int, by: float) -> void:
	var p: Person = sim.person(to)
	if by == 0.0 or to == from or p == null or not p.alive:
		return
	var givers: Dictionary = needs.call("inner", p).givers
	var last: Dictionary = givers.get(from, {"times": 0.0, "t": sim.clock.t})
	var times: float = maxf(0.0, float(last.times) - (sim.clock.t - float(last.t)) / float(_m.giver_fades_min))
	givers[from] = {"times": minf(times + 1.0, float(_m.giver_most)), "t": sim.clock.t}
	Body.add(p, "mood", by * pow(float(_m.giver_fades), times))


## A death is heard of from anyone near who knows, or in a day, as word gets round.
static func _hear(sim: Sim, needs: SimSystem, p: Person, s: Dictionary, now: float) -> void:
	for n: Dictionary in s.news.duplicate():
		var told: bool = now >= float(n.at)
		for o: Person in sim.people.values():
			if told:
				break
			told = p.is_awake() and o != p and o.is_awake() and o.place == p.place and sim.near(p, o.pos, float(_m.news_m)) \
				and not needs.call("inner", o).news.any(func(x: Dictionary) -> bool: return x.who == n.who)
		if told:
			s.news.erase(n)
			_grieve(p, n.who)


static func _grieve(p: Person, dead: int) -> void:
	var warmth: float = float((p.relations.get(dead, {}) as Dictionary).get("warmth", 0.0))
	if warmth > float(_m.grief_warmth):
		Body.add(p, "mood", -warmth * float(_m.grief))


static func _lift(sim: Sim, id: int, by: float) -> void:
	var p: Person = sim.person(id)
	if p != null and p.alive:
		Body.add(p, "mood", by)
