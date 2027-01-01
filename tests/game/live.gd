extends Node
## Opens the real game without a window and plays it by its keys. test_game.gd starts this and reads the lines.
## Prints "ok <what>" or "FAIL <what>", and "DONE" at the end.

var main: Node3D
var player: Player
var sim: Sim
var _longest: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_all()


func say(ok: bool, what: String) -> void:
	print(("ok " if ok else "FAIL ") + what)


## Starts the game, with a life in it or at the start screen.
func boot(life: bool = true) -> void:
	await get_tree().process_frame
	main = (load("res://game/main.tscn") as PackedScene).instantiate()
	_lives().folder = "user://test_lives_%d" % OS.get_process_id()
	_sweep()
	get_tree().root.add_child(main)
	var longest: int = 0
	while not main.get("built"):
		var from: int = Time.get_ticks_msec()
		await get_tree().process_frame
		longest = maxi(longest, Time.get_ticks_msec() - from)
	await frames(3)
	_longest = longest
	if life:
		main.call("new_life", "Ada", "f", {}, 1)
		_know()


func finish() -> void:
	_sweep()
	DirAccess.remove_absolute(_lives().folder)
	print("DONE")
	get_tree().quit()


func _lives() -> Lives:
	return main.get("lives")


func _sweep() -> void:
	for f: String in DirAccess.get_files_at(_lives().folder) if DirAccess.dir_exists_absolute(_lives().folder) else PackedStringArray():
		DirAccess.remove_absolute(_lives().folder + "/" + f)


func put(at: Vector3) -> void:
	World.me().path.clear()
	World.me().activity = {}
	World.me().pos = at
	World.me().place = sim.map.place_at(at)
	player.stand_where_i_am()


func _all() -> void:
	await boot(false)
	say(_longest < 1500, "the town goes up in steps; the longest took %d ms" % _longest)
	await _screens()
	main.call("new_life", "Ada", "f", {}, 1)
	_know()
	await _morning()
	await _items()
	await _walk_to_market()
	await _onion()
	await _cook()
	await _keys()
	await _pause()
	await _camera()
	await _keep()
	await _collapse()
	await _cost()
	finish()


func _know() -> void:
	player = main.get("player")
	sim = World.sim


func frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame
		await get_tree().process_frame


func press(action: String) -> void:
	var e: InputEventAction = InputEventAction.new()
	e.action = action
	e.pressed = true
	Input.parse_input_event(e)
	await frames(2)
	e = e.duplicate()
	e.pressed = false
	Input.parse_input_event(e)
	await frames(2)


func type(key: Key) -> void:
	var e: InputEventKey = InputEventKey.new()
	e.physical_keycode = key
	e.keycode = key
	e.pressed = true
	Input.parse_input_event(e)
	await frames(2)
	e = e.duplicate()
	e.pressed = false
	Input.parse_input_event(e)
	await frames(2)


func told() -> String:
	var h: Hud = (main.get("screens") as Screens).hud
	return h._told_text.text if h._told.visible else ""


func clear_told() -> void:
	(main.get("screens") as Screens).hud._told.visible = false


# --- The parts ---

func _screens() -> void:
	var s: Screens = main.get("screens")
	say(s.page is StartPage, "the game begins at the start screen")
	s.show_settings(s.show_start)
	await frames(2)
	say(s.page is SettingsPage, "settings open")
	for l: String in ["low", "medium", "high"]:
		Settings.values.level = l
		main.call("change_level")
		await frames(2)
		var want: Dictionary = Data.dict("play").levels[l]
		var light: TownLight = (main.get("town") as Town).light
		say(light.sun.directional_shadow_max_distance == float(want.shadow_m) and light.env.ssao_enabled == bool(want.ssao) and is_equal_approx(get_viewport().scaling_3d_scale, float(want.scale)), "the level %s is what is drawn: %.0f m of shadow, %.2f of the size" % [l, light.sun.directional_shadow_max_distance, get_viewport().scaling_3d_scale])
	Settings.values.level = "low"
	main.call("change_level")
	s.show_make()
	await frames(2)
	var m: MakePage = s.page
	for k: String in m.picks.keys():
		m._step(k, 1)
	m._step("sex", 1)
	await frames(2)
	m._begin()
	say(m._no.visible and m._no.text == Words.MAKE.no_name, "an empty name is refused with the reason")


