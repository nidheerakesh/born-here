extends "res://tests/kitchen/mouse.gd"
## Dishes from the real shelf, by mouse. Started by test_mouse.gd. Alone, here with pictures:
##   godot --fixed-fps 60 res://tests/kitchen/mouse_run.tscn -- porridge shots=/folder/


func _ready() -> void:
	var o: PackedStringArray = OS.get_cmdline_user_args()
	for a: String in o:
		if a.begins_with("shots="):
			shots = a.trim_prefix("shots=")
	if shots != "":
		RenderingServer.render_loop_enabled = false
	await call(o[0])
	if k != null:
		print("facts told: ", facts)
	if k != null and k.is_open:
		await key(KEY_Q)
		say(not k.is_open and (main.get("player") as Player).listening, "Q leaves, and the player has the keys again")
	print("DONE")
	get_tree().quit()


func porridge() -> void:
	await lean_in({})
	await shot("porridge_0")
	await pick("pot")
	await walk_to(k.plan.along(k.plan.spout))
	await aim(func() -> Vector3: return k.plan.basin)
	await click()
	say(holds() == "nothing", "the pot stands in the sink")
	await aim(box(k.pointer.handle))
	await click()
	await frames(280)
	await shot("porridge_1")
	await aim(box(k.pointer.handle), 40)
	await click()
	var water: float = inside("pot").water
	say(water > 400.0 and not k.bench.tap_open, "water from the tap: %.0f ml" % water)
	await pick("pot")
	await walk_to(k.plan.along(k.plan.burner) + 0.5)
	await aim(func() -> Vector3: return k.plan.burner + k.plan.right * 0.27 - k.plan.out * 0.24)
	await click()
	say(on_stove() == "pot" and holds() == "nothing", "let go over another burner it goes to the one with the flame: %s" % on_stove())
	await pick("rice")
	await aim(within("pot"))
	await shot("porridge_2")
	await button(MOUSE_BUTTON_LEFT, true)
	for i: int in 400:
		if grams("pot", "rice") > 70.0:
			break
		await frames(1)
	await shot("porridge_3")
	await button(MOUSE_BUTTON_LEFT, false)
	await frames(40)
	var rice: float = grams("pot", "rice")
	say(rice > 60.0 and rice < 110.0 and holds() == "rice", "the button held over the pot pours, and let go it stops: %.0f g" % rice)
	await aim(spot(0.55))
	await click()
	say(holds() == "nothing" and absf(grams("pot", "rice") - rice) < 0.1, "the rice stands on the worktop")
	await aim(box(k.pointer.knobs[0]))
	await click()
	await click()
	say(k.bench.heat() == 2, "the first knob turns the same flame: %d" % k.bench.heat())
	await pick("spoon")
	for round_n: int in 4:
		World.sim.step(7.0)
		for a: int in 24:
			await aim(within("pot", Vector3(cos(a * 0.7), 0, sin(a * 0.7)) * 0.06), 5)
		if round_n == 1:
			await shot("porridge_4")
	await shot("porridge_5")
	var l: Dictionary = inside("pot").items[0]
	say(holds() == "spoon" and l.scr > 0.0 or l.mush > 0.0, "it was stirred")
	var name_in: String = _name("pot")
	say(l.cook > 0.9 and name_in.contains("porridge"), "and is %s, cooked %.2f" % [name_in, l.cook])


