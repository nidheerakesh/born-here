class_name Kitchen extends Node3D
## Leaning in at a stove or counter: the eye, the hands and the food. Opened with open(fixture), left with
## close(). The cooking itself goes on in the simulation whether this is open or not.

signal opened(fixture: String)
signal closed()
## A plain fact for the screen, such as "Too far away".
signal told(text: String)

## The skin and the sleeve of the hands.
var skin: Color:
	set(c): _hands.skin = c
	get: return _hands.skin
var cloth: Color:
	set(c): _hands.cloth = c
	get: return _hands.cloth

## Who asks the simulation. Left empty, it is the World of the game; tests give their own.
var sim: Sim
var me_id: int = 1
var ask_with: Callable
## Set false to drive the hand from a script.
var listening: bool = true

var bench: Bench
var plan: CounterPlan
var camera: KitchenCamera = KitchenCamera.new()
var input: HandInput = HandInput.new()
var pointer: KitchenPointer = KitchenPointer.new()
var physics: FoodPhysics = FoodPhysics.new()
## Vessels on show by item id.
var views: Dictionary = {}
## What the hand is over now.
var target: Dictionary = KitchenPointer.NONE
var is_open: bool = false
## Degrees that the thing in the hand is tipped, and how far it is turned.
var tilt: float = 0.0
var turn: float = 0.0
var hand_at: Vector3
## Seconds left of the knife's stroke.
var chop_left: float = 0.0

var _things: Dictionary = {}
var _held_view: HeldView = HeldView.new()
var _extra: KitchenExtras = KitchenExtras.new()
var _hands: KitchenHands = KitchenHands.new()
var sound: KitchenSound = KitchenSound.new()
var _wheel_tilt: float = 0.0
var _seen_t: float = -1.0
var _seen_asks: int = -1
var _tip_was: Vector3 = Vector3.INF
var _knob_from: float = 0.0
var _knob_held: bool = false
var _want_along: float = 0.0
var _walk_in: float = 0.0
var _parts: Dictionary = {}
var _flying: Array = []
var _was_mouse: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
var _caught: bool = false
var _open_for: float = 0.0
var _aside: StandAside = StandAside.new()

static var _k: Dictionary = Data.dict("kitchen")


func _ready() -> void:
	add_child(camera)
	add_child(_held_view)
	add_child(_extra)
	add_child(_hands)
	add_child(sound)
	_extra.setup(self)
	input.took.connect(_take)
	input.let_go.connect(_let_go)
	input.pressed.connect(_press)
	input.wheel.connect(_wheel)
	input.wants_out.connect(func() -> void:
		if _open_for > 0.2:  # not by the same key press that opened it
			close())
	visible = false
	set_process(false)
	set_physics_process(false)


## Leans in. When there is no stove or counter there, or it is out of reach, it returns false and says `closed`.
func open(fixture: String) -> bool:
	if _open(fixture):
		return true
	closed.emit.call_deferred()
	return false


func _open(fixture: String) -> bool:
	if is_open:
		return true
	var world: Node = get_node_or_null("/root/World")
	if world != null and (sim == null or ask_with.get_object() == world):
		sim = world.get("sim")  # a loaded game brings a new one
		me_id = world.get("player_id")
		ask_with = Callable(world, "ask")
	if sim == null:
		return false
	var me: Person = sim.person(me_id)
	if me == null or not me.is_awake() or not sim.map.fixtures.has(fixture) or not sim.can_reach_fixture(me, fixture):
		return false
	if String(sim.map.fixtures[fixture].kind) not in ["stove", "counter", "tap"]:
		return false
	var kept: Dictionary[int, FoodPieces] = {}
	if bench != null and bench.sim == sim:
		kept = bench.food
	bench = Bench.new(sim, me_id, ask_with)
	bench.food = kept
	bench.told.connect(func(t: String) -> void: told.emit(t))
	bench.did.connect(_did)
	_parts = _find_parts(String(sim.map.fixtures[fixture].place))
	bench.open(fixture, _parts.marks)
	plan = bench.plan
	pointer.plan = plan
	pointer.bench = bench
	pointer.knob = _box_of_part("stove_knob_3")
	pointer.handle = _box_of_part("tap_handle")
	bench.set_down_all()
	physics.start()
	_want_along = plan.along(sim.map.fixtures[fixture].pos)
	if fixture == plan.stove:
		_want_along += float(_k.look_at.from_stove_m)
	_step_to(_want_along)
	is_open = true
	visible = true
	tilt = 0.0
	_seen_t = -1.0
	input.reset()
	camera.lean_in(plan, _want_along, get_viewport().get_camera_3d())
	camera.glide(_want_along, 0.0)
	_extra.open()
	_aside.look_for(get_tree().root)
	set_process(true)
	set_physics_process(true)
	_caught = false
	_open_for = 0.0
	if listening:
		_was_mouse = Input.mouse_mode
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	look_again()
	opened.emit(fixture)
	return true


