class_name Reach extends RefCounted
## Finds the one thing in front: first what the eye points at, else what the body stands before.


## The target for someone at `me`, seen from `eye` along `ahead` (unit length), with the body turned to `yaw`.
static func find(town: Town, me: Person, eye: Vector3, ahead: Vector3, yaw: float) -> Dictionary:
	var r: Dictionary = Data.dict("play").reach
	var best: Dictionary = {}
	var least: float = float(r.off_centre_m)
	var near: Dictionary = {}
	var nearest: float = float(r.near_m)
	var front: Vector3 = Vector3(sin(yaw), 0, cos(yaw))
	for t: Dictionary in all(town, me):
		var at: Vector3 = t.at
		var along: float = (at - eye).dot(ahead)
		if along > 0.1:
			var off: float = (eye + ahead * along).distance_to(at)
			if t.type == "person":  # anywhere on the body will do
				var on_ray: Vector3 = eye + ahead * along
				off = Vector2(on_ray.x - at.x, on_ray.z - at.z).length() + maxf(absf(on_ray.y - at.y) - 0.7, 0.0) - 0.15
			off += float(t.get("shy", 0.0)) + 0.03 * at.distance_to(me.pos)
			if off < least:
				least = off
				best = t
		var to: Vector3 = Vector3(at.x - me.pos.x, 0, at.z - me.pos.z)
		if to.length() < nearest and (to.length() < 0.35 or to.normalized().dot(front) > 0.72):
			nearest = to.length()
			near = t
	return best if not best.is_empty() else near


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
		if i != null and sim.can_reach(me, i):
			out.append({"type": "item", "id": id, "kind": i.kind, "place": me.place, "at": town.things.views[id].middle()})
	for s: Dictionary in town.fixtures.spots:
		var ok: bool = sim.near(me, s.at, float(Data.dict("body").reach_m))
		if sim.map.fixtures.has(s.id):
			ok = sim.can_reach_fixture(me, s.id)
		if ok and (s.kind == "door" or s.place == me.place):
			var row: Dictionary = {"type": "fixture", "id": s.id, "kind": s.kind, "place": s.place, "at": s.at}
			row.shy = {"door": 0.25, "stall": 0.12, "counter": 0.12, "bed": -0.15, "field": -0.3, "water": -0.3}.get(s.kind, 0.05)
			out.append(row)
	return out