func eggs() -> void:
	await lean_in({"egg": 150.0, "onion": 120.0, "tomato": 140.0})
	await shot("eggs_0")
	var eye: Camera3D = k.camera
	var seen: Rect2 = get_viewport().get_visible_rect().grow(-20.0)
	for what: String in ["pot", "pan", "steam", "bowl", "plate", "board"]:
		say(seen.has_point(eye.unproject_position((middle(what).call() as Vector3))), "the first look shows the " + what)
	say(seen.has_point(eye.unproject_position(k.plan.burner)) and seen.has_point(eye.unproject_position(k.plan.burner + k.plan.out * 0.17)), "and the flame")
	await aim(middle("pan"))  # by dragging, as the other way to do it
	await button(MOUSE_BUTTON_LEFT, true)
	await aim(func() -> Vector3: return k.plan.burner)
	await button(MOUSE_BUTTON_LEFT, false)
	await frames(20)
	say(on_stove() == "pan" and holds() == "nothing", "the pan dragged from the shelf to the stove: %s" % on_stove())
	for n: int in 2:
		await pick("egg")
		await aim(within("pan", Vector3(0.05 * (n * 2 - 1), 0, 0)))
		await click()
	say(absf(grams("pan", "egg") - 100.0) < 0.1 and holds() == "nothing", "two eggs in the pan: %.0f g" % grams("pan", "egg"))
	await aim(box(k.pointer.knobs[2]))
	await click()
	await click()
	await shot("eggs_1")
	await pick("plate")
	await aim(spot(0.56))
	await click()
	World.sim.step(7.0)
	await frames(10)
	await aim(piece("pan", 1))
	await shot("eggs_2")
	await click()
	say(k.bench.held.get("is", "") == "pieces", "one egg in the hand")
	await aim(within("plate"))
	await click()
	await frames(30)
	await shot("eggs_3")
	say(absf(grams("plate", "egg") - 50.0) < 0.1 and absf(grams("pan", "egg") - 50.0) < 0.1, "one on the plate, %.0f g, and one in the pan, %.0f g" % [grams("plate", "egg"), grams("pan", "egg")])
	say(_name("plate") == "fried egg", "it is a %s" % _name("plate"))


func onion() -> void:
	await lean_in({"onion": 60.0, "egg": 100.0, "potato": 240.0, "oil": 300.0, "fish": 200.0})
	await shot("onion_0")
	await pick("onion")
	await aim(spot(0.6, 0.1))
	await click()
	await pick("knife")
	await aim(middle("onion"))
	await click()
	say(holds() == "knife" and "No board under it" in facts, "on the bare worktop it does not cut, and a fact says why: %s" % [facts])
	await aim(spot(0.5, -0.2))
	await click()
	await pick("board")
	await aim(spot(0.72, 0.05))
	await click()
	await shot("onion_1")
	await pick("onion")
	await aim(within("board"))
	await click()
	say(absf(grams("board", "onion") - 60.0) < 0.1, "the onion lies on the board: %.0f g" % grams("board", "onion"))
	await frames(30)
	await pick("knife")
	await aim(piece("board"))
	for n: int in 3:
		await click(MOUSE_BUTTON_WHEEL_UP)  # leans closer, knife in hand
	await frames(60)
	await aim(piece("board"))
	await shot("onion_2")
	await click()
	await frames(40)
	say(_sizes("board") == [0.5], "one click halves it: %s" % [_sizes("board")])
	await aim(piece("board"))
	await click(MOUSE_BUTTON_RIGHT)
	await frames(40)
	await shot("onion_3")
	say(_sizes("board") == [0.25, 0.5], "the other button cuts as well, and only the half under the knife: %s" % [_sizes("board")])
	for n: int in 16:
		if _sizes("board") == [0.1]:
			break
		await aim(func() -> Vector3:
			var v: VesselView = k.views[id_of("board")]
			var big: Array = v.food.pieces.filter(func(p: FoodPieces.Piece) -> bool: return p.size > 0.11)
			return v.global_transform * ((big[0] if not big.is_empty() else v.food.pieces[0]) as FoodPieces.Piece).at, 50)
		await click()
		await frames(25)
	await shot("onion_4")
	say(_sizes("board") == [0.1] and absf(grams("board", "onion") - 60.0) < 0.1 and holds() == "knife", "all of it chopped small: %s, %.0f g" % [_sizes("board"), grams("board", "onion")])