## Leans back. Whatever the hand held is put back first; the flame stays as it is.
func close() -> void:
	if not is_open:
		return
	_land_all()
	bench.let_go()
	is_open = false
	physics.stop(bench.food)
	for id: int in views:
		(views[id] as Node).queue_free()
	views.clear()
	for id: int in _things:
		(_things[id].node as Node).queue_free()
	_things.clear()
	pointer.boxes.clear()
	_held_view.clear()
	_hands.hide_all()
	_aside.back()
	sound.hush()
	_extra.close()
	visible = false
	set_process(false)
	set_physics_process(false)
	# When a browser took the mouse away it may only be caught again by a click, so that is left to the game.
	if listening and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = _was_mouse
	camera.clear_current()
	closed.emit()


func _exit_tree() -> void:
	if is_open:
		_land_all()
		bench.let_go()
		physics.stop(bench.food)
		sound.hush()
		is_open = false
	FoodMeshes.forget()


## Ids of the things drawn here.
func drawn() -> Array:
	return views.keys() + _things.keys() if is_open else []


func _unhandled_input(e: InputEvent) -> void:
	if is_open and listening and input.handle(e, get_viewport().get_visible_rect().size):
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_open and listening and input.holding:
		input.reset()
		_let_go()


# --- Every frame ---

func _process(delta: float) -> void:
	_open_for += delta
	var me: Person = sim.person(me_id)
	if me == null or not me.is_awake():
		close()
		return
	if listening:
		var is_caught: bool = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		if _caught and not is_caught:  # Esc in a browser frees the mouse and is told to nobody
			close()
			return
		_caught = _caught or is_caught
		input.poll(delta)
	_move_along(delta)
	if sim.clock.t != _seen_t or bench.asked != _seen_asks:
		look_again()
	_point()
	_work(delta)
	_move_views(delta)
	_hands.step(HandPlaces.of(self, _held_view), delta)
	for v: VesselView in views.values():
		if LooseMotion.step(v.food, delta) > 0:
			v.touch()
		v.draw()
	_extra.step(delta)
	_aside.step(drawn(), me_id)
	sound.step(self, delta)
	input.moved = Vector2.ZERO


func _physics_process(delta: float) -> void:
	for id: int in views:
		var v: VesselView = views[id]
		if physics.step(id, v.food, v.tilt_down, v.boil, delta) > 0:
			v.touch()


## Reads the simulation and brings the pictures in line.
func look_again() -> void:
	bench.sync()
	_seen_t = sim.clock.t
	_seen_asks = bench.asked
	for id: int in bench.food:
		if not bench.spots.has(id):
			if views.has(id):
				(views[id] as Node).queue_free()
				views.erase(id)
			continue
		if not views.has(id):
			var v: VesselView = VesselView.new()
			add_child(v)
			v.setup(sim.item(id), bench.food[id])
			if bench.spots[id] != Vector3.INF:
				v.global_transform = _rest_of(id)
			views[id] = v
		(views[id] as VesselView).refresh()
		physics.sync(id, bench.food[id])
	for id: int in views.keys():
		if not bench.food.has(id):
			(views[id] as Node).queue_free()
			views.erase(id)
	_show_things()


