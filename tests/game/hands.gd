extends "res://tests/game/live.gd"
## What the two action keys do, played by key: water, food, stove, stall and small things.


func _all() -> void:
	await boot()
	World.ask(&"sleep", {"wake": true})
	await frames(2)
	await _water()
	_mouths()
	await _stove()
	_stall()
	await _small_things()
	await _only_what_is_looked_at()
	await _kitchen()
	await _esc()
	await _table_of_keys()
	finish()


func _spot(id: String) -> Vector3:
	return (main.get("town") as Town).fixtures.spots.filter(func(s: Dictionary) -> bool: return s.id == id)[0].at


func _aim_at(at: Vector3) -> void:
	for n: int in 12:
		var to: Vector3 = at - player.camera.eye.global_position
		player.camera.yaw = atan2(-to.x, -to.z)
		player.camera.pitch = clampf(asin(to.normalized().y), -1.36, 0.87)
		await frames(2)
	player.look()


func _text(key: String) -> String:
	return player.acts.get(key, {}).get("text", "")


func _hold(action: String, on: bool) -> void:
	var e: InputEventAction = InputEventAction.new()
	e.action = action
	e.pressed = on
	Input.parse_input_event(e)


func _water() -> void:
	var pot: Item = sim.make_item("pot", 1, Sim.in_hands(World.me()))
	player.held_id = pot.id
	await _stand_at("home/tap")
	await _aim_at(_spot("home/tap"))
	say(_text("act") == "Tap: fill pot", "the tap fills what is in the hand: %s" % _text("act"))
	_hold("act", true)
	await frames(60)
	var one: float = ThingFacts.water_in(pot)
	say(one > 100.0 and _text("act") == "Tap: fill pot, %d ml" % roundi(one), "water runs while the key is held, and how much is shown: %.0f ml, %s" % [one, _text("act")])
	await frames(60)
	var two: float = ThingFacts.water_in(pot)
	say(two > one * 1.7, "and goes on rising: %.0f ml" % two)
	_hold("act", false)
	await frames(4)
	two = ThingFacts.water_in(pot)
	await frames(60)
	say(ThingFacts.water_in(pot) == two, "it stops when the key is let go")
	clear_told()
	_hold("act", true)
	await frames(60 * 40)
	_hold("act", false)
	say(KitchenRules.room(pot.state.vessel) < 1.0 and not player.filling(), "held on, the pot is full: %.0f ml" % ThingFacts.water_in(pot))
	pot.state.vessel.water = 500.0


func _mouths() -> void:
	for k: String in ["onion", "tomato", "potato", "milk", "rice"]:
		var i: Item = sim.make_item(k, 200, Sim.in_bag(World.me()))
		var want: String = "drink" if k == "milk" else "eat"
		say(ThingFacts.mouth_verb(i) == want, "%s: %s" % [k, ThingFacts.mouth_verb(i)])
		sim.destroy_item(i, "test")


func _stove() -> void:
	# At home the stove opens the kitchen; the keys alone do the work at any other one.
	var stove: String = "house_1/stove"
	# The pot fills both hands, so what is taken next goes in the bag, and is then the picked thing.
	var pot: Item = sim.carried(1, "hands")[0]
	var shelf: Item = sim.lying_in("home").filter(func(i: Item) -> bool: return i.kind == "shelf")[0]
	var rice: Item = sim.contents(shelf.id).filter(func(i: Item) -> bool: return i.kind == "rice")[0]
	put(sim.map.standing(shelf.where.pos))
	await frames(2)
	say(await aim(rice.id), "the rice can be pointed at: %s" % [player.target])
	await press("act")
	say(player.held() != null and player.held().kind == "rice", "what was taken last is the picked thing. %s" % told())
	await _stand_at(stove)
	await _aim_at(_spot(stove))
	say(_text("act") == "Stove: put on water", "the pot in the hands still goes on the stove: %s" % _text("act"))
	await press("act")
	say(sim.fixture_state.get(stove, {}).get("vessel", 0) == pot.id and player.held() != null and player.held().kind == "rice", "and the rice stays picked")
	await aim(pot.id)
	say(_text("act").begins_with("Pot: add rice"), "so the rice goes in with the same key: %s" % _text("act"))
	await press("act")
	say(not ThingFacts.lots(pot).is_empty(), "and it is in")
	var heats: Array[int] = []
	var seen: Array[String] = []
	for key: String in ["act", "act", "act", "act", "other", "other", "other"]:
		await _aim_at(_spot(stove))
		await press(key)
		seen.append("%s %s" % [player.target.get("id", ""), player.acts])
		heats.append(int(sim.fixture_state[stove].heat))
	say(heats == [1, 2, 3, 3, 2, 1, 0], "E turns the flame up and F turns it down: %s %s" % [heats, seen[0]])
	for i: Item in sim.carried(1):
		sim.destroy_item(i, "test")


func _stall() -> void:
	main.call("pass_until", 9.5)
	put(sim.map.standing(sim.map.fixtures["market/stall_2"].pos + Vector3(0, 0, -1.2)))
	var t: Dictionary = {"type": "fixture", "id": "market/stall_2", "kind": "stall", "place": "market", "at": sim.map.fixtures["market/stall_2"].pos}
	var free: Dictionary = Acts.of(World.me(), t, null)
	say("work" in String(free.act.text), "the stall has work: %s" % free.act.text)
	for k: String in ["bowl", "onion", "fish"]:
		var i: Item = sim.make_item(k, 100 if k != "bowl" else 1, Sim.in_bag(World.me()))
		var texts: Array = Acts.of(World.me(), t, i).values().map(func(a: Dictionary) -> String: return a.text)
		say(texts.any(func(x: String) -> bool: return "work" in x), "and still has with a %s in the hand: %s" % [k, texts])
		sim.destroy_item(i, "test")


