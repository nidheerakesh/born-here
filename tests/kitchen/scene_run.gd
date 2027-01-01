extends SceneTree
## Runs the real kitchen scene frame by frame, with bodies and pictures, moved by a hand with a fixed seed.
## Started by test_scene.gd. Alone:
##   godot --headless --fixed-fps 60 --script res://tests/kitchen/scene_run.gd -- hands     prints "right" or what is wrong
##   ... -- cost     300 grains and 40 pieces under a moving spoon: milliseconds a frame for scripts and bodies

var bad: Array[String] = []


func _initialize() -> void:
	var o: PackedStringArray = OS.get_cmdline_user_args()
	_go.call_deferred(o[0] if o.size() > 0 else "hands")


func _go(what: String) -> void:
	await process_frame
	var room: Node3D = (load("res://game/kitchen/try.tscn") as PackedScene).instantiate()
	root.add_child(room)
	root.get_node("World").set("paused", true)
	room.call("start", {"hands": "script"})
	var k: Node3D = room.get("kitchen")
	if what == "cost":
		await _cost(k)
	else:
		await _says_closed(k)
		await _hands(k)
	print("right" if bad.is_empty() else "WRONG: " + "\n".join(bad.slice(0, 5)))
	room.free()
	quit(0 if bad.is_empty() else 1)


## Whoever opened it waits for `closed`: after closing, and also when it cannot open.
func _says_closed(k: Node3D) -> void:
	var said: Array[int] = [0]
	k.connect("closed", func() -> void: said[0] += 1)
	k.get("input").emit_signal("wants_out")
	if not k.get("is_open"):
		bad.append("the key press that opened it also closed it")
	await create_timer(0.5).timeout
	k.get("input").emit_signal("wants_out")
	if said[0] != 1 or k.get("is_open"):
		bad.append("leaving says closed %d times" % said[0])
	if k.call("open", "no/such thing"):
		bad.append("opens what is not there")
	await _frames(2)
	if said[0] != 2:
		bad.append("closed is not said when it cannot open")
	if not k.call("open", "home/stove"):
		bad.append("does not open again")


func _frames(n: int) -> void:
	for i: int in n:
		await process_frame


func _weighs(k: Node3D, when: String) -> void:
	var bench: RefCounted = k.get("bench")
	var sim: RefCounted = k.get("sim")
	for id: int in k.get("views"):
		var v: Dictionary = sim.item(id).state.get("vessel", {})
		var want: float = _mass(v)
		var got: float = bench.food[id].grams()
		if absf(got - want) > 0.01:
			bad.append("%s: %s shows %s g, there are %s g" % [when, sim.item(id).kind, got, want])
		var shape: RefCounted = bench.food[id].shape
		for p: RefCounted in bench.food[id].pieces:
			var at: Vector3 = p.get("at")
			if not at.is_finite() or at.y < -0.03 or not shape.over(at.x, at.z, 0.04):
				bad.append("%s: a piece of %s lies outside the %s at %s" % [when, p.get("kind"), sim.item(id).kind, at])


static func _mass(v: Dictionary) -> float:
	return KitchenRules.weight(v) if not v.is_empty() else 0.0