func _show_things() -> void:
	for id: int in _things.keys():
		if not bench.spots.has(id) or bench.spots[id] == Vector3.INF:
			(_things[id].node as Node).queue_free()
			_things.erase(id)
			pointer.boxes.erase(id)
	for id: int in bench.spots:
		var i: Item = sim.item(id)
		var at: Vector3 = bench.spots[id]
		if bench.food.has(id) or at == Vector3.INF:
			continue
		var one: float = i.def().get("piece_g", 0.0)
		var n: int = clampi(ceili(i.amount / one - 0.05), 1, 9) if one > 0.0 and i.def().get("unit", "g") == "g" else 1
		if _things.has(id) and _things[id].n != n:
			(_things[id].node as Node).queue_free()
			_things.erase(id)
		if not _things.has(id):
			var node: Node3D = Node3D.new()
			var box: AABB = _heap(node, i.kind, n)
			node.rotation.y = atan2(plan.out.x, plan.out.z) + (PI * 0.5 if i.kind in ["knife", "spoon"] else 0.0)
			if i.kind in ["knife", "spoon"]:
				box = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO) * box
			add_child(node)
			node.global_position = at
			_things[id] = {"node": node, "n": n, "box": box, "at": at}
		_things[id].at = at
		var b: AABB = _things[id].box
		pointer.boxes[id] = AABB(at + b.position, b.size).grow(0.008)
	_extra.show_bag(not sim.carried(me_id, "bag").is_empty())


## One to nine of a kind: a middle, a ring round it and some on top. Drawn as one.
static func _heap(node: Node3D, kind: String, n: int) -> AABB:
	var box: AABB = HeldView.box_of(kind)
	var all: AABB = box
	var spots: Array[Transform3D] = []
	for k: int in n:
		var a: float = k * TAU / 5.0
		var out: float = maxf(box.size.x, box.size.z) * (0.0 if k == 0 else 0.55 if k > 5 else 0.95)
		var t: Transform3D = Transform3D(Basis(Vector3.UP, k * 1.7), Vector3(cos(a) * out, box.size.y * 0.75 * (1 if k > 5 else 0), sin(a) * out))
		spots.append(t)
		all = all.merge(AABB(box.position + t.origin, box.size))
	for row: Array in FoodMeshes.parts(HeldView.file_of(kind)):
		if n == 1:
			var m: MeshInstance3D = MeshInstance3D.new()
			m.mesh = row[0]
			m.transform = row[1]
			node.add_child(m)
			continue
		var many: MultiMeshInstance3D = MultiMeshInstance3D.new()
		many.multimesh = MultiMesh.new()
		many.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		many.multimesh.mesh = row[0]
		many.multimesh.instance_count = n
		for k: int in n:
			many.multimesh.set_instance_transform(k, spots[k] * (row[1] as Transform3D))
		node.add_child(many)
	return all


## Where a vessel stands when nobody lifts it. A pan turns its handle towards the person.
func _rest_of(id: int) -> Transform3D:
	var yaw: float = atan2(plan.out.x, plan.out.z)
	if sim.item(id).kind == "pan":
		yaw -= 0.62
	return Transform3D(Basis(Vector3.UP, yaw), bench.spots[id])


# --- The body along the counter ---

func _move_along(delta: float) -> void:
	var push: float = input.step
	if listening:
		var edge: float = float(_k.look_at.edge) * 0.4
		push += clampf((input.at.x - 1.0 + edge) / edge, 0.0, 1.0) - clampf((edge - input.at.x) / edge, 0.0, 1.0)
	_want_along = clampf(_want_along + push * 1.1 * delta, plan.from_x + 0.75, plan.to_x - 0.7)
	_walk_in -= delta
	if absf(plan.along(sim.person(me_id).pos) - _want_along) > 0.10 and _walk_in <= 0.0:
		_walk_in = 0.2
		_step_to(_want_along)
	camera.look = input.at
	camera.glide(_want_along, delta)


func _step_to(x: float) -> void:
	bench.walk(x)


## Brings somebody and the eye along the counter at once, for scripts.
func stand_at(x: float) -> void:
	_want_along = x
	_step_to(x)
	camera.arrive(x)


# --- The hand ---

func _point() -> void:
	if input.at.y > float(_k.sip.low_edge) and bench.held.get("is", "") == "vessel":
		target = {"on": "mouth", "at": camera.global_position + camera.global_basis * Vector3(0.0, -0.20, -0.42)}
		return
	var size: Vector2 = get_viewport().get_visible_rect().size
	target = pointer.find(camera.project_ray_origin(input.at * size), camera.project_ray_normal(input.at * size), views)


func _take() -> void:
	if not is_open or not bench.held.is_empty():
		return
	if target.on == "knob":
		_knob_held = true
		_knob_from = 0.0
		return
	if target.on == "handle":
		bench.turn_tap()
		return
	_wheel_tilt = 0.0
	tilt = 0.0
	turn = 0.0
	var from: Vector3 = target.get("at", hand_at)
	if bench.grab(target):
		_tip_was = Vector3.INF
		_held_view.global_position = from
		look_again()