## Pouring from vessel to vessel, with the right button and with the wheel.
func pouring() -> void:
	await lean_in({"milk": 900.0})
	await pick("bowl")
	await aim(spot(0.55, 0.08))
	await click()
	await pick("milk")
	await aim(within("bowl"))
	await button(MOUSE_BUTTON_RIGHT, true)
	await frames(70)
	await button(MOUSE_BUTTON_RIGHT, false)
	await frames(30)
	var right: float = inside("bowl").get("milk", 0.0)
	say(right > 40.0 and holds() == "milk", "the right button tips the milk: %.0f ml" % right)
	for n: int in 6:
		await click(MOUSE_BUTTON_WHEEL_UP)
	await frames(30)
	await shot("pouring_1")
	for n: int in 8:
		await click(MOUSE_BUTTON_WHEEL_DOWN)
	await frames(30)
	var wheel: float = inside("bowl").milk
	await frames(60)
	say(wheel > right + 20.0 and is_equal_approx(wheel, inside("bowl").milk), "the wheel tips it too, and back: %.0f ml" % wheel)
	await aim(spot(0.9, 0.1))
	await click()
	say(holds() == "nothing", "the milk is put down")


## The window loses the mouse, the pad says Menu, the game goes to its start screen: nothing is left hanging.
func leaving() -> void:
	await lean_in({})
	await aim(box(k.pointer.knobs[2]))
	await button(MOUSE_BUTTON_LEFT, true)
	k.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await button(MOUSE_BUTTON_LEFT, false)
	say(k.bench.heat() == 0, "the window loses the mouse, and the knob stays as it was")
	await button(MOUSE_BUTTON_LEFT, true)
	await key(KEY_ESCAPE)
	await button(MOUSE_BUTTON_LEFT, false)
	say(not k.is_open and k.bench.heat() == 0, "Esc with the knob in the hand leaves it too")
	var screens: Screens = main.get("screens")
	await frames(30)
	screens.show_kitchen("home/stove")
	await frames(40)
	for code: Key in [KEY_S, KEY_E]:
		await key(code)
	say(k.is_open, "S and E do not leave")
	var menu: InputEventJoypadButton = InputEventJoypadButton.new()
	menu.button_index = JOY_BUTTON_START
	menu.pressed = true
	Input.parse_input_event(menu)
	await frames(5)
	var player: Player = main.get("player")
	say(not (k.is_open and screens.page != null) and not (player.listening and screens.page != null), "Menu on the pad never leaves two of them listening")
	if screens.page != null:
		screens.resume()
	await frames(30)
	screens.show_kitchen("home/stove")
	await frames(40)
	await aim(middle("pan"))
	for on: float in [1.0, 0.0]:
		var pull: InputEventJoypadMotion = InputEventJoypadMotion.new()
		pull.axis = JOY_AXIS_TRIGGER_RIGHT
		pull.axis_value = on
		Input.parse_input_event(pull)
		await frames(5)
	say(holds() == "pan", "the trigger of the pad takes hold as the button does: %s" % holds())
	World.sim.person(1).pos = World.sim.map.fixtures["home/stove"].pos + Vector3(4, 0, 6)
	await frames(60)
	say(not k.is_open and World.sim.carried(1, "hands").size() <= 1, "carried off from the stove, the view closes")
	main.call("put_player", World.sim.map.fixtures["home/stove"].pos + Vector3(0.3, 0, 0.75))
	await frames(30)
	screens.show_kitchen("home/stove")
	await frames(40)
	say(k.is_open, "and opens again back there")
	await pick("steam")
	main.call("to_start")
	await frames(5)
	say(screens.page is StartPage and screens.kitchen == null, "from the stove to the start screen")


func _sizes(kind: String) -> Array:
	var out: Array = []
	for l: Dictionary in inside(kind).items:
		if l.size not in out:
			out.append(l.size)
	out.sort()
	return out


## What the cooking rules call it. Of two plates it is the one with something on it.
func _name(kind: String) -> String:
	return String(((World.sim.system(&"cooking") as Object).call("facts", World.sim, World.sim.item(id_of(kind))) as Dictionary).get("name", "")).to_lower()