func _hands(k: Node3D) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 21
	var input: RefCounted = k.get("input")
	var sim: RefCounted = k.get("sim")
	var seen: Dictionary = {}
	(k.get("bench") as RefCounted).connect("did", func(what: String, _a: Dictionary) -> void: seen[what] = true)
	# Something on the stove and on the board to begin with.
	var shots: RefCounted = (load("res://game/kitchen/kitchen_shots.gd") as GDScript).new(k)
	shots.call("set_on", shots.call("item", "pan"), {"on": "stove"})
	shots.call("set_on", shots.call("item", "board"), {"on": "counter", "at": k.get("plan").spot(0.75, 0.05)})
	shots.call("set_on", shots.call("item", "plate"), {"on": "counter", "at": k.get("plan").spot(0.40, 0.08)})
	for kind: String in ["egg", "egg", "onion"]:
		shots.call("set_on", shots.call("item", kind), shots.call("into", shots.call("item", "pan" if kind == "egg" else "board")))
	shots.call("heat", 2)
	for n: int in 350:
		input.at = _somewhere(k, rng)
		await _frames(2)
		match rng.randi_range(0, 6):
			0, 1, 2, 3:
				input.call("_hold", true)
				input.at = _somewhere(k, rng)
				await _frames(4)
				if rng.randf() < 0.5:
					input.call("_tip", true)
					await _frames(rng.randi_range(4, 30))
					input.call("_tip", false)
				if n % 40 == 39:  # the mouse is gone in the middle of it
					k.call("close")
					_weighs(k, "closed at %d" % n)
					if k.get("is_open") or (k.get("views") as Dictionary).size() > 0:
						bad.append("still open after closing")
					sim.step(0.5)
					await _frames(3)
					if not k.call("open", "home/stove"):
						bad.append("does not open again")
						return
				input.call("_hold", false)
			4: input.emit_signal("wheel", rng.randi_range(-1, 1))
			5: input.call("_tip", true); input.call("_tip", false)
			6: sim.step(0.4)
		await _frames(1)
		_weighs(k, "move %d" % n)
		if bad.size() > 4:
			return
	print("moved: ", seen.keys())
	for what: String in ["grab", "drop", "set"]:
		if not seen.has(what):
			bad.append("the hand never did " + what)
	k.call("close")


## A spot on the screen, more often than not over something that can be held.
func _somewhere(k: Node3D, rng: RandomNumberGenerator) -> Vector2:
	var cam: Camera3D = k.get("camera")
	var spots: Array = (k.get("bench").spots as Dictionary).values().filter(func(v: Vector3) -> bool: return v.is_finite() and not cam.is_position_behind(v))
	if spots.is_empty() or rng.randf() < 0.3:
		return Vector2(rng.randf_range(0.1, 0.9), rng.randf_range(0.1, 0.9))
	var at: Vector2 = cam.unproject_position((spots[rng.randi() % spots.size()] as Vector3) + Vector3(rng.randf_range(-0.07, 0.07), 0.02, rng.randf_range(-0.07, 0.07)))
	return (at / root.get_visible_rect().size).clamp(Vector2.ZERO, Vector2.ONE)


func _cost(k: Node3D) -> void:
	var sim: RefCounted = k.get("sim")
	var shots: RefCounted = (load("res://game/kitchen/kitchen_shots.gd") as GDScript).new(k)
	await shots.call("crowd")
	var grains: int = 0
	var pieces: int = 0
	for v: Node3D in (k.get("views") as Dictionary).values():
		grains += v.get("food").count("loose")
		pieces += v.get("food").count("body")
	var input: RefCounted = k.get("input")
	var plan: RefCounted = k.get("plan")
	var cam: Camera3D = k.get("camera")
	var size: Vector2 = root.get_visible_rect().size
	var took: Array[float] = []
	for n: int in 600:
		var a: float = n * 0.12
		var at: Vector3 = plan.burner + Vector3(cos(a) * 0.05, 0.03, sin(a) * 0.05)
		input.at = cam.unproject_position(at) / size
		if n % 15 == 0:
			sim.step(0.1)
		var from: int = Time.get_ticks_usec()
		await process_frame
		if n > 60:
			took.append((Time.get_ticks_usec() - from) / 1000.0)
	took.sort()
	k.call("close")
	var idle: Array[float] = []
	for n: int in 200:
		var from: int = Time.get_ticks_usec()
		await process_frame
		idle.append((Time.get_ticks_usec() - from) / 1000.0)
	idle.sort()
	print("cost: %d grains, %d pieces, %.2f ms in the middle, %.2f ms for the slowest twentieth, %.2f ms with the kitchen closed" % [grains, pieces, took[took.size() / 2], took[took.size() * 95 / 100], idle[100]])
	if grains < 300 or pieces < 40:
		bad.append("too little in the pan: %d grains, %d pieces" % [grains, pieces])