func _let_go() -> void:
	if not is_open:
		return
	if _knob_held:
		_knob_held = false
		if _knob_from == 0.0:
			bench.turn_knob((bench.heat() + 1) % 4)
		return
	if bench.held.is_empty():
		return
	var t: Dictionary = target.duplicate()
	if t.has("local"):
		t.local.y = bench.food[t.item].shape.rim_y() + float(_k.hand.lift_m) * 0.6
	var some: Array = bench.held.get("pieces", [])
	var from: Vector3 = _held_view.global_position
	var ok: bool = bench.release(t)
	tilt = 0.0
	_wheel_tilt = 0.0
	if not some.is_empty() and not ok:
		_fly_back(some, from)
	look_again()


## A refused piece goes back through the air, and lies where it lay.
func _fly_back(some: Array, from: Vector3) -> void:
	for id: int in views:
		if some[0] in (views[id] as VesselView).food.pieces:
			for p: FoodPieces.Piece in some:
				p.held = true
			_flying.append({"pieces": some, "from": from, "vessel": id, "t": 0.0})
			return


func _land_all() -> void:
	for fly: Dictionary in _flying:
		for p: FoodPieces.Piece in fly.pieces:
			p.held = false
			p.awake = true
	_flying.clear()


func _press() -> void:
	if not is_open:
		return
	match String(bench.held.get("kind", "")):
		"knife":
			if chop_left <= 0.0:
				chop_left = _k.hand.chop_s
				bench.chop(target, plan.out)
				look_again()
		"spoon":
			bench.scoop(target)
			look_again()
		"":
			_hands.press()
			if bench.press(target):
				look_again()


func _wheel(by: int) -> void:
	if not is_open:
		return
	if target.on == "knob" and bench.held.is_empty():
		bench.turn_knob(bench.heat() + by)
	elif bench.held.get("is", "") in ["vessel", "stuff"]:
		_wheel_tilt = clampf(_wheel_tilt + by * float(_k.hand.wheel_deg), 0.0, float(_k.hand.most_tilt))
	elif not bench.held.is_empty():
		turn += deg_to_rad(float(_k.hand.turn_deg)) * by
	else:
		if by > 0 and target.has("at"):
			camera.focus = plan.along(target.at)
			camera.focus_in = clampf(plan.towards(target.at), -0.2, 0.25)
		camera.closer = clampf(camera.closer + by * 0.25, 0.0, 1.0)


## What a held thing does each frame: tips, stirs, comes down.
func _work(delta: float) -> void:
	chop_left = maxf(0.0, chop_left - delta)
	if _knob_held:
		_knob_from += input.moved.x
		if absf(_knob_from) > 0.05:
			bench.turn_knob(bench.heat() + int(signf(_knob_from)))
			_knob_from = signf(_knob_from) * 0.0001
	_run_tap(delta)
	if bench.held.get("is", "") in ["vessel", "stuff"]:
		_tip(delta)
	elif bench.held.get("kind", "") == "spoon":
		_spoon(delta)
	for fly: Dictionary in _flying.duplicate():
		fly.t += delta / 0.2
		if fly.t >= 1.0:
			_flying.erase(fly)
			for p: FoodPieces.Piece in fly.pieces:
				p.held = false
				p.awake = true
			look_again()


func _run_tap(delta: float) -> void:
	if not bench.tap_open:
		return
	var under: int = 0
	for id: int in views:
		var at: Vector3 = (views[id] as Node3D).global_position
		if Vector2(at.x - plan.spout.x, at.z - plan.spout.z).length() < 0.14 and at.y < plan.spout.y:
			under = id
	bench.run_tap(under, delta)


## The button tips further as long as it is held, and the hand rights itself after. The wheel tips and stays.
func _tip(delta: float) -> void:
	var goal: float = _wheel_tilt
	if input.tipping:
		goal = minf(tilt + float(_k.hand.tilt_deg_s) * 0.12, float(_k.hand.most_tilt))
	tilt = lerpf(tilt, goal, 1.0 - exp(-8.0 * delta))
	if tilt > 5.0:
		var t: Dictionary = target.duplicate()
		if t.has("local"):
			t.local.y = bench.food[t.item].shape.rim_y() + 0.06
		bench.tilt(tilt, t, delta)