func _morning() -> void:
	say(World.me().name == "Ada" and World.me().activity.get("verb", "") == "sleep", "the first morning begins in bed")
	say(World.me().place == "home" and sim.near(World.me(), sim.map.fixtures["home/bed_2"].pos, 2.0), "the bed is at home")
	var rosa: Person = sim.living().filter(func(p: Person) -> bool: return p.name == "Rosa")[0]
	say(rosa.place == "home", "Rosa is at home")
	Input.action_press("forward")
	await frames(4)
	say(told() == Words.NOTHING.asleep, "walking while asleep says so")
	Input.action_release("forward")
	await press("act")
	say(World.me().is_awake(), "E gets up")


func _items() -> void:
	var town: Town = main.get("town")
	var made: Array[Item] = []
	var kinds: Array = Data.dict("items").keys()
	var n: int = 0
	for k: String in kinds:
		if not Data.dict("items")[k] is Dictionary or not (Data.dict("items")[k] as Dictionary).has("name") or k in TownThings.BUILT_IN:
			continue
		var at: Vector3 = Vector3(-37 + (n % 8) * 0.3, 0, -12.5 + (n / 8) * 0.2)
		made.append(sim.make_item(k, float(Data.dict("items")[k].get("portion", 1.0)), Sim.at_place("home", at)))
		n += 1
	town.things.sync()
	var missing: Array[String] = []
	for i: Item in made:
		var v: ThingView = town.things.views.get(i.id)
		if v == null or not v.is_visible_in_tree() or v.size().length() < 0.005:
			missing.append(i.kind)
	say(missing.is_empty() and n > 20, "each of %d kinds of thing can be seen; not seen: %s" % [n, missing])
	var unseen: Array[String] = []
	for i: Item in sim.items.values():
		var on_show: bool = i.where.in == "place" or (i.where.in == "item" and sim.item_place(i) != "" and not _in_bag(i))
		if on_show != town.things.views.has(i.id) and i.kind not in TownThings.BUILT_IN:
			unseen.append("%s in %s" % [i.kind, i.where])
	say(unseen.is_empty(), "all %d things of the town are shown where they are; wrong: %s" % [sim.items.size(), unseen.slice(0, 5)])
	for i: Item in made:
		sim.destroy_item(i, "test")
	town.things.sync()
	await frames(2)
	say(made.all(func(i: Item) -> bool: return not town.things.views.has(i.id)), "things that go are no longer seen")


func _in_bag(i: Item) -> bool:
	while i != null and i.where.in == "item":
		i = sim.item(i.where.id)
	return i != null and i.where.in == "person"


func _walk_to_market() -> void:
	main.call("pass_until", 9.5)
	player.stand_where_i_am()
	await frames(5)
	var way: Array[Vector3] = sim.map.route(World.me().pos, Vector3(7, 0, 16.4))
	var w: Walker = Walker.new()
	main.add_child(w)
	w.walk(player, way, false, true)
	var worst: float = 0.0
	var n: int = 0
	while w._on and n < 60 * 120:
		n += 1
		await get_tree().physics_frame
		worst = maxf(worst, Vector2(World.me().pos.x - player.global_position.x, World.me().pos.z - player.global_position.z).length())
	say(w.stuck_at == Vector3.INF and World.me().place == "market", "runs from home to the market by keys; stuck at %s, now at %s in %s after %.0f s" % [w.stuck_at, player.global_position, World.me().place, n / 60.0])
	say(worst < 1.6, "the body on the screen stays near the true place: %.2f m at most" % worst)
	await frames(60)
	var off: float = Vector2(World.me().pos.x - player.global_position.x, World.me().pos.z - player.global_position.z).length()
	say(off < 0.1, "both stand at the same spot after stopping: %.2f m" % off)


