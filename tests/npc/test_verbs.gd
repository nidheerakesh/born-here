extends TestCase
## The neighbours live by the shared verbs alone. Between one request and the
## next, nothing a person has or needs may change while a mind is at work.

## Writes down the state of the town after every request.
class Guard extends NpcSpy:
	var on: bool = false
	var last: int = 0
	var broken: Array[String] = []

	## How long `play` lasts is the verb's own business, as with `work` and `sleep`.
	func state() -> int:
		var all: Array = [accounts, rng.seed]
		for p: Person in people.values():
			all.append([p.pos, p.place, p.needs, p.health, p.conditions, p.job, p.path, p.activity if p.activity.get("verb", "") != "play" else {}])
		for i: Item in items.values():
			all.append([i.id, i.amount, i.owner, i.where])
		return hash(all)

	func submit(actor: int, verb: StringName, args: Dictionary) -> Dictionary:
		if on and state() != last:
			broken.append("before %s of %d" % [verb, actor])
		var was: bool = on
		on = false
		var r: Dictionary = super.submit(actor, verb, args)
		on = was
		last = state()
		return r


func test_only_requests_change_the_town() -> void:
	var sim: Guard = Guard.new(5)
	sim._fill_start()
	for s: SimSystem in sim.systems.values():
		s.setup(sim)
	var npc: NpcSystem = NpcKit.npc(sim)
	npc.drive(1, true)
	# What comes of half an hour of play or a memory is told as an event, and
	# the needs system answers it, for players too. Those changes are expected.
	sim.event.connect(func(e: Dictionary) -> void:
		if e.type in [&"played", &"remembered", &"caught"]:
			sim.last = sim.state())
	for n: int in 1440 * 3 / 2:
		sim.clock.t += 2.0
		for name: StringName in sim.systems:
			if name != &"npc":
				sim.systems[name].step(sim, 2.0)
				continue
			sim.last = sim.state()
			sim.on = true
			npc.step(sim, 2.0)
			if sim.state() != sim.last:
				sim.broken.append("after a tick at %s" % NpcDiary.at(sim))
			sim.on = false
	same(sim.broken, [] as Array[String], "changes nobody asked for")
	check(sim.asked.size() >= 12, "they used many verbs: %s" % [sim.asked.keys()])
	var known: Array = Data.dict("verbs").keys()
	for v: StringName in sim.asked:
		check(String(v) in known, "a shared verb: " + v)
	for k: String in sim.refused:
		check(not k.ends_with("bad_args") and not k.ends_with("cannot") or k == "play cannot", "a request that made no sense: " + k)


## The same, read from the code: no file of theirs writes to these.
func test_the_code_writes_nothing_directly() -> void:
	var rule: RegEx = RegEx.create_from_string("\\.(money|health|pos|place|job|alive|needs(\\.\\w+|\\[[^\\]]+\\])?|conditions|amount|owner|where)\\s*[-+*/]?=[^=]|\\.(move_item|destroy_item|split_item|merge_items)\\(|needs\\.(hunger|mood)\\s*=")
	for file: String in DirAccess.get_files_at("res://sim/npc"):
		if not file.ends_with(".gd"):
			continue
		var n: int = 0
		for line: String in FileAccess.get_file_as_string("res://sim/npc/" + file).split("\n"):
			n += 1
			if rule.search(line) != null and not line.contains("p.pos).normalized") and not line.contains("t.place = ") and not line.contains("t.pos"):
				check(false, "%s:%d %s" % [file, n, line.strip_edges()])
			if (line.contains("sim.pay(") or line.contains("sim.make_item(")) and file not in ["npc_town.gd", "npc_fun.gd"]:
				check(false, "%s:%d %s" % [file, n, line.strip_edges()])
	check(true, "read")


## A player is held to the same rules.
func test_play_is_open_to_players() -> void:
	var sim: Sim = Sim.new_game(1)
	NpcKit.to_hour(sim, 12.0)
	NpcKit.well(sim.person(1))
	NpcKit.alone(sim, [1])
	NpcKit.stand(sim, 1, "market")
	same(sim.submit(1, &"play", {"kind": "swim"}).why, "not_here", "no water at the market")
	same(sim.submit(1, &"play", {"kind": "gamble"}).why, "bad_kind", "no such fun")
	same(sim.submit(1, &"play", {"stop": true}).why, "cannot", "nothing to stop")
	NpcKit.stand(sim, 1, "green")
	var mood: float = sim.person(1).needs.mood
	var got: Array[Dictionary] = NpcKit.listen(sim, ["played"])
	check(sim.submit(1, &"play", {"kind": "ball"}).ok, "ball on the green")
	sim.step(65.0)
	same(got.size(), 2, "two half hours")
	check(float(sim.person(1).needs.mood) > mood, "and it did them good")
	sim.submit(1, &"move_to", {"place": "pond"})
	sim.step(2.0)
	check(sim.person(1).activity.is_empty(), "walking off ends it")
	sim.step(60.0)
	same(sim.submit(1, &"play", {"kind": "swim"}).why, "too_far", "the water is over there")
	sim.person(1).pos = sim.map.fixtures["pond/bank_1"].pos + Vector3(0.5, 0, 0)
	check(sim.submit(1, &"play", {"kind": "fish"}).ok, "fishing")
	sim.step(60.0 * 6)
	var fish: Array = sim.carried(1).filter(func(i: Item) -> bool: return i.kind == "fish")
	check(not fish.is_empty(), "a day at the water brings a fish")
	check(sim.submit(1, &"play", {"stop": true}).ok, "enough")