func _spoon(delta: float) -> void:
	if not target.get("inside", false) or not views.has(target.get("item", 0)) or bench.held.has("scoop"):
		_tip_was = Vector3.INF
		return
	var v: VesselView = views[target.item]
	var local: Vector3 = target.local
	if _tip_was != Vector3.INF:
		var speed: Vector3 = (local - _tip_was) / maxf(delta, 0.001)
		speed.y = 0.0
		speed = speed.limit_length(0.9)
		if speed.length() > 0.02:
			physics.push(target.item, local, speed, 0.02)
			LooseMotion.push(v.food, local, speed, 0.035, delta)
			var r: float = maxf(Vector2(local.x, local.z).length(), 0.03)
			v.stirred -= (local.z * speed.x - local.x * speed.z) / (r * r) * delta * 0.4
			v.touch()
			if not v.food.pieces.is_empty():
				bench.stir(target.item, speed.length() * delta, delta)
	_tip_was = local


# --- Moving pictures ---

func _move_views(delta: float) -> void:
	var soft: float = 1.0 - exp(-float(_k.hand.follow) * delta)
	var in_hand: int = bench.held.get("item", 0)
	hand_at = _goal_of_hand()
	for id: int in views:
		var v: VesselView = views[id]
		if id != in_hand and bench.spots[id] == Vector3.INF:
			continue
		var goal: Transform3D = _held_vessel(v) if id == in_hand else _rest_of(id)
		if v.global_transform.is_equal_approx(goal):
			v.tilt_down = Vector3.DOWN if id != in_hand else v.tilt_down
			continue
		v.global_transform = Transform3D(Basis(v.global_basis.get_rotation_quaternion().slerp(goal.basis.get_rotation_quaternion(), soft)), v.global_position.lerp(goal.origin, soft))
		v.tilt_down = (v.global_basis.inverse() * Vector3.DOWN).normalized() if id == in_hand else Vector3.DOWN
	for id: int in _things:
		var node: Node3D = _things[id].node
		if not node.global_position.is_equal_approx(_things[id].at):
			node.global_position = node.global_position.lerp(_things[id].at, soft)
	_show_held(soft)


## Where the lifted thing should be: over the target, high enough to clear it.
func _goal_of_hand() -> Vector3:
	var at: Vector3 = target.get("at", hand_at)
	var up: float = 0.0
	match String(bench.held.get("is", "")):
		"":
			if target.get("inside", false):  # an empty hand stays above the rim, on the line of sight
				var rim: float = (views[target.item] as Node3D).global_position.y + bench.food[target.item].shape.rim_y() + 0.012
				var eye: Vector3 = camera.global_position
				return at.lerp(eye, clampf((rim - at.y) / maxf(eye.y - at.y, 0.01), 0.0, 0.8))
			return at
		"tool": return at
		"pieces", "lump": up = _k.hand.lift_m
		"vessel": up = _k.hand.vessel_lift_m if tilt < 10.0 else _k.hand.pour_lift_m
		"stuff": up = _k.hand.pour_lift_m
	if target.has("item") and views.has(target.get("item", 0)):
		at.y = maxf(at.y, (views[target.item] as Node3D).global_position.y + bench.food[target.item].shape.rim_y())
	elif target.on in ["counter", "sink"]:
		at.y = plan.top_y
		up *= 0.55
	elif target.on in ["shelf", "mouth"]:
		up = 0.0
	return at + Vector3.UP * up


func facing() -> Basis:
	return Basis(Vector3.UP, atan2(plan.out.x, plan.out.z))


## A vessel is held by its right side and tips to the left, its lip over the spot under the hand.
func _held_vessel(v: VesselView) -> Transform3D:
	var lean: float = deg_to_rad(tilt)
	var s: VesselShape = v.food.shape
	var r: float = s.half.x if s.flat else s.top_r
	if target.on == "mouth":
		return Transform3D(Basis(plan.right, lean * 0.6) * facing(), target.at)
	var tipped: Basis = Basis(plan.out, lean) * facing()
	var lip: Vector3 = tipped * Vector3(-r, s.rim_y(), 0) - Vector3.UP * 0.02
	return Transform3D(tipped, hand_at - lip * clampf(tilt / 25.0, 0.0, 1.0))


