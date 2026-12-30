class_name NpcFun extends RefCounted
## Things worth doing for themselves. The `play` verb is the same for players
## and neighbours: sit, ball, music, swim and fish, alone or together.

static var _d: Dictionary = Data.dict("npc").fun


# --- The verb ---

static func play(n: NpcSystem, sim: Sim, p: Person, args: Dictionary) -> Dictionary:
	if args.get("stop", false):
		if p.activity.get("verb", "") != "play":
			return SimSystem.fail("cannot")
		_stop(n, p)
		return SimSystem.done()
	var kind: String = args.get("kind", "")
	if not _d.kinds.has(kind):
		return SimSystem.fail("bad_kind")
	var row: Dictionary = _d.kinds[kind]
	if p.place not in row.at:
		return SimSystem.fail("not_here")
	if not sim.clock.between(float(row.from), float(row.to)):
		return SimSystem.fail("closed")
	if kind != "sit" and (NpcMind.illness(p) >= float(_d.too_ill) or p.health < 40.0):
		return SimSystem.fail("too_ill")
	var at: String = ""
	if row.has("fixture"):
		at = args.get("object", _nearest(sim, p, row.fixture))
		if sim.map.fixtures.get(at, {}).get("kind", "") != row.fixture:
			return SimSystem.fail("cannot")
		if not sim.can_reach_fixture(p, at):
			return SimSystem.fail("too_far")
		if row.has("seats") and _on(sim, at, p) >= int(row.seats):
			return SimSystem.fail("in_use")
	p.path.clear()
	p.activity = {"verb": "play", "kind": kind, "since": sim.clock.t}
	if at != "":
		p.activity["object"] = at
	n.playing[p.id] = {"kind": kind, "next": sim.clock.t + float(_d.slice_min)}
	return SimSystem.done({"with": partners(sim, p, kind)})


static func _nearest(sim: Sim, p: Person, kind: String) -> String:
	var best: String = ""
	var least: float = INF
	for f: String in sim.map.fixtures:
		if sim.map.fixtures[f].kind == kind and sim.map.fixtures[f].place == p.place and NpcWalk.metres(p, sim.map.fixtures[f].pos) < least:
			least = NpcWalk.metres(p, sim.map.fixtures[f].pos)
			best = f
	return best


static func _on(sim: Sim, at: String, but: Person) -> int:
	var count: int = 0
	for o: Person in sim.people.values():
		if o != but and o.alive and o.activity.get("verb", "") == "play" and o.activity.get("object", "") == at:
			count += 1
	return count


static func _stop(n: NpcSystem, p: Person) -> void:
	n.playing.erase(p.id)
	if p.activity.get("verb", "") == "play":
		p.activity = {}


## Those playing the same near them, and for music those who sit and listen.
static func partners(sim: Sim, p: Person, kind: String) -> Array[int]:
	var out: Array[int] = []
	for o: Person in sim.people.values():
		if o == p or not o.alive or o.place != p.place or o.activity.get("verb", "") != "play" or not sim.near(p, o.pos, float(_d.together_m)):
			continue
		if o.activity.kind == kind or kind in ["sit", "music"] and o.activity.kind in ["sit", "music"]:
			out.append(o.id)
	return out


## Every half hour of it does them good, and more so in company.
static func pass_time(n: NpcSystem, sim: Sim) -> void:
	for id: int in n.playing.keys():
		var p: Person = sim.person(id)
		if p == null or not p.alive or p.activity.get("verb", "") != "play":
			n.playing.erase(id)
			continue
		if not p.path.is_empty() or p.activity.has("object") and not sim.can_reach_fixture(p, p.activity.object):
			_stop(n, p)
			continue
		var now: Dictionary = n.playing[id]
		if sim.clock.t < float(now.next):
			continue
		now.next = float(now.next) + float(_d.slice_min)
		var row: Dictionary = _d.kinds[now.kind]
		if not sim.clock.between(float(row.from), float(row.to)):
			_stop(n, p)
			continue
		var with: Array[int] = partners(sim, p, now.kind)
		sim.emit_event(&"played", id, {"kind": now.kind, "minutes": float(_d.slice_min), "with": with})
		for o: int in with:
			NpcMemory.add(sim, p, "fun", o, id, String(Data.dict("lines").doing[now.kind]))
		if now.kind == "fish" and sim.rng.randf() < float(_d["catch"].chance):
			_catch(sim, p)


static func _catch(sim: Sim, p: Person) -> void:
	var grams: float = roundf(sim.rng.randf_range(float(_d["catch"].grams[0]), float(_d["catch"].grams[1])))
	var load_g: float = 0.0
	for i: Item in sim.carried(p.id, "bag"):
		load_g += float(sim.system(&"economy").call("weight_of", sim, i))
	var bag: bool = load_g + grams <= float(Data.dict("shops").carry.bag_g)
	var fish: Item = sim.make_item("fish", grams, Sim.in_bag(p) if bag else Sim.at_place(p.place, p.pos), p.key(), "caught")
	sim.emit_event(&"caught", p.id, {"item": fish.id, "kind": "fish", "amount": grams})


# --- Free time ---

