class_name NpcSpy extends Sim
## The same world, but every request is written down.

var asked: Dictionary = {}       # verb: how often
var refused: Dictionary = {}     # "verb why": how often
var by_person: Dictionary = {}   # person id: [{t, verb, args, ok, why}], only while `keep` is on
var keep: bool = false


static func town(seed_value: int = 1) -> NpcSpy:
	var sim: NpcSpy = NpcSpy.new(seed_value)
	sim._fill_start()
	for s: SimSystem in sim.systems.values():
		s.setup(sim)
	return sim


func submit(actor: int, verb: StringName, args: Dictionary) -> Dictionary:
	var r: Dictionary = super.submit(actor, verb, args)
	asked[verb] = int(asked.get(verb, 0)) + 1
	if not r.ok:
		var k: String = "%s %s" % [verb, r.why]
		refused[k] = int(refused.get(k, 0)) + 1
	if keep:
		if not by_person.has(actor):
			by_person[actor] = []
		by_person[actor].append({"t": clock.t, "verb": verb, "args": args, "ok": r.ok, "why": r.why})
	return r
