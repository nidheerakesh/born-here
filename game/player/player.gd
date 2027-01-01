class_name Player extends CharacterBody3D
## The person at the keys. Moves at once here and asks the simulation for the same steps, then keeps
## to where the simulation says they are. Hands and mouth go through Acts.

## Something could not be done, or a plain fact about what was done.
signal told(text: String)
## The person wants to speak: to somebody (their id), or to all (0).
signal wants_talk(to: int)
## The person steps up to the stove or counter to cook by hand.
signal wants_kitchen(fixture: String)

const Movement: GDScript = preload("res://sim/core/movement.gd")
const SLOTS: int = 9

var town: Town
var camera: PlayerCamera = PlayerCamera.new()
## False while a screen or the talk line has the keys.
var listening: bool = true
## What is in front, and what could be done with it. Read by the screen.
var target: Dictionary = {}
var acts: Dictionary = {}
## The carried thing that is picked, by item id. 0 is none.
var held_id: int = 0

var _yaw: float = 0.0
var _ask_in: float = 0.0
var _look_in: float = 0.0
var _asked: bool = false
var _low: float = 0.0
var _was_still: bool = false
var _marked: ThingView
## The tap act while its key is held, or {}.
var _fills: Dictionary = {}
var _fill_in: float = 0.0


func setup(the_town: Town) -> void:
	town = the_town
	var b: Dictionary = _body()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var pill: CapsuleShape3D = CapsuleShape3D.new()
	pill.radius = float(b.radius)
	pill.height = float(b.height) - float(b.clear_below)
	shape.shape = pill
	shape.position.y = (float(b.height) + float(b.clear_below)) * 0.5
	add_child(shape)
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	collision_layer = 4
	collision_mask = 1
	town.add_child(camera)
	camera.setup(town)
	camera.eye.make_current()
	stand_where_i_am()


static func _body() -> Dictionary:
	return Data.dict("play").body


## Jumps to where the simulation has this person, looking the way they face.
func stand_where_i_am() -> void:
	var me: Person = World.me()
	global_position = Vector3(me.pos.x, 0, me.pos.z)
	velocity = Vector3.ZERO
	_yaw = me.facing
	camera.yaw = _yaw + PI
	camera.follow(global_position, 0.0, 0.0, true)


func held() -> Item:
	var i: Item = World.sim.item(held_id) if held_id != 0 else null
	return i if i != null and i.where.in == "person" and i.where.id == World.player_id else null


## Hands first, then the bag, as the screen shows them.
func carried() -> Array[Item]:
	var out: Array[Item] = World.sim.carried(World.player_id, "hands")
	out.append_array(World.sim.carried(World.player_id, "bag"))
	return out


func view() -> PersonView:
	return town.people.view(World.player_id)


# --- Moving ---

func _physics_process(delta: float) -> void:
	var me: Person = World.me()
	if me == null or World.paused:
		return
	var still: bool = not me.is_awake() or me.activity.get("verb", "") == "play"
	var wish: Vector3 = _wish() if listening else Vector3.ZERO
	if still and wish != Vector3.ZERO and me.is_awake():
		World.ask(&"play", {"stop": true})
		still = false
	if still or not me.alive:
		_stay(me, wish, delta)
		return
	_was_still = false
	var b: Dictionary = _body()
	var run: bool = listening and Input.is_action_pressed("run")
	var time: float = float(Data.dict("time").game_min_per_real_sec)
	var body: Dictionary = Data.dict("body")
	var fast: float = float(body.run_m_per_min if run else body.walk_m_per_min) * time * float(Movement.call("pace", me))
	var want: Vector3 = wish * fast
	var rate: float = float(b.speed_up) if wish != Vector3.ZERO else float(b.slow_down)
	velocity = velocity.lerp(want, 1.0 - exp(-delta * rate))
	if wish == Vector3.ZERO and velocity.length() < 0.06:
		velocity = Vector3.ZERO
	var goal: Vector3 = velocity
	velocity += _elbow_room(me)
	var was: Vector3 = global_position
	move_and_slide()
	global_position.y = 0.0
	global_position = _outside(was, global_position)
	var went: Vector3 = (global_position - was) / delta
	velocity = velocity.limit_length(goal.length()) if goal != Vector3.ZERO else Vector3.ZERO
	velocity.y = 0.0
	if wish != Vector3.ZERO:
		_yaw = lerp_angle(_yaw, atan2(wish.x, wish.z), 1.0 - exp(-delta * float(b.turn)))
	_ask_to_move(me, went, fast, run, delta)
	_keep_to(me, fast, delta)