## Turns to a thing and looks at it until it is what is in front.
func aim(id: int) -> bool:
	var v: ThingView = (main.get("town") as Town).things.views.get(id)
	if v == null:
		return false
	for n: int in 12:
		var eye: Vector3 = player.camera.eye.global_position
		var to: Vector3 = v.middle() - eye
		player.camera.yaw = atan2(-to.x, -to.z)
		player.camera.pitch = clampf(asin(to.normalized().y), -1.2, 1.0)
		await frames(3)
	player.look()
	return player.target.get("type", "") == "item" and int(player.target.id) == id


func _onion() -> void:
	var onion: Item = null
	for i: Item in sim.items.values():
		if i.kind == "onion" and i.owner == "shop:market":
			onion = i
	if onion == null:
		say(false, "the market has an onion")
		return
	World.me().pos = sim.map.standing(sim.item_pos(onion) + Vector3(0, 0, -1.1))
	World.me().path.clear()
	player.stand_where_i_am()
	var coins: int = World.me().money
	var stock: float = _onions()
	say(await aim(onion.id), "the onions can be pointed at; in front: %s" % [player.target])
	say(String(player.acts.get("act", {}).get("text", "")).ends_with("buy"), "the prompt is the price and the act: %s" % player.acts.get("act", {}).get("text", ""))
	await press("act")
	var mine: Array = sim.carried(1).filter(func(i: Item) -> bool: return i.kind == "onion")
	say(mine.size() == 1 and World.me().money < coins and _onions() < stock, "an onion is bought with E: %d coins left, %s, stock %.0f of %.0f. %s" % [World.me().money, mine.map(func(i: Item) -> float: return i.amount), _onions(), stock, told()])
	if mine.is_empty():
		return
	# home, on the shelf and off it again
	World.ask(&"move_to", {"place": "home"})
	for n: int in 3000:
		if World.me().path.is_empty():
			break
		sim.step(0.1)
	var shelf: Item = sim.lying_in("home").filter(func(i: Item) -> bool: return i.kind == "shelf")[0]
	World.ask(&"move_to", {"pos": sim.map.standing(shelf.where.pos)})
	for n: int in 200:
		if World.me().path.is_empty():
			break
		sim.step(0.1)
	player.stand_where_i_am()
	var o: Item = sim.carried(1).filter(func(i: Item) -> bool: return i.kind == "onion")[0]
	player.held_id = o.id
	var act: Dictionary = Acts.of(World.me(), {"type": "item", "id": shelf.id, "kind": "shelf", "place": "home", "at": shelf.where.pos}, o)
	say(act.act.verb == &"put", "the shelf takes what is in the hand: %s" % act.act.text)
	player._ask(act.act.verb, act.act.args, "")
	await frames(20)
	var on: Array = sim.contents(shelf.id).filter(func(i: Item) -> bool: return i.kind == "onion")
	say(not on.is_empty() and (main.get("town") as Town).things.views.has(on[0].id), "the onion lies on the shelf and is seen there. %s" % told())
	if on.is_empty():
		return
	player.held_id = 0
	act = Acts.of(World.me(), {"type": "item", "id": on[0].id, "kind": "onion", "place": "home", "at": shelf.where.pos}, null)
	player._ask(act.act.verb, act.act.args, "")
	say(sim.carried(1).any(func(i: Item) -> bool: return i.kind == "onion"), "and it comes off again. %s" % told())


func _onions() -> float:
	var sum: float = 0.0
	for i: Item in sim.items.values():
		if i.kind == "onion" and i.owner == "shop:market":
			sum += i.amount
	return sum


