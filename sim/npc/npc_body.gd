class_name NpcBody extends RefCounted
## Sleep, water, washing and doing nothing much.

static var _d: Dictionary = Data.dict("npc")


static func options(n: NpcSystem, sim: Sim, p: Person, m: Dictionary, all: Array[Dictionary]) -> void:
	var now: float = sim.clock.t
	var home: bool = p.place == p.home
	var energy: float = p.needs.energy
	var ill: float = NpcMind.illness(p)
	# Bed
	if now >= float(m.bed_at) and energy < float(_d.day.wide_awake):
		all.append({"do": "sleep", "score": 72.0 + minf((now - float(m.bed_at)) / 6.0, 22.0)})
	elif energy < float(_d.day.nap_below):
		all.append({"do": "sleep", "score": 96.0 - energy})
	elif ill >= float(_d.care.rest_from) or p.health < float(_d.care.weak_health):
		all.append({"do": "rest", "score": 60.0})
	# Water
	var thirst: float = p.needs.thirst
	var w: Dictionary = _d.needs.drink
	if thirst < float(w.must):
		all.append({"do": "drink", "score": 97.0 - thirst * 0.2})
	elif thirst < float(w.soon):
		all.append({"do": "drink", "score": 64.0 + float(w.soon) - thirst})
	elif thirst < float(w.handy) and _tap_here(sim, p) != "" and p.activity.is_empty():
		all.append({"do": "drink", "score": 50.0})
	# Washing
	var clean: float = p.needs.hygiene
	var s: Dictionary = _d.needs.wash
	if clean < float(s.must) and thirst > float(w.must):
		all.append({"do": "wash", "score": 66.0})
	elif home and (clean < float(s.soon) or clean < float(s.morning) and sim.clock.between(4, 9)):
		all.append({"do": "wash", "score": 52.0})
	# Nothing much
	if ill < 20.0 and sim.clock.between(8, 20.5):
		all.append({"do": "stroll", "score": 12.0 + NpcMind.noise(sim)})


# --- Sleep ---

static func sleep(_n: NpcSystem, sim: Sim, p: Person, m: Dictionary, _t: Dictionary) -> bool:
	if p.place != p.home and float(p.needs.energy) > 4.0:
		NpcWalk.reach(sim, p, sim.map.centre(p.home))
		return true
	return _lie_down(sim, p, m)


## Walks to bed and lies down. Returns false once asleep, or if it cannot be done.
static func _lie_down(sim: Sim, p: Person, m: Dictionary) -> bool:
	var bed: String = NpcHome.bed_of(sim, p) if p.place == p.home else ""
	if bed == "":
		sim.submit(p.id, &"sleep", {})
		return false
	if not NpcWalk.go(sim, p, _bedside(sim, bed)):
		return true
	var r: Dictionary = sim.submit(p.id, &"sleep", {"object": bed})
	if not r.ok:
		NpcMind.wait(sim, m, 1.0)
		return r.why == "in_use"
	return false


static func _bedside(sim: Sim, bed: String) -> Vector3:
	return sim.map.fixtures[bed].pos


## Asleep: is it time to get up?
static func asleep(n: NpcSystem, sim: Sim, p: Person, m: Dictionary) -> void:
	var now: float = sim.clock.t
	var night: bool = now >= float(m.bed_at) - 90.0
	var slept: float = now - float(p.activity.since)
	var up: bool = false
	var energy: float = p.needs.energy
	if night:
		up = now >= float(m.wake_at) and (energy >= float(_d.day.up_from) or now >= float(m.wake_at) + 150.0)
	elif NpcMind.illness(p) < float(_d.care.rest_from):
		up = slept > 90.0 and energy >= 60.0
	if not up and slept >= 60.0 and int(now) % 10 == p.id % 10:
		up = float(p.needs.thirst) < 20.0
		if not up and not night or float(p.needs.hunger) < 12.0:
			up = float(p.needs.thirst) < 50.0 or float(p.needs.hunger) < 60.0 and NpcHome.meal(n, sim, p) != null
	if up:
		wake(n, sim, p, m)


