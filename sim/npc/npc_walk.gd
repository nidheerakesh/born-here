class_name NpcWalk extends RefCounted
## Where to stand and how to get there. People go through doors, keep an arm's
## length from each other, and never stop on the road.


## Walks to a spot. True once they are there.
static func go(sim: Sim, p: Person, pos: Vector3) -> bool:
	pos = sim.map.standing(pos)
	if p.path.is_empty() and sim.near(p, pos, 0.25) and _free(sim, p, p.pos):
		return true
	if not p.path.is_empty():
		return false
	var place: String = sim.map.place_at(pos)
	if p.place == place and not _free(sim, p, pos):
		if sim.near(p, pos, 1.3) and _free(sim, p, p.pos):
			return true  # somebody was faster, so they stay beside it
		pos = spot(sim, p, pos)
		if sim.near(p, pos, 0.25):
			return true  # no room anywhere near
	if p.is_player and p.place != place:
		sim.submit(p.id, &"move_to", {"place": place})  # a player with a position would go straight through walls
	else:
		sim.submit(p.id, &"move_to", {"pos": pos})
	return false


## Walks to a free spot within reach of something. True once it can be touched.
static func reach(sim: Sim, p: Person, target: Vector3) -> bool:
	if p.path.is_empty() and p.place == sim.map.place_at(target) and sim.near(p, target, 1.85) and _free(sim, p, p.pos):
		return true
	return go(sim, p, spot(sim, p, target)) and sim.near(p, target, 1.95)


static func to_fixture(sim: Sim, p: Person, fixture: String) -> bool:
	return reach(sim, p, sim.map.fixtures[fixture].pos)


## Somewhere free in a place, not always the same.
static func wander_spot(sim: Sim, p: Person, place: String) -> Vector3:
	var c: Vector3 = sim.map.centre(place)
	var size: Array = sim.map.places[place].size
	if sim.map.places[place].kind == "pond":  # the middle of it is water
		var dry: Array = sim.map.places[place].fixtures.keys()
		return spot(sim, p, sim.map.fixtures[dry[sim.rng.randi_range(0, dry.size() - 1)]].pos)
	var best: Vector3 = c
	for n: int in 6:
		best = c + Vector3(sim.rng.randf_range(-0.38, 0.38) * float(size[0]), 0.0, sim.rng.randf_range(-0.38, 0.38) * float(size[2]))
		if inside(sim, place, best) and _free(sim, p, best):
			break
	return best


## A free spot round `target`, on the side of the middle of the room.
static func spot(sim: Sim, p: Person, target: Vector3, away: float = 0.0) -> Vector3:
	var place: String = sim.map.place_at(target)
	var c: Vector3 = sim.map.centre(place) if place != "street" else p.pos
	var to: Vector3 = c - target
	var angle: float = atan2(to.x, to.z) if Vector2(to.x, to.z).length() > 0.2 else 0.0
	var r: float = away if away > 0.0 else float(Data.dict("npc").stand_m)
	for ring: int in 2:
		for n: int in 9:
			var turn: float = ceilf(n / 2.0) * (0.55 if n % 2 == 0 else -0.55)
			var at: Vector3 = target + Vector3(sin(angle + turn), 0.0, cos(angle + turn)) * r
			at.y = 0.0
			if inside(sim, place, at) and _free(sim, p, at):
				return at
		r = minf(r + 0.6, 1.8) if away <= 0.0 else r + 0.8
	# Crowded: anywhere free round it, close enough to touch it if there is such a spot.
	for far: float in [0.6, 0.9, 1.2, 1.5, 1.8, 2.4, 3.0]:
		for n: int in 16:
			var at: Vector3 = target + Vector3(sin(angle + n * TAU / 16.0), 0.0, cos(angle + n * TAU / 16.0)) * far
			at.y = 0.0
			if inside(sim, place, at) and _free(sim, p, at):
				return at
	return Vector3(target.x, 0.0, target.z) + to.normalized() * float(Data.dict("npc").stand_m)


static func inside(sim: Sim, place: String, at: Vector3) -> bool:
	if place == "street":
		return true
	if sim.map.has_floor_plan(place):
		return sim.map.place_at(at) == place and sim.map.can_stand(at)
	var c: Vector3 = sim.map.centre(place)
	var size: Array = sim.map.places[place].size
	return absf(at.x - c.x) <= float(size[0]) * 0.5 - 0.35 and absf(at.z - c.z) <= float(size[2]) * 0.5 - 0.35


## Nobody else stands there or is on the way there.
static func _free(sim: Sim, p: Person, at: Vector3) -> bool:
	var elbow: float = float(Data.dict("npc").elbow_m)
	for o: Person in sim.people.values():
		if o == p or not o.alive:
			continue
		var there: Vector3 = o.path[-1] if not o.path.is_empty() else o.pos
		if absf(there.x - at.x) < elbow and absf(there.z - at.z) < elbow:
			return false
	return true


static func metres(a: Person, b: Vector3) -> float:
	return Vector2(a.pos.x - b.x, a.pos.z - b.z).length()