## Water and rice in a pot on the stove, by the same acts the prompts name.
func _cook() -> void:
	if ResourceLoader.exists(Acts.KITCHEN):
		await _stand_at("home/stove")
		player.wants_kitchen.emit("home/stove")
		var k: Node = (main.get("screens") as Screens).kitchen
		say(k != null and k.get("is_open") == true, "the stove opens the kitchen")
		k.call("close")
		await frames(5)
		say(k.get("is_open") == false and player.listening, "and it gives the keys back")
		OS.delay_msec(450)  # one press of Esc counts once
		return
	for i: Item in sim.carried(1):
		sim.move_item(i, Sim.at_place("home", World.me().pos))
	var me: Person = World.me()
	var pot: Item = sim.make_item("pot", 1, Sim.in_hands(me))
	var rice: Item = sim.make_item("rice", 100, Sim.in_bag(me))
	await _stand_at("home/tap")
	await _do(_fix("home/tap", "tap"), pot, "fill")  # without the key held there is no amount, so a cup
	say(ThingFacts.water_in(pot) > 100.0, "the pot has water in it: %.0f ml" % ThingFacts.water_in(pot))
	await _do({"type": "item", "id": pot.id, "kind": "pot", "place": "home", "at": me.pos}, rice, "add")
	await _stand_at("home/stove")
	await _do(_fix("home/stove", "stove"), pot, "put on")
	await _do(_fix("home/stove", "stove"), null, "light")
	await _do(_fix("home/stove", "stove"), null, "turn up")
	await frames(20)
	var town: Town = main.get("town")
	say(town.things.views[pot.id].position.y > 0.8, "the pot stands on the burner")
	say(town.buildings.home.find_children("stove_flame_*", "MeshInstance3D", true, false).any(func(f: Node) -> bool: return (f as Node3D).visible), "the flame is lit")
	sim.step(30.0)
	var f: Dictionary = ThingFacts.food(pot)
	say(not f.is_empty() and float(f.temp_c) > 70.0, "after half an hour it is hot food: %s" % f.get("name", ""))
	await _do(_fix("home/stove", "stove"), null, "turn down", "other")
	await _do(_fix("home/stove", "stove"), null, "turn off", "other")
	var bowl: Item = sim.make_item("bowl", 1, Sim.in_hands(me))
	World.ask(&"take", {"item": pot.id})
	player.held_id = pot.id
	await _do({"type": "item", "id": bowl.id, "kind": "bowl", "place": "home", "at": me.pos}, pot, "pour")
	say(not ThingFacts.food(bowl).is_empty(), "it is served in a bowl: %s" % Words.thing(bowl))
	World.ask(&"put", {"item": pot.id, "pos": me.pos})
	var rosa: Person = sim.people.values().filter(func(p: Person) -> bool: return p.name == "Rosa")[0]
	rosa.activity = {}
	rosa.path.clear()
	rosa.place = me.place
	rosa.pos = me.pos + Vector3(0.6, 0, 0.3)
	var a: Dictionary = Acts.of(me, {"type": "person", "id": rosa.id, "kind": "person", "place": "home", "at": rosa.pos}, bowl)
	say(a.act.text.begins_with("Rosa: give") and a.other.text.begins_with("Rosa: "), "prompts for a person name the thing in the hand: %s / %s" % [a.act.text, a.other.text])
	var r: Dictionary = World.ask(a.act.verb, a.act.args)
	say(r.ok, "Rosa takes the bowl. %s" % r.why)


func _stand_at(f: String) -> void:
	World.me().path.clear()
	World.me().activity = {}
	World.me().pos = sim.map.standing(sim.map.fixtures[f].pos)
	World.me().place = sim.map.fixtures[f].place
	player.stand_where_i_am()
	await frames(2)


func _fix(id: String, kind: String) -> Dictionary:
	return {"type": "fixture", "id": id, "kind": kind, "place": "home", "at": sim.map.fixtures[id].pos}


func _do(target: Dictionary, held: Item, word: String, key: String = "act") -> void:
	var a: Dictionary = Acts.of(World.me(), target, held).get(key, {})
	var r: Dictionary = World.ask(a.get("verb", &"none"), a.get("args", {}))
	say(word in String(a.get("text", "")) and r.ok, "\"%s\" works. %s" % [a.get("text", "nothing"), r.why])
	await frames(1)


## Every key does something, or says a word of reason.
func _keys() -> void:
	for i: Item in sim.carried(1):
		sim.destroy_item(i, "test")
	World.me().path.clear()
	World.me().pos = Vector3(-24, 0, -24)  # a field with nothing in reach
	World.me().place = "street"
	player.stand_where_i_am()
	player.camera.pitch = 0.3
	await frames(10)
	say(player.target.is_empty(), "nothing is in reach out in the grass: %s" % [player.target])
	for a: String in ["act", "other", "down", "next", "before"]:
		clear_told()
		await press(a)
		say(told() != "", "%s with nothing there says why: %s" % [a, told()])
	clear_told()
	await type(KEY_4)
	say(told() == Words.NOTHING.slot, "a number with nothing there says why")
	await press("talk")
	var s: Screens = main.get("screens")
	say(s.page is TalkLine and not player.listening, "T opens a line to type in")
	(s.page as TalkLine)._say("Good morning")
	await frames(3)
	say(s.page == null and (main.get("town") as Town).people.speech.get(1, {}).get("text", "") == "Good morning", "what is typed is said")
	await press("frames")
	say(s._frames.visible, "F3 shows the frame rate")
	await press("frames")