func _show_held(soft: float) -> void:
	match String(bench.held.get("is", "")):
		"pieces":
			_held_view.show_pieces(bench.held.pieces, turn)
			_held_view.global_basis = Basis.IDENTITY
			_held_view.global_position = _held_view.global_position.lerp(hand_at, soft)
		"lump":
			_held_view.show_thing(bench.held.kind)
			_held_view.global_basis = facing() * Basis(Vector3.UP, turn) * Basis(Vector3.BACK, 0.25)
			_held_view.global_position = _held_view.global_position.lerp(hand_at, soft)
		"stuff":
			_held_view.show_thing(bench.held.kind)
			var box: AABB = HeldView.box_of(bench.held.kind)
			var b: Basis = Basis(plan.out, deg_to_rad(tilt * 1.15)) * facing()
			_held_view.global_basis = b
			_held_view.global_position = _held_view.global_position.lerp(hand_at - (b * Vector3(-box.size.x * 0.3, box.size.y, 0)) * clampf(tilt / 25.0, 0.0, 1.0), soft)
		"tool": _show_tool(soft)
		_:
			if _flying.is_empty():
				_held_view.clear()
				return
			var fly: Dictionary = _flying[0]
			_held_view.show_pieces(fly.pieces, turn)
			var home: Vector3 = fly.from
			if views.has(fly.vessel):
				home = (views[fly.vessel] as Node3D).global_transform * (fly.pieces[0] as FoodPieces.Piece).at
			_held_view.global_position = (fly.from as Vector3).lerp(home, fly.t) + Vector3.UP * 0.05 * sin(PI * float(fly.t))


func _show_tool(soft: float) -> void:
	var kind: String = bench.held.kind
	_held_view.show_thing(kind)
	var at: Vector3 = hand_at
	var b: Basis
	var over: Node3D = views.get(target.get("item", 0))
	if kind == "knife":
		# Blade away from the person, edge down; it rocks as it comes down.
		var down: float = sin(PI * clampf(chop_left / float(_k.hand.chop_s), 0.0, 1.0))
		b = facing() * Basis(Vector3.UP, PI * 0.5 + 0.12 + turn) * Basis(Vector3.RIGHT, -PI * 0.5)
		b = Basis(plan.right, 0.22 - 0.22 * down + sin(chop_left * 24.0) * 0.12 * down) * b
		if over != null:
			at.y = over.global_position.y + bench.food[target.item].shape.floor_y
		at += Vector3.UP * lerpf(0.075, 0.022, down) - b * Vector3(0.10, 0.0125, 0.0)
	else:
		var inside: bool = target.get("inside", false) and over != null
		var full: bool = bench.held.has("scoop")
		b = Basis(plan.out, 0.30 if full else 0.95 if inside else 0.35) * Basis(plan.right, 0.45 if inside and not full else 0.1) * facing() * Basis(Vector3.UP, PI)
		if full:
			at += Vector3.UP * 0.07
		elif inside:
			at = over.global_transform * (target.local as Vector3)
		else:
			at += Vector3.UP * 0.03
		at -= b * Vector3(0.135, 0.004, 0.0)
		_held_view.show_scoop(bench.held.scoop.colour if full else Color.WHITE, full)
	_held_view.global_basis = b
	_held_view.global_position = _held_view.global_position.lerp(at, minf(1.0, soft * 1.6))


func _did(what: String, about: Dictionary) -> void:
	_extra.did(what, about)
	sound.did(what, about, self)


# --- The model of the building ---

## Marks and moving parts of the building this kitchen is in.
func _find_parts(place: String) -> Dictionary:
	var marks: Dictionary = {}
	var home: Node = null
	var centre: Vector3 = sim.map.centre(place)
	for m: Node in get_tree().root.find_children("stove_burner_3", "Marker3D", true, false):
		var from: Vector3 = (m.get_parent() as Node3D).global_position
		if Vector2(from.x - centre.x, from.z - centre.z).length() < 1.0:
			home = m.get_parent()
	if home != null:
		for m: Node in home.find_children("*", "Marker3D", true, false):
			marks[String(m.name)] = (m as Marker3D).global_position
	return {"marks": marks, "home": home}


func part(name_in: String) -> Node3D:
	var home: Node = _parts.get("home")
	return home.find_child(name_in, true, false) as Node3D if home != null and is_instance_valid(home) else null


func _box_of_part(name_in: String) -> AABB:
	var m: MeshInstance3D = part(name_in) as MeshInstance3D
	return (m.global_transform * m.get_aabb()).grow(0.012) if m != null else AABB()
