class_name NpcFuneral extends RefCounted
## A day after a death at the earliest, when word has gone round, those who cared and have heard of it gather at the
## cemetery, stand a while, and a grave with a name stays.

static var _d: Dictionary = Data.dict("npc").funeral
const PLACE: String = "cemetery"


static func plan(n: NpcSystem, sim: Sim, dead: Person, cause: String) -> void:
	var at: float = (sim.clock.day() + 1) * Clock.per_day() + float(_d.hour) * 60.0
	if at < sim.clock.t + float(_d.not_before_h) * 60.0:
		at += Clock.per_day()
	at += n.funerals.size() * 70.0
	n.funerals.append({"who": dead.id, "name": dead.name, "age": dead.age, "died": sim.clock.t, "cause": cause, "at": at, "until": at + float(_d.stand_min), "began": false, "came": [], "pos": _plot(sim, n.graves.size() + n.funerals.size())})
	n.minds.erase(dead.id)
	n.playing.erase(dead.id)


## Rows of graves at the back of the cemetery.
static func _plot(sim: Sim, count: int) -> Vector3:
	var c: Vector3 = sim.map.centre(PLACE)
	var row: int = count / int(_d.rows)
	return c + Vector3((count % int(_d.rows) - 2) * float(_d.apart_m), 0.0, -4.5 + (row % 4) * 2.4)


static func pass_time(n: NpcSystem, sim: Sim) -> void:
	var now: float = sim.clock.t
	for p: Person in sim.living():
		_word_gets_round(n, sim, p)
	for f: Dictionary in n.funerals.duplicate():
		if not f.began and now >= float(f.at):
			f.began = true
			sim.emit_event(&"funeral", f.who, {"name": f.name, "began": true, "place": PLACE})
		if f.began:
			for p: Person in sim.living():
				if p.place == PLACE and p.id not in f.came:
					f.came.append(p.id)
		if now >= float(f.until):
			n.funerals.erase(f)
			var year: float = float(Data.dict("time").days_per_year) * Clock.per_day()
			n.graves.append({"who": f.who, "name": f.name, "age": f.age, "born": float(f.died) - float(f.age) * year, "died": f.died, "cause": f.cause, "pos": f.pos, "place": PLACE, "came": f.came})
			sim.emit_event(&"funeral", f.who, {"name": f.name, "began": false, "place": PLACE, "pos": f.pos, "came": f.came})


## The needs system keeps track of who has not heard of a death yet. Those who
## have heard by now remember it.
static func _word_gets_round(n: NpcSystem, sim: Sim, p: Person) -> void:
	var needs: SimSystem = sim.system(&"needs")
	if n.funerals.is_empty() or needs == null or not needs.has_method("inner"):
		return
	for f: Dictionary in n.funerals:
		if p.memories.any(func(m: Dictionary) -> bool: return m.what == "died" and int(m.who) == int(f.who)):
			continue
		var waiting: Array = needs.call("inner", p).news
		if not waiting.any(func(x: Dictionary) -> bool: return int(x.who) == int(f.who)):
			NpcSenses.grieve(sim, p, sim.person(f.who))


static func knows(p: Person, dead: int) -> bool:
	return not NpcMemory.latest(p, "died", dead).is_empty()


static func options(n: NpcSystem, sim: Sim, p: Person, m: Dictionary, all: Array[Dictionary]) -> void:
	if NpcMind.illness(p) > 55.0 or p.health < 30.0:
		return
	for f: Dictionary in n.funerals:
		if not knows(p, f.who) or sim.clock.t > float(f.until) - 10.0:
			continue
		var dead: Person = sim.person(f.who)
		if NpcMemory.warmth(p, f.who) < float(_d.cared_from) and dead.home != p.home:
			continue
		var walk: float = NpcWalk.metres(p, sim.map.centre(PLACE)) * 1.35 / (float(Data.dict("body").walk_m_per_min) * 0.85)
		if sim.clock.t > float(f.at) - walk - float(_d.gather_min):
			all.append({"do": "funeral", "who": f.who, "score": float(_d.pull)})
	var grief: Dictionary = NpcMemory.grief(sim, p)
	if not grief.is_empty() and n.graves.any(func(g: Dictionary) -> bool: return int(g.who) == int(grief.who)) and sim.clock.between(9.0, 18.5):
		all.append({"do": "mourn", "who": grief.who, "score": 22.0 + float(grief.weight) * 0.35 + NpcMind.noise(sim)})


static func attend(n: NpcSystem, sim: Sim, p: Person, m: Dictionary, t: Dictionary) -> bool:
	for f: Dictionary in n.funerals:
		if int(f.who) != int(t.who):
			continue
		if not t.has("spot"):
			t.spot = NpcWalk.spot(sim, p, f.pos, float(_d.ring_m))
		if not NpcWalk.go(sim, p, t.spot):
			return true
		if f.began and not t.get("spoke", false) and sim.rng.randf() < 0.12:
			t.spoke = true
			NpcTalk.murmur(n, sim, p, "funeral", 0, {"who": f.name})
			if NpcMemory.warmth(p, f.who) > 40.0:
				sim.submit(p.id, &"gesture", {"kind": "cry"})
		NpcMind.wait(sim, m, 2.0)
		return true
	return false


## Some time alone at the grave, in the days after.
static func mourn(n: NpcSystem, sim: Sim, p: Person, m: Dictionary, t: Dictionary) -> bool:
	if not t.has("spot"):
		for g: Dictionary in n.graves:
			if int(g.who) == int(t.who):
				t.spot = NpcWalk.spot(sim, p, g.pos)
				t.name = g.name
		if not t.has("spot"):
			return false
	if not NpcWalk.go(sim, p, t.spot):
		return true
	if not t.has("until"):
		t.until = sim.clock.t + sim.rng.randf_range(15.0, 40.0)
		NpcTalk.murmur(n, sim, p, "mourn", 0, {"who": t.name})
	NpcMind.wait(sim, m, 5.0)
	if sim.clock.t < float(t.until):
		return true
	NpcMind.cool(sim, m, "mourn", 1300.0)
	return false
