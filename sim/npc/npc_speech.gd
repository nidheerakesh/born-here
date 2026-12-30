class_name NpcSpeech extends RefCounted
## The say and gesture verbs, the same for everyone. Speech is only ever speech.

const MOST: int = 200
const GESTURES: Array[String] = ["wave", "nod", "shake_head", "point", "hug", "bow", "laugh", "cry"]


static func say(sim: Sim, p: Person, args: Dictionary) -> Dictionary:
	var text: String = String(args.text).strip_escapes().strip_edges().left(MOST)
	if text == "":
		return SimSystem.fail("bad_args")
	var why: String = _reaches(sim, p, args, float(Data.dict("body").talk_m))
	if why != "":
		return SimSystem.fail(why)
	sim.emit_event(&"said", p.id, {"text": text, "to": args.get("to", 0)})
	return SimSystem.done()


static func gesture(sim: Sim, p: Person, args: Dictionary) -> Dictionary:
	if args.kind not in GESTURES:
		return SimSystem.fail("bad_kind")
	var far: float = float(Data.dict("body").reach_m) if args.kind == "hug" else float(Data.dict("body").see_m)
	var why: String = _reaches(sim, p, args, far)
	if why != "":
		return SimSystem.fail(why)
	sim.emit_event(&"gestured", p.id, {"kind": args.kind, "to": args.get("to", 0)})
	return SimSystem.done()


static func _reaches(sim: Sim, p: Person, args: Dictionary, metres: float) -> String:
	if not args.has("to") or int(args.to) == 0:
		return ""
	var o: Person = sim.person(args.to)
	if o == null:
		return "no_such_person"
	if o == p or not o.alive:
		return "cannot"
	return "" if o.place == p.place and sim.near(p, o.pos, metres) else "too_far"