static func wake(n: NpcSystem, sim: Sim, p: Person, m: Dictionary) -> void:
	if not sim.submit(p.id, &"sleep", {"wake": true}).ok:
		return
	m.task = {}
	NpcMind.wait(sim, m, sim.rng.randf_range(1.0, 5.0))
	if int(m.day) != sim.clock.day() and sim.clock.t >= float(m.wake_at) - 120.0:
		NpcMind.plan_day(n, sim, p, m)


## Ill people stay in bed and get up for water, food and the clinic.
static func rest(n: NpcSystem, sim: Sim, p: Person, m: Dictionary, t: Dictionary) -> bool:
	if p.place != p.home:
		NpcWalk.reach(sim, p, sim.map.centre(p.home))
		return true
	if float(p.needs.energy) < 88.0:
		return _lie_down(sim, p, m)
	if sim.clock.t > float(t.get("until", 0.0)):  # slept out, but too weak to go anywhere
		t.spot = NpcWalk.wander_spot(sim, p, p.home)
		t.until = sim.clock.t + sim.rng.randf_range(30.0, 80.0)
	if not NpcWalk.go(sim, p, t.spot):
		return true
	if sim.rng.randf() < 0.12:
		NpcTalk.murmur(n, sim, p, "ill.moan")
	NpcMind.wait(sim, m, 12.0)
	return true


# --- Water ---

static func _tap_here(sim: Sim, p: Person) -> String:
	for f: String in _taps(p):
		if sim.map.fixtures[f].place == p.place:
			return f
	return ""


static func _taps(p: Person) -> Array:
	return [p.home + "/tap"] + (_d.public_taps as Array)


static func near_tap(sim: Sim, p: Person) -> String:
	var best: String = ""
	var least: float = INF
	for f: String in _taps(p):
		var far: float = NpcWalk.metres(p, sim.map.fixtures[f].pos) + (0.0 if sim.map.fixtures[f].place == p.place else 8.0)
		if far < least:
			least = far
			best = f
	return best


static func drink(_n: NpcSystem, sim: Sim, p: Person, m: Dictionary, t: Dictionary) -> bool:
	if not t.has("tap"):
		t.tap = near_tap(sim, p)
	if not NpcWalk.to_fixture(sim, p, t.tap):
		return true
	if not sim.submit(p.id, &"drink", {"object": t.tap}).ok:
		NpcMind.cool(sim, m, "drink", 15.0)
		return false
	return float(p.needs.thirst) < float(_d.needs.drink.until)


static func wash(_n: NpcSystem, sim: Sim, p: Person, m: Dictionary, _t: Dictionary) -> bool:
	if not NpcWalk.to_fixture(sim, p, p.home + "/tap"):
		return true
	sim.submit(p.id, &"use", {"object": p.home + "/tap"})
	NpcMind.wait(sim, m, 4.0)
	return false


# --- Nothing much ---

## At home, now here, now there.
static func potter(_n: NpcSystem, sim: Sim, p: Person, m: Dictionary, t: Dictionary) -> bool:
	if not t.has("spot"):
		t.spot = NpcWalk.wander_spot(sim, p, p.home)
		t.until = sim.clock.t + sim.rng.randf_range(15.0, 50.0)
	if not NpcWalk.go(sim, p, t.spot):
		return true
	NpcMind.wait(sim, m, 5.0)
	return sim.clock.t < float(t.until)


## Out for some air: to one of the open places, and a look around.
static func stroll(_n: NpcSystem, sim: Sim, p: Person, m: Dictionary, t: Dictionary) -> bool:
	if not t.has("spot"):
		var to: String = ["green", "pond", "market", "cemetery"][sim.rng.randi_range(0, 3)]
		t.spot = NpcWalk.wander_spot(sim, p, to)
		t.until = sim.clock.t + sim.rng.randf_range(40.0, 90.0)
	if not NpcWalk.go(sim, p, t.spot):
		return true
	if sim.clock.t < float(t.until):
		NpcMind.wait(sim, m, 5.0)
		return true
	NpcMind.cool(sim, m, "stroll", 240.0)
	return false
