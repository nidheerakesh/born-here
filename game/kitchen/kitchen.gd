class_name Kitchen extends Node3D
## Leaning in at a stove or counter: the eye, the hands and the food. Opened with open(fixture), left with
## close(). The cooking itself goes on in the simulation whether this is open or not.

signal opened(fixture: String)
signal closed()
## A plain fact for the screen, such as "Too far away".
signal told(text: String)
## Item ids that are drawn here from now on, so that the town does not draw them too.
signal drawing(ids: Array)

## The skin and the sleeve of the hands.
var skin: Color:
	set(c): _hands.skin = c
	get: return _hands.skin
var cloth: Color:
	set(c): _hands.cloth = c
	get: return _hands.cloth

## The model of the building, with its flames, knobs and marks. Whoever owns the town gives it before open().
var building: Node3D

## Who asks the simulation. Left empty, it is the World of the game; tests give their own.
var sim: Sim
var me_id: int = 1
var ask_with: Callable
## False when another screen shows what `told` says.
var shows_facts: bool = true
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

var _things: KitchenThings = KitchenThings.new()
var _drawn: Array = []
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
## Pieces on their way back after something was refused.
var flying: Array = []
var _was_mouse: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
var _caught: bool = false
var _open_for: float = 0.0
var _motion: HeldMotion = HeldMotion.new(self, _held_view)
## Where the button went down, whether that took hold of something, and how far the hand went since.
var _took: bool = false
var _took_at: Vector2
var _went: float = 0.0
## The button is down on something that the held thing works on, such as a pot under a bag of rice.
var _using: bool = false
var _lost_for: float = 0.0

static var _k: Dictionary = Data.dict("kitchen")


func _ready() -> void:
	add_child(camera)
	add_child(_things)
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
		if _open_for > float(_k.look_at.deaf_s):  # not by the same key press that opened it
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
	bench.open(fixture, _marks())
	plan = bench.plan
	pointer.plan = plan
	pointer.bench = bench
	pointer.knobs.clear()
	for n: int in range(1, 5):
		pointer.knobs.append(_box_of_part("stove_knob_%d" % n))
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
	_forget_press()
	input.reset()
	input.at = Vector2(_k.look_at.start[0], _k.look_at.start[1])
	camera.look = input.at
	camera.lean_in(plan, _want_along, get_viewport().get_camera_3d())
	camera.glide(_want_along, 0.0)
	_extra.open()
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
	_things.clear()
	_drawn = []
	_forget_press()
	pointer.boxes.clear()
	_held_view.clear()
	_hands.hide_all()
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
	return views.keys() + _things.shown.keys() if is_open else []


func _unhandled_input(e: InputEvent) -> void:
	if is_open and listening and input.handle(e, get_viewport().get_visible_rect().size):
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_open and listening:
		input.reset()
		_forget_press()  # the knob stays where it was, and the hand keeps what it has


# --- Every frame ---

func _process(delta: float) -> void:
	_open_for += delta
	var me: Person = sim.person(me_id)
	if me == null or not me.is_awake() or _is_lost(me, delta):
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
	pointer.boxes = _things.show_all(bench)
	_extra.show_cloth()
	if drawn() != _drawn:
		_drawn = drawn()
		drawing.emit(_drawn.duplicate())


## Where a vessel stands when nobody lifts it. A pan turns its handle towards the person.
func _rest_of(id: int) -> Transform3D:
	var yaw: float = atan2(plan.out.x, plan.out.z)
	if sim.item(id).kind == "pan":
		yaw -= 0.62
	return Transform3D(Basis(Vector3.UP, yaw), bench.spots[id])


# --- The body along the counter ---

## Somebody or something took the person away from the stove, the worktop and the tap.
func _is_lost(me: Person, delta: float) -> bool:
	var near: bool = me.place == plan.place and [plan.stove, plan.counter, plan.tap].any(func(f: String) -> bool: return f != "" and sim.can_reach_fixture(me, f))
	_lost_for = 0.0 if near else _lost_for + delta
	return _lost_for > float(_k.look_at.lost_s)


func _move_along(delta: float) -> void:
	var push: float = input.step
	if listening:
		var edge: float = _k.look_at.edge
		push += clampf((input.at.x - 1.0 + edge) / edge, 0.0, 1.0) - clampf((edge - input.at.x) / edge, 0.0, 1.0)
	_want_along = clampf(_want_along + push * float(_k.look_at.walk_m_s) * delta, plan.from_x + 0.75, plan.to_x - 0.7)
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


## The button goes down. An empty hand takes hold; a full one uses what it has, or puts it down.
func _take() -> void:
	if not is_open:
		return
	_forget_press()
	if not bench.held.is_empty():
		if bench.uses(target):
			_using = true
			_work_tool()
		else:
			_put()
		return
	if target.on == "knob":
		_knob_held = true
		return
	if target.on == "handle":
		bench.turn_tap()
		return
	_wheel_tilt = 0.0
	tilt = 0.0
	turn = 0.0
	input.tipping = false  # a button that was down before does not tip what was only just lifted
	var from: Vector3 = target.get("at", hand_at)
	if bench.grab(target):
		_took = true
		_took_at = input.at
		_tip_was = Vector3.INF
		_held_view.global_position = from
		look_again()