## The ground of a building reaches a little past its walls. Gives `to` without the part of the step
## from `from` that would stand on it where a wall is behind.
func _outside(from: Vector3, to: Vector3) -> Vector3:
	var map: TownMap = World.sim.map
	var now: String = map.place_at(to)
	if now == map.place_at(from) or not map.has_floor_plan(now):
		return to
	for side: Vector3 in [Vector3(to.x - from.x, 0, 0), Vector3(0, 0, to.z - from.z)]:
		if map.place_at(from + side) == now and move_and_collide(side + side.normalized() * float(_body().wall_m), true) != null:
			to -= side
	return to


## The person in the simulation is a step behind, so a straight line could cut the corner of a building.
func _round_corner(from: Vector3, to: Vector3) -> Vector3:
	for way: Vector3 in [to, Vector3(from.x, 0, to.z), Vector3(to.x, 0, from.z)]:
		if not _cuts(from, way):
			return way
	return to


func _cuts(from: Vector3, to: Vector3) -> bool:
	var map: TownMap = World.sim.map
	var ends: Array[String] = [map.place_at(from), map.place_at(to)]
	for n: int in range(1, 8):
		if map.place_at(from.lerp(to, n / 8.0)) not in ends:
			return true
	return false


func _wish() -> Vector3:
	var v: Vector2 = Input.get_vector("left", "right", "forward", "back")
	return (Basis(Vector3.UP, camera.yaw) * Vector3(v.x, 0, v.y)).limit_length(1.0)


## Sends the simulation a point a little ahead on the way the body really goes, never past what
## stands there, and the exact spot when stopping or held up by a wall.
func _ask_to_move(me: Person, went: Vector3, fast: float, run: bool, delta: float) -> void:
	_ask_in -= delta
	var moving: bool = went.length() > 0.1
	if moving and _ask_in <= 0.0:
		_ask_in = float(_body().ask_every_s)
		_asked = true
		var ahead: Vector3 = went.normalized() * minf(went.length(), fast) * float(_body().lead_s)
		var hit: KinematicCollision3D = move_and_collide(ahead, true)
		_go(_outside(global_position, global_position + (ahead if hit == null else hit.get_travel())), run)
	elif not moving and _asked:
		_asked = false
		_go(global_position, run)
	elif not moving and me.path.is_empty() and not me.activity.has("verb"):
		var off: float = Vector2(me.pos.x - global_position.x, me.pos.z - global_position.z).length()
		if off > float(_body().rest_gap_m) and off < 0.6:
			global_position = global_position.lerp(Vector3(me.pos.x, 0, me.pos.z), 1.0 - exp(-delta * 4.0))


func _go(to: Vector3, run: bool) -> void:
	var r: Dictionary = World.ask(&"move_to", {"pos": _round_corner(World.me().pos, to), "run": run})
	if not r.ok:
		told.emit(Words.no(&"move_to", r.why))


## The simulation is right. Small gaps are the time between its ticks; bigger ones are closed smoothly.
func _keep_to(me: Person, fast: float, delta: float) -> void:
	var b: Dictionary = _body()
	var gap: Vector3 = Vector3(me.pos.x - global_position.x, 0, me.pos.z - global_position.z)
	if gap.length() > float(b.carry_off_m):
		stand_where_i_am()
		return
	var spare: float = gap.length() - float(b.pull_from_m) - fast * 0.25
	if spare > 0.0:
		move_and_collide(gap.normalized() * spare * minf(delta * float(b.pull), 1.0))
		global_position.y = 0.0


## People have room around them: walking into somebody slides round them.
func _elbow_room(me: Person) -> Vector3:
	var out: Vector3 = Vector3.ZERO
	var room: float = float(_body().elbow_room_m)
	for id: int in town.people.views:
		var p: Person = World.sim.person(id)
		if id == me.id or not p.is_awake():
			continue
		var away: Vector3 = global_position - town.people.views[id].at()
		away.y = 0.0
		if away.length() < room:
			out += (away.normalized() if away.length() > 0.02 else Vector3.RIGHT) * (room - away.length()) * 6.0
	return out.limit_length(1.6)


