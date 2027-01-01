extends SimSystem
## Walking. The only thing that changes a person's position.


func verbs() -> Array[StringName]:
	return [&"move_to"]


func apply(sim: Sim, actor: Person, _verb: StringName, args: Dictionary) -> Dictionary:
	if args.has("place") and not sim.map.places.has(String(args.place)):
		return fail("no_such_place")
	if not args.has("place") and not args.has("pos"):
		return fail("bad_args")
	var target: Vector3 = args.get("pos", sim.map.centre(args.place) if args.has("place") else actor.pos)
	target.y = 0.0
	actor.running = args.get("run", false)
	if actor.activity.get("verb", "") == "work":
		actor.activity = {}
	# A player steers a few steps at a time, so short hops go straight there, up to any wall.
	if actor.is_player and not args.has("place") and not args.get("find_way", false):
		actor.path = sim.map.steer(actor.pos, target)
	else:
		actor.path = sim.map.route(actor.pos, target)
	return done({"steps": actor.path.size()})


func step(sim: Sim, game_min: float) -> void:
	var body: Dictionary = Data.dict("body")
	for p: Person in sim.living():
		if p.path.is_empty() or not p.is_awake():
			continue
		var speed: float = float(body.run_m_per_min if p.running else body.walk_m_per_min)
		var left: float = speed * game_min * pace(p)
		while left > 0.0 and not p.path.is_empty():
			var gap: Vector3 = p.path[0] - p.pos
			if gap.length() > 0.01:
				p.facing = atan2(gap.x, gap.z)
			if gap.length() <= left:
				left -= gap.length()
				p.pos = p.path.pop_front()
			else:
				p.pos += gap.normalized() * left
				left = 0.0
		var now: String = sim.map.place_at(p.pos)
		if now != p.place:
			var was: String = p.place
			p.place = now
			sim.emit_event(&"entered", p.id, {"from": was, "to": now})
		if p.path.is_empty():
			sim.emit_event(&"arrived", p.id)


## Old, ill and tired people walk more slowly.
static func pace(p: Person) -> float:
	var tired: float = remap(clampf(float(p.needs.get("energy", 100.0)), 0.0, 30.0), 0.0, 30.0, 0.6, 1.0)
	var ill: float = remap(clampf(p.health, 0.0, 60.0), 0.0, 60.0, 0.5, 1.0)
	var old: float = 0.75 if p.age > 60.0 else 1.0
	return tired * ill * old
