class_name Reach extends RefCounted
## Finds the one thing that the eye points at. Nothing else is ever offered.


## The target for someone at `me`, seen from `eye` along `ahead` (unit length). `far` is true when it can be
## seen and named but not touched from here.
static func find(town: Town, me: Person, eye: Vector3, ahead: Vector3) -> Dictionary:
	var r: Dictionary = Data.dict("play").reach
	var best: Dictionary = {}
	var least: float = float(r.off_centre_m)
	for t: Dictionary in all(town, me):
		var at: Vector3 = t.at
		var along: float = (at - eye).dot(ahead)
		if along < 0.1:
			continue
		var on_ray: Vector3 = eye + ahead * along
		var off: float = on_ray.distance_to(at)
		if t.type == "person":  # anywhere on the body will do
			off = Vector2(on_ray.x - at.x, on_ray.z - at.z).length() + maxf(absf(on_ray.y - at.y) - 0.7, 0.0) - 0.15
		elif t.has("far"):  # what is in reach comes first
			if off > float(r.thing_off_m):
				continue
			off += 0.2
		off += float(t.get("shy", 0.0)) + 0.03 * at.distance_to(me.pos)
		if off < least:
			least = off
			best = t
	return best


## Everything that could be touched, or talked to, from here.
static func all(town: Town, me: Person) -> Array[Dictionary]:
	var sim: Sim = World.sim
	var out: Array[Dictionary] = []
	var far: float = float(Data.dict("play").reach.name_m)
	for p: Person in sim.living():
		if p.id != me.id and p.place == me.place and sim.near(me, p.pos, far) and town.people.views.has(p.id):
			out.append({"type": "person", "id": p.id, "kind": "person", "place": p.place, "at": town.people.views[p.id].chest()})
	for id: int in town.things.views:
		var i: Item = sim.item(id)
		if i == null or sim.item_place(i) != me.place:
			continue
		var at: Vector3 = town.things.views[id].middle()
		var row: Dictionary = {"type": "item", "id": id, "kind": i.kind, "place": me.place, "at": at}
		if not sim.can_reach(me, i):
			if not sim.near(me, at, float(Data.dict("play").reach.thing_m)):
				continue
			row.far = true
		out.append(row)
	for s: Dictionary in town.fixtures.spots:
		var ok: bool = sim.near(me, s.at, float(Data.dict("body").reach_m))
		if sim.map.fixtures.has(s.id):
			ok = sim.can_reach_fixture(me, s.id)
		if ok and (s.kind == "door" or s.place == me.place):
			var row: Dictionary = {"type": "fixture", "id": s.id, "kind": s.kind, "place": s.place, "at": s.at}
			row.shy = {"door": 0.25, "stall": 0.12, "counter": 0.12, "bed": -0.15, "stove": -0.05, "field": -0.3, "water": -0.3}.get(s.kind, 0.05)
			out.append(row)
	return out