static func options(n: NpcSystem, sim: Sim, p: Person, m: Dictionary, all: Array[Dictionary]) -> void:
	if not sim.clock.between(float(_d.go_from), float(_d.go_to) - 0.8) or not NpcMind.ready(sim, m, "fun"):
		return
	var low: float = clampf(60.0 - float(p.needs.mood), -10.0, 25.0) * 0.3
	var score: float = 28.0 + NpcMind.trait_of(p, "playful") * 14.0 + low + (7.0 if sim.clock.hour() > 15.0 else 0.0)
	if float(p.needs.energy) < 40.0:
		score -= 12.0
	if not NpcMemory.grief(sim, p).is_empty():
		score -= float(NpcMemory.grief(sim, p).weight) * 0.35
	var kind: String = _wish(sim, p)
	var place: String = _where(sim, p, kind)
	# What others are doing right here, or asked them to.
	for o: Person in sim.living():
		if o != p and o.place == p.place and o.activity.get("verb", "") == "play" and NpcMemory.warmth(p, o.id) > -5.0 and _may(sim, p, o.activity.kind):
			kind = o.activity.kind
			place = p.place
			score += 9.0
			break
	var asked: Dictionary = m.invite
	if not asked.is_empty() and sim.clock.t < float(asked.until):
		all.append({"do": "fun", "kind": asked.kind, "place": asked.place, "score": score + 16.0})
	all.append({"do": "fun", "kind": kind, "place": place, "score": score + NpcMind.noise(sim)})


static func _wish(sim: Sim, p: Person) -> String:
	var likes: Array = p.traits.get("likes", ["sit"])
	var kind: String = likes[sim.rng.randi_range(0, likes.size() - 1)]
	if sim.rng.randf() < 0.22:
		kind = _d.kinds.keys()[sim.rng.randi_range(0, _d.kinds.size() - 1)]
	return kind if _may(sim, p, kind) else "sit"


static func _may(sim: Sim, p: Person, kind: String) -> bool:
	var row: Dictionary = _d.kinds[kind]
	if not sim.clock.between(float(row.from), float(row.to) - 1.0):
		return false
	return kind != "swim" or NpcMind.illness(p) < 5.0 and p.age < 62.0


static func _where(sim: Sim, p: Person, kind: String) -> String:
	if kind == "music":
		return p.home if sim.rng.randf() < 0.4 else "green"
	if kind == "sit":
		return ["green", "pond"][sim.rng.randi_range(0, 1)]
	return _d.kinds[kind].at[0]


static func fun(n: NpcSystem, sim: Sim, p: Person, m: Dictionary, t: Dictionary) -> bool:
	if t.has("until"):
		if p.activity.get("verb", "") != "play" or sim.clock.t > float(t.until):
			sim.submit(p.id, &"play", {"stop": true})
			NpcMind.cool(sim, m, "fun", sim.rng.randf_range(60.0, 200.0))
			return false
		if sim.rng.randf() < 0.1:
			var with: Array[int] = partners(sim, p, t.kind)
			NpcTalk.murmur(n, sim, p, "fun." + String(t.kind), with[0] if not with.is_empty() else 0)
			if not with.is_empty() and sim.rng.randf() < 0.5:
				sim.submit(p.id, &"gesture", {"kind": "laugh", "to": with[0]})
		NpcMind.wait(sim, m, 5.0)
		return true
	var row: Dictionary = _d.kinds[t.kind]
	if not t.has("spot"):
		if m.invite.get("place", "") == t.place and m.invite.get("kind", "") == t.kind:
			var by: Person = sim.person(m.invite.by)
			if by.alive and by.place == p.place and sim.near(p, by.pos, float(Data.dict("body").talk_m)):
				NpcTalk.murmur(n, sim, p, "invite.yes", by.id)
			m.invite = {}
		else:
			NpcTalk.invite(n, sim, p, t.kind, t.place)
		if row.has("fixture"):
			t.at = _free_fixture(sim, p, t.place, row)
			if t.at == "":
				NpcMind.cool(sim, m, "fun", 60.0)
				return false
			t.spot = NpcWalk.spot(sim, p, sim.map.fixtures[t.at].pos)
		else:
			t.spot = _near_players(sim, p, t.place, t.kind)
	if not NpcWalk.go(sim, p, t.spot):
		return true
	var args: Dictionary = {"kind": t.kind}
	if t.has("at"):
		args["object"] = t.at
	var r: Dictionary = sim.submit(p.id, &"play", args)
	if not r.ok:
		t.erase("spot")
		t.tries = int(t.get("tries", 0)) + 1
		if int(t.tries) > 2:
			NpcMind.cool(sim, m, "fun", 60.0)
			return false
		return true
	t.until = sim.clock.t + sim.rng.randf_range(float(_d.minutes[0]), float(_d.minutes[1]))
	return true


static func _free_fixture(sim: Sim, p: Person, place: String, row: Dictionary) -> String:
	var best: String = ""
	var most: int = -1
	for f: String in sim.map.fixtures:
		if sim.map.fixtures[f].place == place and sim.map.fixtures[f].kind == row.fixture:
			var there: int = _on(sim, f, p)
			if there < int(row.get("seats", 4)) and there > most:  # where the others are, if there is room
				most = there
				best = f
	return best


static func _near_players(sim: Sim, p: Person, place: String, kind: String) -> Vector3:
	for o: Person in sim.living():
		if o != p and o.place == place and o.activity.get("verb", "") == "play" and o.activity.kind in [kind, "music"]:
			return NpcWalk.spot(sim, p, o.pos, 3.0 if kind == "ball" else 1.8)
	return NpcWalk.wander_spot(sim, p, place)