func _small_things() -> void:
	var at: Vector3 = Vector3(-36, 0, -12)
	put(sim.map.standing(at))
	var far: float = float(Data.dict("body").reach_m) + 0.8
	var spoon: Item = null
	for n: int in 16:
		var p: Vector3 = World.me().pos + Vector3.BACK.rotated(Vector3.UP, n * TAU / 16.0) * far
		if sim.map.place_at(p) == "home" and sim.map.can_stand(p) and sim.map.can_stand(World.me().pos.lerp(p, 0.5)):
			spoon = sim.make_item("spoon", 1, Sim.at_place("home", p))
			break
	(main.get("town") as Town).things.sync()
	await frames(3)
	say(await aim(spoon.id), "a spoon %.1f m away is seen when looked at: %s" % [far, player.target])
	say(player.acts.is_empty(), "nothing is offered that the hand cannot reach: %s" % [player.acts])
	await frames(10)
	say((main.get("screens") as Screens).hud._who.text == "Spoon", "its name is shown: %s" % (main.get("screens") as Screens).hud._who.text)
	var v: ThingView = (main.get("town") as Town).things.views[spoon.id]
	say(v.is_marked(), "and it has an outline")
	clear_told()
	await press("act")
	say(told() == Words.NO.too_far, "E says that it is too far: %s" % told())
	player.camera.yaw += PI
	await frames(10)
	say(not v.is_marked(), "the outline goes when the eye does")
	sim.destroy_item(spoon, "test")


func _only_what_is_looked_at() -> void:
	await _stand_at("home/stove")
	var wrong: Array = []
	for n: int in 16:
		player.camera.yaw = n * TAU / 16.0
		player.camera.pitch = 0.5 if n % 2 == 0 else -0.3
		await frames(8)
		player.look()
		var t: Dictionary = player.target
		if t.is_empty():
			continue
		var eye: Vector3 = player.camera.eye.global_position
		var to: Vector3 = t.at - eye
		var off: float = (to - player.camera.ahead() * to.dot(player.camera.ahead())).length()
		if off > 0.9 or to.dot(player.camera.ahead()) < 0.0:
			wrong.append("%s %.1f m beside" % [t.id, off])
	say(wrong.is_empty(), "nothing is offered that the eye does not point at: %s" % [wrong])


## A kitchen that only keeps what it was given.
class EmptyKitchen:
	extends Node
	signal closed()
	signal told(text: String)
	var skin: Color
	var cloth: Color
	var at: String = ""

	func open(fixture: String) -> bool:
		at = fixture
		return true


func _kitchen() -> void:
	var s: Screens = main.get("screens")
	var town: Town = main.get("town")
	var k: EmptyKitchen = EmptyKitchen.new()
	await _stand_at("home/stove")
	var pot: Item = sim.make_item("pot", 1, Sim.at_place("home", World.me().pos))
	town.things.sync()
	s.take_kitchen(k)
	player.wants_kitchen.emit("home/stove")
	var mine: Dictionary = player.view().hand_colours()
	say(k.at == "home/stove" and k.skin == mine.skin and k.cloth == mine.cloth and k.skin != Color(), "the kitchen opens with the skin and sleeves of the player: %s %s" % [k.skin, k.cloth])
	town.things.hide_at("home")
	await frames(40)
	say(not player.view().visible and not town.things.views[pot.id].visible, "the body and the pots of the town stay out of sight meanwhile")
	k.told.emit("Too hot")
	await frames(2)
	say(told() == "Too hot" and s.hud.is_visible_in_tree() and not s.hud._clock.is_visible_in_tree(), "only plain facts are on the screen")
	await type(KEY_ESCAPE)
	say(not World.paused and s.page == null, "Esc belongs to the kitchen")
	k.closed.emit()
	await frames(20)
	say(player.view().visible and town.things.views[pot.id].visible and player.listening and s.hud._clock.is_visible_in_tree(), "and all is back when it closes")
	sim.destroy_item(pot, "test")
	k.queue_free()
	s.kitchen = null
	OS.delay_msec(450)  # one press of Esc counts once


func _esc() -> void:
	var s: Screens = main.get("screens")
	await press("talk")
	await frames(3)
	say(s.page is TalkLine and (s.page as TalkLine).line.has_focus(), "the talk line has the keys")
	await type(KEY_ESCAPE)
	say(s.page == null and not World.paused and player.listening, "one Esc closes it: %s" % s.page)
	main.call("to_start")
	s.show_make()
	await frames(3)
	say((s.page as MakePage).name_line.has_focus(), "the name field has the keys")
	await type(KEY_ESCAPE)
	say(s.page is StartPage, "one Esc goes back: %s" % s.page)


func _table_of_keys() -> void:
	var s: Screens = main.get("screens")
	s.show_make()
	await frames(3)
	var all: Array = s.page.find_children("*", "Label", true, false).map(func(l: Node) -> String: return (l as Label).text)
	var missing: Array = Controls.rows().filter(func(r: Array) -> bool: return r[0] not in all or r[1] not in all)
	say(missing.is_empty(), "each key is named where a life is made; missing: %s" % [missing])
	var tall: Array = s.page.find_children("*", "PanelContainer", true, false).map(func(c: Node) -> float: return (c as Control).size.y)
	say(tall.all(func(y: float) -> bool: return y <= 1040.0), "and all of it fits on a screen of 1080 lines: %s" % [tall])
