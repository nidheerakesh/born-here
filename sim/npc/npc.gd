extends SimSystem
## STUB. NPCs walk to work and back, and answer speech.


func verbs() -> Array[StringName]:
	return [&"say", &"gesture"]


func apply(sim: Sim, actor: Person, verb: StringName, args: Dictionary) -> Dictionary:
	if verb == &"say":
		sim.emit_event(&"said", actor.id, {"text": String(args.text).left(200), "to": args.get("to", 0)})
	else:
		sim.emit_event(&"gestured", actor.id, {"kind": args.kind, "to": args.get("to", 0)})
	return done()


func step(sim: Sim, _game_min: float) -> void:
	for p: Person in sim.living():
		if p.is_player or not p.path.is_empty():
			continue
		var want: String = p.home
		if p.job != "":
			var j: Dictionary = Data.dict("jobs")[p.job]
			if sim.clock.between(j.from, j.to):
				want = j.place
		if p.place != want:
			sim.submit(p.id, &"move_to", {"place": want})
