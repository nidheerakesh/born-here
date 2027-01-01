class_name KitchenShots extends RefCounted
## Plays small scenes with the hands and saves pictures, for looking at. Used by try.gd only.
## show=eggs or another scene below, out=/path/name   saves name_1.png, name_2.png ...

var k: Kitchen
var out: String = ""
var _n: int = 0


func _init(kitchen: Kitchen) -> void:
	k = kitchen


func run(o: Dictionary) -> void:
	out = o.get("out", "")
	World.paused = true
	await frames(3)
	for name_in: String in String(o.get("show", "bare")).split(","):
		await call(name_in)


func frames(n: int) -> void:
	for i: int in n:
		await k.get_tree().process_frame


## Lets the food move without drawing every step of it.
func quiet(seconds: float) -> void:
	k.get_tree().root.disable_3d = true
	for i: int in ceili(seconds * 60.0):
		await k.get_tree().physics_frame
	k.get_tree().root.disable_3d = false


func cook(minutes: float) -> void:
	World.sim.step(minutes)
	k.look_again()


func save(aim: Vector2 = Vector2(0.80, 0.74)) -> void:
	k.input.at = aim
	k.camera.look = aim
	k.camera.arrive(k._want_along)
	await frames(4)
	await RenderingServer.frame_post_draw
	_n += 1
	k.get_viewport().get_texture().get_image().save_png("%s_%d.png" % [out, _n])
	var port: RID = k.get_viewport().get_viewport_rid()
	var got: Array[int] = [0, 0]
	for kind: int in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]:
		got[0] += RenderingServer.viewport_get_render_info(port, kind, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
		got[1] += RenderingServer.viewport_get_render_info(port, kind, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
	if OS.has_environment("SAY"):
		for id: int in k.views:
			for p: FoodPieces.Piece in (k.views[id] as VesselView).food.pieces.slice(0, 6):
				print("  ", World.sim.item(id).kind, " ", p.kind, " ", p.form, " at ", p.at, " g ", p.g, " cook ", p.cook, " brown ", p.brown, " held ", p.held)
	print("%s_%d: %d draws, %d triangles, %d bodies" % [out.get_file(), _n, got[0], got[1], k.physics.count()])


func view(along: float, closer: float) -> void:
	k.camera.closer = closer
	k.camera.focus = along
	k.camera.focus_in = k.plan.towards(k.plan.burner) - 0.02 if along < 0.3 else 0.0
	k.stand_at(maxf(along, 0.3))


# --- Doing things without a mouse ---

## Things on the worktop first, then those further off.
func item(kind: String, n: int = 0) -> int:
	return k.bench.spots.keys().filter(func(id: int) -> bool: return World.sim.item(id).kind == kind)[n]


func set_on(what: int, t: Dictionary) -> void:
	if not k.bench.grab({"on": "thing", "item": what}):
		push_error("cannot lift " + World.sim.item(what).kind)
	if not k.bench.release(t):
		push_error("cannot set down there")
	k.look_again()


func into(vessel: int, x: float = 0.0, z: float = 0.0) -> Dictionary:
	return {"on": "vessel", "item": vessel, "local": Vector3(x, 0.08, z), "at": k.bench.spots[vessel]}


func pour(what: int, vessel: int, grams: float) -> void:
	var from_bag: bool = World.sim.item(what).where.in == "person"
	k.bench.grab({"on": "thing", "item": what})
	var from: float = k.bench.food[vessel].grams()
	for i: int in 900:
		if k.bench.food[vessel].grams() - from >= grams or k.bench.held.is_empty():
			break
		k.bench.tilt(34.0, into(vessel, 0.02 * sin(i), 0.02 * cos(i)), 0.2)
	if not k.bench.held.is_empty():
		k.bench.release({"on": "bag"} if from_bag else {"on": "shelf"})
	k.look_again()


func water(vessel: int, ml: float) -> void:
	KitchenRules.add(World.sim.item(vessel).state.vessel, "water", ml)
	k.look_again()


func heat(n: int) -> void:
	World.sim.submit(1, &"use", {"object": "home/stove", "set": n})
	k.look_again()


# --- The scenes ---

func bare() -> void:
	await quiet(0.3)
	await save(Vector2(0.5, 0.5))


func eggs() -> void:
	var pan: int = item("pan")
	set_on(pan, {"on": "stove"})
	var plate: int = item("plate")
	set_on(plate, {"on": "counter", "at": k.plan.spot(0.62, 0.06)})
	pour(item("oil"), pan, 10.0)
	heat(2)
	cook(2.0)
	set_on(item("egg"), into(pan, -0.045, 0.02))
	set_on(item("egg"), into(pan, 0.045, -0.015))
	view(k.plan.along(k.plan.burner) - 0.06, 1.0)
	await quiet(0.8)
	await save()
	cook(4.2)
	await quiet(0.2)
	await save()
	k.bench.grab({"on": "piece", "item": pan, "piece": k.bench.food[pan].pieces[1]})
	k.bench.release(into(plate))
	k.look_again()
	view(0.34, 0.5)
	await quiet(0.6)
	await save(Vector2(0.55, 0.6))
	view(k.plan.along(k.plan.burner) - 0.06, 1.0)
	heat(3)
	cook(12.0)
	await quiet(0.2)
	await save()


## Rice and a lot of water, stirred and left: porridge.
func porridge() -> void:
	var pot: int = item("pot")
	set_on(pot, {"on": "stove"})
	water(pot, 1000.0)
	pour(item("rice"), pot, 90.0)
	view(k.plan.along(k.plan.burner) - 0.06, 1.0)
	await quiet(0.5)
	await save()
	heat(3)
	for n: int in 9:
		cook(2.0)
		World.sim.submit(1, &"cook", {"op": "stir", "vessel": pot})
	heat(2)
	k.look_again()
	await quiet(0.5)
	await save()
	for n: int in 14:
		cook(2.0)
		World.sim.submit(1, &"cook", {"op": "stir", "vessel": pot})
	k.look_again()
	await quiet(0.3)
	await save()


## Little water: rice stays rice. Then forgotten on high.
func rice() -> void:
	var pot: int = item("pot")
	set_on(pot, {"on": "stove"})
	pour(item("rice"), pot, 150.0)
	view(k.plan.along(k.plan.burner) - 0.06, 1.0)
	await quiet(0.3)
	await save()
	water(pot, 260.0)
	heat(2)
	cook(18.0)
	await quiet(0.3)
	await save()
	heat(3)
	cook(16.0)
	await save()
	cook(20.0)
	await save()


func onion() -> void:
	var board: int = item("board")
	set_on(board, {"on": "counter", "at": k.plan.spot(0.85, 0.02)})
	set_on(item("onion"), into(board, 0.0, 0.0))
	view(0.85, 1.0)
	await quiet(0.6)
	await save(Vector2(0.5, 0.5))
	k.bench.grab({"on": "thing", "item": item("knife")})
	for n: int in 3:
		k.input.at = Vector2(0.505, 0.6)
		await frames(6)
		k._press()
		await frames(2)
		if n == 0:
			await save(Vector2(0.505, 0.6))
		k.chop_left = 0.0
		await quiet(0.5)
		await save(Vector2(0.5, 0.5))


func curry() -> void:
	var pan: int = item("pan")
	var board: int = item("board")
	var knife: int = item("knife")
	set_on(board, {"on": "counter", "at": k.plan.spot(0.75, 0.04)})
	set_on(pan, {"on": "stove"})
	pour(item("oil"), pan, 18.0)
	heat(2)
	cook(1.0)
	for row: Array in [["onion", 2], ["potato", 2], ["tomato", 2]]:
		set_on(item(row[0]), into(board))
		World.sim.submit(1, &"take", {"item": knife, "slot": "hands"})
		for n: int in row[1]:
			World.sim.submit(1, &"cook", {"op": "cut", "vessel": board, "lot": World.sim.item(board).state.vessel.items[0].id})
		World.sim.submit(1, &"cook", {"op": "pour", "vessel": board, "into": pan, "share": 1.0})
		World.sim.submit(1, &"put", {"item": knife, "pos": k.plan.spot(1.1, 0.1)})
		k.look_again()
		cook(2.0)
		World.sim.submit(1, &"cook", {"op": "stir", "vessel": pan})
	view(k.plan.along(k.plan.burner) - 0.06, 1.0)
	await quiet(0.8)
	await quiet(0.1)
	await save()
	pour(item("chilli"), pan, 4.0)
	pour(item("turmeric"), pan, 4.0)
	water(pan, 260.0)
	await quiet(0.4)
	await save()
	for n: int in 5:
		cook(3.0)
		World.sim.submit(1, &"cook", {"op": "stir", "vessel": pan})
	k.look_again()
	await quiet(0.8)
	await save()


## Every way the hands hold something.
func hands() -> void:
	set_on(item("pan"), {"on": "stove"})
	set_on(item("board"), {"on": "counter", "at": k.plan.spot(0.62, 0.04)})
	set_on(item("onion"), into(item("board")))
	set_on(item("egg"), into(item("pan")))
	view(0.35, 0.35)
	await quiet(0.4)
	await hold({}, Vector2(0.5, 0.6))
	await hold({"on": "thing", "item": item("egg")}, Vector2(0.35, 0.55))
	var pan: int = item("pan")
	await hold({"on": "piece", "item": pan, "piece": k.bench.food[pan].pieces[0]}, Vector2(0.4, 0.5))
	await hold({"on": "vessel", "item": pan}, Vector2(0.45, 0.5))
	await hold({"on": "thing", "item": item("knife")}, Vector2(0.62, 0.55))
	await hold({"on": "thing", "item": item("spoon")}, Vector2(0.22, 0.6))
	await hold({"on": "thing", "item": item("rice")}, Vector2(0.3, 0.55), 50.0)
	await hold({"on": "vessel", "item": item("pot")}, Vector2(0.5, 0.5))


func hold(t: Dictionary, aim: Vector2, tip: float = 0.0) -> void:
	k.input.at = aim
	if not t.is_empty():
		k.bench.grab(t)
	k._wheel_tilt = tip
	await quiet(0.4)
	await save(aim)
	k._wheel_tilt = 0.0
	k.tilt = 0.0
	k.bench.let_go()
	k.look_again()
	await quiet(0.4)


## As much as it must bear: three hundred grains and forty pieces in one pan, under the spoon.
func crowd() -> void:
	var pan: int = item("pan")
	set_on(pan, {"on": "stove"})
	var v: Dictionary = World.sim.item(pan).state.vessel
	for row: Array in [["rice", 110.0, 1.0], ["lentils", 90.0, 1.0], ["salt", 7.0, 1.0], ["potato", 210.0, 0.25], ["tomato", 190.0, 0.25], ["onion", 160.0, 0.25], ["egg", 100.0, 1.0]]:
		KitchenRules.add(v, row[0], row[1])
		(v.items.back() as Dictionary).size = row[2]
	KitchenRules.add(v, "oil", 15.0)
	heat(2)
	view(k.plan.along(k.plan.burner) - 0.06, 1.0)
	k.bench.grab({"on": "thing", "item": item("spoon")})
	k.look_again()
	k.input.at = Vector2(0.45, 0.55)
	await quiet(1.0)
	if out != "":
		await save(Vector2(0.45, 0.55))
		k.visible = false  # the same view without anything of the kitchen, to know what it adds
		await save(Vector2(0.45, 0.55))
		k.visible = true


## The first look, up to the shelf, along to the tap, and the pot under it.
func round() -> void:
	await quiet(0.3)
	await save(Vector2(0.5, 0.55))
	await save(Vector2(0.45, 0.02))
	k.bench.grab({"on": "thing", "item": item("pot")})
	k.camera.focus = 3.6
	k.stand_at(3.6)
	cook(1.5)
	k.bench.turn_tap()
	k.input.at = Vector2(0.5, 0.5)
	await frames(2)
	k.input.at = k.camera.unproject_position(k.plan.basin) / k.get_viewport().get_visible_rect().size
	await quiet(1.5)
	await save(k.input.at)
	k.bench.release({"on": "sink"})
	k.look_again()
	await quiet(0.8)
	await save(Vector2(0.8, 0.8))
	k.bench.turn_tap()