## Asleep, fainted, nursed or sitting: the body is where the simulation has it.
func _stay(me: Person, wish: Vector3, delta: float) -> void:
	velocity = Vector3.ZERO
	_asked = false
	var gap: Vector3 = Vector3(me.pos.x, 0, me.pos.z) - global_position
	global_position += gap if gap.length() > 2.5 else gap * (1.0 - exp(-delta * 5.0))
	if wish != Vector3.ZERO and not _was_still:
		told.emit({"sleep": Words.NOTHING.asleep, "faint": Words.NOTHING.fainted, "nursed": Words.NOTHING.nursed}.get(me.activity.get("verb", ""), Words.NO.cannot))
	_was_still = wish != Vector3.ZERO


# --- Looking ---

func _process(delta: float) -> void:
	var me: Person = World.me()
	if me == null or town == null:
		return
	if listening and not World.paused:
		var l: Dictionary = Data.dict("play").look
		var v: Vector2 = Input.get_vector("look_left", "look_right", "look_up", "look_down", float(l.pad_dead))
		if v != Vector2.ZERO:
			_turn(v * deg_to_rad(float(l.pad_deg_per_s)) * delta)
	var verb: String = me.activity.get("verb", "")
	var low: float = 0.85 if verb in ["sleep", "faint", "nursed"] else (0.4 if me.activity.get("kind", "") == "sit" else 0.0)
	_low = lerpf(_low, low, 1.0 - exp(-delta * 3.0))
	var feet: Vector3 = global_position
	if me.place == "pond":
		feet.y = view().position.y if view() != null else 0.0
	camera.follow(feet, _low, delta)
	var body: PersonView = view()
	if body != null:
		body.drive(global_position, _yaw)
		body.visible = not body.away and camera.gap > float(Data.dict("play").camera.see_through_below)
	if not World.paused:
		_fill(delta)
	_look_in -= delta
	if _look_in <= 0.0:
		_look_in = float(Data.dict("play").reach.every_s)
		look()


## Finds what is in front and what the hands could do with it.
func look() -> void:
	target = Reach.find(town, World.me(), camera.eye.global_position, camera.ahead())
	if held_id != 0 and held() == null:
		held_id = 0
	acts = Acts.of(World.me(), target, held())
	_mark()


## The thing in front gets an outline, so that small things can be told from the shelf.
func _mark() -> void:
	var v: ThingView = town.things.views.get(target.id) if target.get("type", "") == "item" else null
	if v != null:
		ThingView.outline_from(camera.eye.global_position.distance_to(v.middle()))
	if v == _marked:
		return
	if is_instance_valid(_marked):
		_marked.mark(false)
	if v != null:
		v.mark(true)
	_marked = v


func _turn(by: Vector2) -> void:
	by *= float(Settings.get_value("mouse"))
	if Settings.get_value("invert"):
		by.y = -by.y
	camera.turn(by)


func _unhandled_input(e: InputEvent) -> void:
	if not listening or World.paused or town == null:
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_turn((e as InputEventMouseMotion).relative * float(Data.dict("play").look.mouse))
	elif e is InputEventKey and e.is_pressed() and not e.is_echo() and (e as InputEventKey).physical_keycode in range(KEY_1, KEY_9 + 1):
		pick((e as InputEventKey).physical_keycode - KEY_1)
	elif e.is_echo():
		return
	elif e.is_action_pressed("act"):
		do_act("act")
	elif e.is_action_pressed("other"):
		do_act("other")
	elif e.is_action_pressed("down"):
		put_down()
	elif e.is_action_pressed("talk"):
		wants_talk.emit(int(target.id) if target.get("type", "") == "person" else 0)
	elif e.is_action_pressed("next"):
		step_pick(1)
	elif e.is_action_pressed("before"):
		step_pick(-1)


# --- Hands ---

func pick(slot: int) -> void:
	var all: Array[Item] = carried()
	if slot >= all.size():
		told.emit(Words.NOTHING.slot)
		return
	held_id = 0 if all[slot].id == held_id else all[slot].id
	look()


func step_pick(by: int) -> void:
	var ids: Array[int] = [0]
	for i: Item in carried():
		ids.append(i.id)
	if ids.size() == 1:
		told.emit(Words.NOTHING.hand)
		return
	held_id = ids[posmod(ids.find(held_id) + by, ids.size())]
	look()


