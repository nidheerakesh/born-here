extends Node
## The real game, played by mouse and keys only, as a person would who keeps the eye on where the hand goes.
## mouse_run.gd says what is done with it.

var main: Node3D
var k: Kitchen
var facts: Array[String] = []
## Where pictures go, when there is a screen and shots=<folder> was given.
var shots: String = ""
var _at: Vector2 = Vector2(480, 270)


func say(ok: bool, what: String) -> void:
	print(("ok " if ok else "FAIL ") + what)


func frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


## A new life, awake in front of the stove, with these things in the bag. Then E.
func lean_in(bag: Dictionary) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_window().size = Vector2i(960, 540)
	main = (load("res://game/main.tscn") as PackedScene).instantiate()
	get_tree().root.add_child.call_deferred(main)
	await frames(2)
	main.get("lives").folder = "user://mouse"
	while not main.get("built"):
		await frames(1)
	main.call("new_life", "Ada", "f", {"tone": 0.45, "hair": "bob", "outfit": 0}, 1)
	World.ask(&"sleep", {"wake": true})
	(main.get("screens") as Screens).clear_dark()
	for kind: String in bag:
		World.sim.make_item(kind, bag[kind], Sim.in_bag(World.me()), World.me().key())
	await frames(5)
	var stove: Vector3 = World.sim.map.fixtures["home/stove"].pos
	main.call("put_player", stove + Vector3(0.3, 0, 0.75))
	var player: Player = main.get("player")
	for pitch: float in [-0.45, -0.55, -0.65, -0.75, -0.35]:
		player.face(stove, pitch)
		await frames(3)
		player.look()
		if str(player.target.get("kind")) == "stove":
			break
	await key(KEY_E)
	k = (main.get("screens") as Screens).kitchen
	say(k != null and k.is_open, "E at the stove leans in")
	k.told.connect(func(t: String) -> void: facts.append(t))
	await frames(60)


# --- Mouse and keys ---

func key(code: Key, down: bool = true, up: bool = true) -> void:
	for on: bool in [true, false]:
		if on and down or not on and up:
			var e: InputEventKey = InputEventKey.new()
			e.keycode = code
			e.physical_keycode = code
			e.pressed = on
			Input.parse_input_event(e)
			await frames(2)


func button(b: MouseButton, on: bool) -> void:
	var e: InputEventMouseButton = InputEventMouseButton.new()
	e.button_index = b
	e.pressed = on
	e.position = _at
	e.global_position = _at
	Input.parse_input_event(e)
	await frames(3)


func click(b: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	await button(b, true)
	await button(b, false)
	await frames(12)


func move(by: Vector2) -> void:  # in shares of the screen
	var size: Vector2 = get_window().size
	var e: InputEventMouseMotion = InputEventMouseMotion.new()
	e.relative = by * size
	_at = (_at + e.relative).clamp(Vector2.ZERO, size)
	e.position = _at
	e.global_position = _at
	Input.parse_input_event(e)
	await frames(1)


## Moves towards a spot in the kitchen and keeps correcting, as the view swings with the hand.
func aim(where: Callable, n: int = 110) -> void:
	for i: int in n:
		var goal: Vector2 = k.camera.unproject_position(where.call()) / get_viewport().get_visible_rect().size
		await move((goal.clamp(Vector2(0.01, 0.01), Vector2(0.99, 0.99)) - k.input.at).limit_length(0.05) * 0.5)
	await frames(2)


## Walks with A or D until a spot is straight ahead.
func walk_to(along: float) -> void:
	var code: Key = KEY_D if along > k._want_along else KEY_A
	var from: float = signf(along - k._want_along)
	await key(code, true, false)
	for i: int in 400:
		if signf(along - k._want_along) != from:
			break
		await frames(1)
	await key(code, false, true)
	await frames(70)


# --- Where things are ---

## Of two of a kind, the one that was already taken from the shelf.
func id_of(kind: String) -> int:
	var found: int = 0
	for id: int in k.bench.spots:
		var i: Item = World.sim.item(id)
		if i.kind == kind and (found == 0 or i.where.in == "place"):
			found = id
	return found


func middle(kind: String) -> Callable:
	return func() -> Vector3:
		var id: int = id_of(kind)
		if k.views.has(id):
			var v: VesselView = k.views[id]
			return v.global_position + Vector3.UP * (0.02 if v.global_position.y < 1.2 else v.food.shape.height * 0.5)
		return (k.pointer.boxes[id] as AABB).get_center() if k.pointer.boxes.has(id) else k.hand_at


func within(kind: String, off: Vector3 = Vector3.ZERO) -> Callable:
	return func() -> Vector3: return (k.views[id_of(kind)] as Node3D).global_position + Vector3.UP * 0.02 + off


func piece(kind: String, n: int = 0) -> Callable:
	return func() -> Vector3:
		var v: VesselView = k.views[id_of(kind)]
		if v.food.pieces.is_empty():
			return v.global_position
		return v.global_transform * v.food.pieces[mini(n, v.food.pieces.size() - 1)].at


func box(what: AABB) -> Callable:
	return func() -> Vector3: return what.get_center()


func spot(along: float, towards: float = 0.0) -> Callable:
	return func() -> Vector3: return k.plan.spot(along, towards)


func inside(kind: String) -> Dictionary:
	var v: Dictionary = World.sim.item(id_of(kind)).state.get("vessel", {})
	return v if not v.is_empty() else {"items": [], "water": 0.0}


func grams(kind: String, food: String) -> float:
	var v: Dictionary = inside(kind)
	return KitchenRules.grams(v, food) if not v.items.is_empty() else 0.0


func holds() -> String:
	return String(k.bench.held.get("kind", "nothing"))


func on_stove() -> String:
	var id: int = k.bench.on_stove()
	return World.sim.item(id).kind if id != 0 else "nothing"


## Takes something with a plain click and sees that it stays in the hand.
func pick(kind: String) -> void:
	await aim(middle(kind))
	await click()
	say(holds() == kind, "a click takes the %s, and it stays in the hand: %s, over %s" % [kind, holds(), k.target.on])


func shot(name_in: String) -> void:
	if shots == "" or DisplayServer.get_name() == "headless":
		return
	RenderingServer.render_loop_enabled = true
	await frames(4)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(shots + name_in + ".png")
	RenderingServer.render_loop_enabled = false  # nothing is drawn in between; this needs --fixed-fps 60