func _pause() -> void:
	await press("pause")
	var s: Screens = main.get("screens")
	say(s.page is PausePage and World.paused, "Esc pauses")
	var t: float = sim.clock.t
	var at: Vector3 = player.global_position
	Input.action_press("forward")
	await frames(60)
	Input.action_release("forward")
	say(sim.clock.t == t and player.global_position == at, "time and body stand still while paused")
	await press("pause")
	await frames(30)
	say(s.page == null and sim.clock.t > t, "and go on after")


func _camera() -> void:
	var bad: Array[String] = []
	var tried: int = 0
	for spot: Vector3 in [Vector3(-36, 0, -10), Vector3(-39.5, 0, -16.6), Vector3(-32, 0, -16), Vector3(-36, 0, -8.2), Vector3(-19, 0, -15.8), Vector3(26, 0, -10), Vector3(14, 0, 16.4), Vector3(36, 0, 10)]:
		World.me().path.clear()
		World.me().pos = sim.map.standing(spot)
		World.me().place = sim.map.place_at(World.me().pos)
		player.stand_where_i_am()
		for turn: int in 8:
			player.camera.yaw = turn * TAU / 8.0
			player.camera.pitch = -0.5 if turn % 2 == 0 else 0.35
			await frames(4)
			tried += 1
			if not player.camera.is_free():
				bad.append("%s turn %d" % [spot, turn])
	say(bad.is_empty(), "the eye is never in a wall in %d views; in one at %s" % [tried, bad])


func _keep() -> void:
	main.call("keep")
	var money: int = World.me().money
	var hour: float = sim.clock.t
	var pos: Vector3 = World.me().pos
	main.call("to_start")
	await frames(3)
	var ok: bool = main.call("go_on", main.get("life"))
	_know()
	say(ok and World.me().money == money and absf(sim.clock.t - hour) < 1.0 and World.me().pos.distance_to(pos) < 1.0 and World.me().name == "Ada", "a kept life goes on where it was")
	await frames(3)


func _collapse() -> void:
	var me: Person = World.me()
	me.needs.hunger = 0.0
	for n: int in 6 * 24 * 12:  # days without a sip, quickly
		if me.activity.get("verb", "") == "nursed":
			break
		me.needs.thirst = 0.0
		sim.step(10.0)
	var seen: bool = false
	var bill: bool = false
	for n: int in 60 * 90:
		await get_tree().physics_frame
		seen = seen or me.activity.get("verb", "") == "nursed"
		bill = bill or (main.get("screens") as Screens)._bill != null
		if seen and me.is_awake():
			break
	say(seen and me.is_awake() and me.place == "clinic", "who collapses wakes at the clinic: %s %s" % [me.place, me.activity])
	say(bill, "the bill is shown as a fact")
	say(World.speed == 1.0, "and time is at its own pace again")


## Not a judgement of the graphics: only what our own code takes on one core.
func _cost() -> void:
	main.call("pass_until", 12.0)
	await frames(30)
	var town: Town = main.get("town")
	print("cost: %.2f ms of code for a frame at noon" % await _frame_ms())
	for part: Node in [town.people, town.things, town.fixtures, town.doors, town.light, player, main.get("screens"), World]:
		part.process_mode = Node.PROCESS_MODE_DISABLED
		print("cost: %.2f ms without %s and those before it" % [await _frame_ms(), part.name])


## Without a screen nothing waits for the next picture, so the time that passes is the work done.
func _frame_ms() -> float:
	var from: int = Time.get_ticks_usec()
	for n: int in 180:
		await get_tree().process_frame
	return (Time.get_ticks_usec() - from) / 180000.0