## Does what one of the two action keys stands for right now. Always says why when nothing happens.
func do_act(key: String) -> Dictionary:
	look()
	var a: Dictionary = acts.get(key, {})
	if key == "act" and target.get("far", false):
		told.emit(Words.NO.too_far)
		return {"ok": false, "why": "too_far"}
	if a.is_empty():
		var why: String = Words.NOTHING.front if key == "act" and target.is_empty() else (Words.NOTHING.hand if held() == null else (Words.NOTHING.eat if key == "other" else Words.NOTHING.front))
		told.emit(why)
		return {"ok": false, "why": why}
	if a.has("no"):
		told.emit(a.no)
		return {"ok": false, "why": a.no}
	if target.has("at") and World.me().is_awake():
		var to: Vector3 = target.at - global_position
		if Vector2(to.x, to.z).length() > 0.2:
			_yaw = atan2(to.x, to.z)
	if a.has("own"):
		match a.own:
			"talk": wants_talk.emit(int(target.id))
			"kitchen": wants_kitchen.emit(String(target.id))
			"door": _door()
		return {"ok": true, "why": ""}
	if a.has("hold"):
		_fills = a
		_fill_in = 0.0
		return _fill(0.0)
	return _ask(a.verb, a.args, a.get("who", ""))


func filling() -> bool:
	return not _fills.is_empty()


## Water runs while the key is held and the tap is in front, a little at a time.
func _fill(delta: float) -> Dictionary:
	if _fills.is_empty():
		return {}
	var f: Dictionary = Data.dict("play").fill
	if not listening or not Input.is_action_pressed("act") or String(target.get("id", "")) != _fills.args.object:
		_fills = {}
		return {}
	_fill_in -= delta
	if _fill_in > 0.0:
		return {}
	_fill_in += float(f.every_s)
	var args: Dictionary = (_fills.args as Dictionary).duplicate()
	args.set = float(f.ml_per_s) * float(f.every_s)
	var r: Dictionary = _ask(&"use", args, "")
	if not r.ok:
		_fills = {}
	return r


func put_down() -> Dictionary:
	var i: Item = held()
	if i == null:
		var hands: Array[Item] = World.sim.carried(World.player_id, "hands")
		if hands.is_empty():
			told.emit(Words.NOTHING.hand)
			return {"ok": false, "why": "not_carrying"}
		i = hands[0]
	var me: Person = World.me()
	var at: Vector3 = me.pos + Vector3(sin(_yaw), 0, cos(_yaw)) * 0.45
	if World.sim.map.place_at(at) != me.place or not World.sim.map.can_stand(at):
		at = me.pos
	return _ask(&"put", {"item": i.id, "pos": at}, "")


func _ask(verb: StringName, args: Dictionary, who: String) -> Dictionary:
	var r: Dictionary = World.ask(verb, args)
	if not r.ok and verb == &"take" and r.why in ["hands_full", "too_heavy"]:  # then into the bag
		var again: Dictionary = args.duplicate()
		again.slot = "bag"
		var bag: Dictionary = World.ask(verb, again)
		if bag.ok:
			r = bag
	if not r.ok:
		var other: Person = World.sim.person(int(args.get("eater", args.get("drinker", 0))))
		var asleep: bool = r.why == "refused" and other != null and other.activity.get("verb", "") == "sleep"
		told.emit(Words.ASLEEP % other.name if asleep else Words.no(verb, r.why, who))
		return r
	var body: PersonView = view()
	match verb:
		&"take":
			held_id = int(r.data.item)  # what was taken last is the picked thing, in the hands or the bag
		&"use":
			if args.get("item", 0) == held_id and String(args.object).ends_with("stove"):
				held_id = 0
			if String(args.object).ends_with("tap") or String(args.object).ends_with("well"):
				town.fixtures.run_tap_near(World.me())
				body.moment("wash", 1.5)
			else:
				body.moment("take", 0.6)
		&"cook":
			body.moment("stir" if args.op == "stir" else ("chop" if args.op == "cut" else "take"), 1.4)
	town.things.sync()
	look()
	return r


## Holds the door open, or lets it fall shut.
func _door() -> void:
	var d: Dictionary = town.doors.main_of(target.place)
	if not d.is_empty():
		d.kept = not d.kept
		told.emit(Words.DOOR_KEPT if d.kept else Words.DOOR_FREE)


## Turns body and eye towards a point. For pictures and tests.
func face(at: Vector3, pitch: float = -0.12) -> void:
	var to: Vector3 = at - global_position
	_yaw = atan2(to.x, to.z)
	camera.yaw = _yaw + PI
	camera.pitch = pitch
	camera.follow(global_position, _low, 0.0, true)
