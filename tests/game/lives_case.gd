extends "res://tests/game/live.gd"
## One life after another: nothing of the last one stays behind, and what is shown after is right.


func _all() -> void:
	await boot()
	World.ask(&"sleep", {"wake": true})
	await _nothing_left()
	await _bill()
	_asleep()
	await _heard()
	finish()


func _nothing_left() -> void:
	var town: Town = main.get("town")
	var gate: Dictionary = town.doors.main_of("home")
	gate.kept = true
	await frames(40)
	say(float(gate.open) > 0.9, "a door is held open")
	var nodes: Array[int] = []
	var olds: Array[WeakRef] = []
	for n: int in 4:
		olds.append(weakref(World.sim))
		sim = null
		main.call("keep")
		main.call("to_start")
		await frames(2)
		if n % 2 == 0:
			main.call("go_on", main.get("life"))
		else:
			main.call("new_life", "Bob", "m", {}, 1)
		_know()
		if n == 0:
			say(not gate.kept and float(gate.open) < 0.5, "and is shut again in the next life")
		await frames(20)
		(main.get("screens") as Screens).hud._told.visible = false
		nodes.append(town.find_children("*", "StaticBody3D", true, false).size())
	say(nodes.max() == nodes.min(), "the town holds as many solid bodies after each life: %s" % [nodes])
	var held: int = olds.filter(func(w: WeakRef) -> bool: return w.get_ref() != null).size()
	say(held == 0, "the lives before are let go of: %d of %d still held" % [held, olds.size()])


func _bill() -> void:
	var me: Person = World.me()
	for n: int in 6 * 24 * 12:
		if me.activity.get("verb", "") == "nursed":
			break
		me.needs.thirst = 0.0
		me.needs.hunger = 0.0
		sim.step(10.0)
	await frames(2)
	var s: Screens = main.get("screens")
	say(s._bill != null, "the clinic shows its bill")
	var texts: Array = s._bill.find_children("*", "Label", true, false).map(func(l: Node) -> String: return (l as Label).text)
	main.call("to_start")
	main.call("go_on", main.get("life"))
	_know()
	await frames(2)
	say(s._bill != null and s._bill.find_children("*", "Label", true, false).map(func(l: Node) -> String: return (l as Label).text) == texts, "and the same after Go on in the clinic bed: %s" % [texts])
	World.me().activity = {}


func _asleep() -> void:
	var rosa: Person = sim.people.values().filter(func(p: Person) -> bool: return p.name == "Rosa")[0]
	put(sim.map.standing(sim.map.fixtures["home/table"].pos if sim.map.fixtures.has("home/table") else Vector3(-36, 0, -12)))
	rosa.place = "home"
	rosa.path.clear()
	rosa.pos = World.me().pos + Vector3(0.5, 0, 0)
	rosa.activity = {"verb": "sleep", "since": sim.clock.t - 60.0}
	rosa.needs.hunger = 90.0
	var rice: Item = sim.make_item("banana", 100, Sim.in_hands(World.me()))
	player.held_id = rice.id
	var a: Dictionary = Acts.of(World.me(), {"type": "person", "id": rosa.id, "kind": "person", "place": "home", "at": rosa.pos}, rice)
	clear_told()
	player._ask(a.other.verb, a.other.args, a.other.who)
	say(told() == "Rosa is asleep", "someone asleep does not shake their head: %s" % told())
	sim.destroy_item(rice, "test")


func _heard() -> void:
	var s: Screens = main.get("screens")
	var people: TownPeople = (main.get("town") as Town).people
	var far: float = float(Data.dict("body").talk_m)
	var who: Person = sim.living().filter(func(p: Person) -> bool: return p.id != 1 and not p.is_child())[0]
	put(Vector3(0, 0, 1))
	for row: Array in [[far - 0.5, true], [far + 1.0, false]]:
		who.activity = {}
		who.path.clear()
		who.pos = Vector3(float(row[0]), 0, 1)
		who.place = World.me().place
		people.speech.clear()
		people.speech[who.id] = {"text": "Hello", "to": 0, "left": 5.0}
		World.paused = true
		await frames(3)
		World.paused = false
		say(s.speech._bubbles.has(who.id) == row[1], "speech %.1f m away is %s" % [row[0], "heard" if row[1] else "not heard"])