## The button comes up. After a drag the thing is put down; after a plain click it stays in the hand, and so
## it does over anything it would be used on: a bag of rice over a pot is never laid down beside it.
func _let_go() -> void:
	if not is_open:
		return
	var turned: bool = _knob_held and _knob_from == 0.0
	var dragged: bool = _took and _went > float(_k.hand.click_share)
	_forget_press()
	if turned:
		bench.turn_knob((bench.heat() + 1) % 4)
	elif dragged and not bench.held.is_empty() and not bench.uses(target):
		_put()


func _forget_press() -> void:
	_knob_held = false
	_knob_from = 0.0
	_took = false
	_went = 0.0
	_using = false


func _put() -> void:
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
			flying.append({"pieces": some, "from": from, "vessel": id, "t": 0.0})
			return


func _land_all() -> void:
	for fly: Dictionary in flying:
		for p: FoodPieces.Piece in fly.pieces:
			p.held = false
			p.awake = true
	flying.clear()


## The other button: what is in the hand works, and a bare hand presses.
func _press() -> void:
	if not is_open:
		return
	if not bench.held.is_empty():
		_work_tool()
		return
	_hands.press()
	if bench.press(target):
		look_again()


func _work_tool() -> void:
	match String(bench.held.kind):
		"knife":
			if chop_left <= 0.0:
				chop_left = _k.hand.chop_s
				bench.chop(target, plan.out)
				look_again()
		"spoon":
			bench.scoop(target)
			look_again()


func _wheel(by: int) -> void:
	if not is_open:
		return
	if target.on == "knob" and bench.held.is_empty():
		bench.turn_knob(bench.heat() + by)
	elif bench.held.get("is", "") in ["vessel", "stuff"]:
		_wheel_tilt = clampf(_wheel_tilt + by * float(_k.hand.wheel_deg), 0.0, float(_k.hand.most_tilt))
	elif bench.held.get("is", "") in ["pieces", "lump"]:
		turn += deg_to_rad(float(_k.hand.turn_deg)) * by
	else:
		if by > 0 and target.has("at"):
			camera.focus = plan.along(target.at)
			camera.focus_in = clampf(plan.towards(target.at), -0.2, 0.25)
		camera.closer = clampf(camera.closer + by * float(_k.look_at.wheel_closer), 0.0, 1.0)


## What a held thing does each frame: tips, stirs, comes down.
func _work(delta: float) -> void:
	chop_left = maxf(0.0, chop_left - delta)
	if _took:
		_went = maxf(_went, input.at.distance_to(_took_at))
	if _knob_held:
		_knob_from += input.moved.x
		if absf(_knob_from) > float(_k.hand.knob_share):
			bench.turn_knob(bench.heat() + int(signf(_knob_from)))
			_knob_from = signf(_knob_from) * 0.0001
	_run_tap(delta)
	if bench.held.get("is", "") in ["vessel", "stuff"]:
		_tip(delta)
	elif bench.held.get("kind", "") == "spoon":
		_spoon(delta)
	for fly: Dictionary in flying.duplicate():
		fly.t += delta / 0.2
		if fly.t >= 1.0:
			flying.erase(fly)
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


## Either button tips further as long as it is held, and the hand rights itself after. The wheel tips and stays.
## Over an open pot a bag already leans a little, short of pouring.
func _tip(delta: float) -> void:
	var goal: float = _wheel_tilt
	if bench.held.is == "stuff" and bench.uses(target):
		goal = maxf(goal, float(_k.hand.ready_deg))
	if input.tipping or _using:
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
	hand_at = _motion.goal()
	for id: int in views:
		var v: VesselView = views[id]
		if id != in_hand and bench.spots[id] == Vector3.INF:
			continue
		var goal: Transform3D = _motion.vessel(v) if id == in_hand else _rest_of(id)
		if v.global_transform.is_equal_approx(goal):
			v.tilt_down = Vector3.DOWN if id != in_hand else v.tilt_down
			continue
		v.global_transform = Transform3D(Basis(v.global_basis.get_rotation_quaternion().slerp(goal.basis.get_rotation_quaternion(), soft)), v.global_position.lerp(goal.origin, soft))
		v.tilt_down = (v.global_basis.inverse() * Vector3.DOWN).normalized() if id == in_hand else Vector3.DOWN
	_things.step(soft)
	_motion.show_held(soft)


func _did(what: String, about: Dictionary) -> void:
	_extra.did(what, about)
	sound.did(what, about, self)


# --- The model of the building ---

## Spots that the model of the building marks, by name.
func _marks() -> Dictionary:
	var marks: Dictionary = {}
	if is_instance_valid(building):
		for m: Node in building.find_children("*", "Marker3D", true, false):
			marks[String(m.name)] = (m as Marker3D).global_position
	return marks


func part(name_in: String) -> Node3D:
	return building.find_child(name_in, true, false) as Node3D if is_instance_valid(building) else null


func _box_of_part(name_in: String) -> AABB:
	var m: MeshInstance3D = part(name_in) as MeshInstance3D
	return (m.global_transform * m.get_aabb()).grow(0.012) if m != null else AABB()
