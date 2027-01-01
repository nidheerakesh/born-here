class_name StandIn extends Node3D
## A simple doll that stands in for the finished people. It answers the same calls as their bodies
## (setup, do_action, stop_action, react, hold, release, say_mouth, look_at_thing, spot), so
## person_view.gd can change from one to the other. Made of plain shapes, moved by a few sums.

const TICK: float = 0.25
const BEHIND: float = 0.3
const THIGH: float = 0.40
const SHIN: float = 0.40
const TONES: Array[Color] = [Color(0.87, 0.70, 0.60), Color(0.83, 0.63, 0.50), Color(0.75, 0.54, 0.40), Color(0.65, 0.44, 0.31), Color(0.54, 0.35, 0.235), Color(0.43, 0.27, 0.175), Color(0.33, 0.20, 0.13), Color(0.25, 0.15, 0.10)]
const HAIRS: Array[Color] = [Color(0.03, 0.025, 0.02), Color(0.10, 0.065, 0.05), Color(0.20, 0.125, 0.08), Color(0.36, 0.18, 0.09), Color(0.50, 0.35, 0.21), Color(0.70, 0.55, 0.34)]
const TOPS: Array[Color] = [Color(0.80, 0.36, 0.26), Color(0.26, 0.45, 0.58), Color(0.93, 0.76, 0.42), Color(0.38, 0.52, 0.36), Color(0.56, 0.40, 0.60), Color(0.90, 0.88, 0.80), Color(0.24, 0.28, 0.42), Color(0.76, 0.52, 0.44)]
const LOWS: Array[Color] = [Color(0.24, 0.32, 0.46), Color(0.42, 0.35, 0.28), Color(0.30, 0.31, 0.34), Color(0.52, 0.46, 0.36)]
const KINDS: Dictionary = {"f": ["bob", "long", "bun", "tail", "short", "curls"], "m": ["short", "crop", "curls", "swept", "bun"]}

var person: Person
## True when somebody else says every frame where this body is (the player).
var driven: bool = false
## Metres per second over the ground.
var speed: float = 0.0
## {skin, cloth} of the hands and sleeves, for a closer view of them.
var hand_colours: Dictionary = {}
var action: String = ""

var _hips: Node3D = Node3D.new()
var _chest: Node3D = Node3D.new()
var _head: Node3D = Node3D.new()
var _legs: Array[Node3D] = []
var _shins: Array[Node3D] = []
var _feet: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _elbows: Array[Node3D] = []
var _hands: Array[Node3D] = []
var _eyes: Array[MeshInstance3D] = []
var _mouth: MeshInstance3D
var _between: Node3D = Node3D.new()
var _held: Dictionary[String, Node3D] = {}
var _targets: Dictionary = {}
var _trail: Array[Dictionary] = []
var _clock: float = 0.0
var _cycle: float = 0.0
var _go: float = 0.0
var _pose: Dictionary = {}
var _talk: float = 0.0
var _react: String = ""
var _react_t: float = 0.0
var _act_t: float = 0.0
var _look_at: Variant = null
var _blink: float = 3.0
var _size: float = 1.0
var _lie: float = 0.0
var _was: Vector3
var _next_sign: float = 4.0

static var _meshes: Dictionary = {}
static var _paints: Dictionary = {}


## What can be picked on the "make yourself" screen, in the same words as the finished people.
static func choices(_age: float, sex: String) -> Dictionary:
	return {"face": range(4), "tone": _steps(TONES.size()), "hair": KINDS[sex], "hair_colour": _steps(HAIRS.size()), "outfit": range(8)}


static func _steps(n: int) -> Array[float]:
	var out: Array[float] = []
	for i: int in n:
		out.append(float(i) / float(n - 1))
	return out


func setup(p: Person, chosen: Dictionary = {}) -> void:
	person = p
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash("doll %d" % p.id)
	var look: Dictionary = {"face": rng.randi() % 4, "tone": rng.randf(), "hair": KINDS[p.sex][rng.randi() % (KINDS[p.sex] as Array).size()], "hair_colour": rng.randf() * 0.7, "outfit": rng.randi() % 8}
	look.merge(chosen, true)
	if p.age > 55.0 and not chosen.has("hair_colour"):
		look.hair_colour = -1.0
	_size = (0.74 if p.age < 14.0 else (0.96 if p.sex == "f" else 1.02)) * rng.randf_range(0.97, 1.03)
	_build(look, 1.0 + rng.randf_range(-0.06, 0.16))
	_blink = rng.randf() * 4.0
	_cycle = rng.randf()
	position = p.pos
	rotation.y = p.facing
	_was = p.pos
	_trail = [{"at": 0.0, "pos": p.pos}]


# --- What others call ---

func do_action(what: String, targets: Dictionary = {}, _from: float = -1.0) -> bool:
	if action != what:
		_act_t = 0.0
	action = what
	_targets = targets
	return true


func stop_action() -> void:
	action = ""
	_targets = {}


func react(what: String) -> bool:
	_react = what
	_react_t = 0.0
	return true


func hold(thing: Node3D, hand: String = "r", _how: String = "cup") -> void:
	release(hand)
	var at: Node3D = _between if hand == "both" else _hands[0 if hand == "l" else 1]
	if thing.get_parent() != null:
		thing.get_parent().remove_child(thing)
	at.add_child(thing)
	thing.transform = Transform3D(Basis(), Vector3.ZERO if hand == "both" else Vector3(0, -0.05, 0.05))
	_held[hand] = thing


func release(hand: String) -> Node3D:
	var thing: Node3D = _held.get(hand)
	_held.erase(hand)
	if thing == null or not is_instance_valid(thing):
		return null
	thing.get_parent().remove_child(thing)
	return thing


func say_mouth(seconds: float) -> void:
	_talk = seconds


func look_at_thing(what: Variant) -> void:
	_look_at = what


func spot(what: String) -> Vector3:
	match what:
		"mouth", "eyes": return _head.global_position + Vector3.UP * 0.12
		"top": return _head.global_position + Vector3.UP * 0.36 * _size
		"hand_l": return _hands[0].global_position
		"hand_r": return _hands[1].global_position
	return _chest.global_position + Vector3.UP * 0.25


## Stands exactly there. Used every frame for the player, who may not lag behind the keys.
func place(at: Vector3, yaw: float) -> void:
	position = at
	rotation.y = yaw


# --- Every frame ---

func _process(delta: float) -> void:
	if person == null or delta <= 0.0:
		return
	_clock += delta
	_act_t += delta
	if not driven:
		_follow(delta)
	var now: float = Vector2(position.x - _was.x, position.z - _was.z).length() / delta
	_was = position
	speed = lerpf(speed, minf(now, 6.0), 1.0 - exp(-delta * 14.0))
	if driven and _targets.has("yaw"):
		rotation.y = _targets.yaw
	_signs(delta)
	_move(delta)


## What illness makes the body do.
func _signs(delta: float) -> void:
	_next_sign -= delta
	if _next_sign > 0.0 or action in ["sleep", "faint"]:
		return
	_next_sign = randf_range(6.0, 15.0)
	for c: Dictionary in person.conditions:
		if float(c.get("severity", 0.0)) < 8.0:
			continue
		for sign_seen: String in c.get("signs", []):
			if sign_seen in ["cough", "wince"]:
				react(sign_seen)
				return


## A moment behind the simulation, so that its four steps a second join into one even walk.
func _follow(delta: float) -> void:
	var last: Dictionary = _trail.back()
	if not person.pos.is_equal_approx(last.pos):
		if person.pos.distance_to(last.pos) > 6.0:  # carried off somewhere, not walked
			_trail = [{"at": _clock, "pos": person.pos}]
			_was = person.pos
		else:
			var due: float = float(last.at) + TICK
			if _clock - due > TICK * 0.5:  # setting off after a rest
				_trail.append({"at": _clock - TICK, "pos": last.pos})
				due = _clock
			_trail.append({"at": due if absf(_clock - due) < TICK * 0.5 else _clock, "pos": person.pos})
	var at: float = _clock - BEHIND
	while _trail.size() > 2 and float(_trail[1].at) <= at:
		_trail.pop_front()
	var here: Vector3 = _trail[0].pos
	if _trail.size() > 1:
		var w: float = (at - float(_trail[0].at)) / maxf(float(_trail[1].at) - float(_trail[0].at), 0.01)
		here = here.lerp(_trail[1].pos, clampf(w, 0.0, 1.0))
	position = here
	rotation.y = lerp_angle(rotation.y, float(_targets.get("yaw", person.facing)), 1.0 - exp(-delta * 9.0))


func _move(delta: float) -> void:
	var e: float = 1.0 - exp(-delta * 9.0)
	_go = lerpf(_go, clampf(speed / 0.5, 0.0, 1.0), e)
	var run: float = smoothstep(1.9, 3.0, speed)
	var stride: float = lerpf(1.2, 2.3, run) * clampf(speed / lerpf(1.4, 3.6, run), 0.55, 1.15) * _size
	_cycle = fposmod(_cycle + speed * delta / maxf(stride, 0.3), 1.0)
	var lying: bool = action in ["sleep", "faint", "lie_down", "swim"]
	_lie = move_toward(_lie, 1.0 if lying else 0.0, delta * 1.4)
	var want: Dictionary = _wanted(run)
	for k: String in want:
		_pose[k] = lerpf(float(_pose.get(k, want[k])), float(want[k]), e)
	var sit: float = _pose.sit
	var bob: float = (absf(sin(_cycle * TAU)) * lerpf(0.025, 0.06, run) - 0.045) * _go
	_hips.position = Vector3(0, 0.80 - 0.36 * sit + bob, 0)
	_hips.rotation = Vector3(0, sin(_cycle * TAU) * 0.10 * _go, 0)
	_legs_go(run, sit)
	_chest.rotation = Vector3(float(_pose.lean) + sin(_clock * 1.6) * 0.012, -sin(_cycle * TAU) * 0.16 * _go, 0)
	var swing: float = sin(_cycle * TAU) * _go * lerpf(0.45, 0.85, run) * float(_pose.free)
	for i: int in 2:
		var s: float = -1.0 if i == 0 else 1.0
		var up: float = float(_pose.arm_l if i == 0 else _pose.arm_r)
		var bend: float = float(_pose.elbow_l if i == 0 else _pose.elbow_r)
		_arms[i].rotation = Vector3(-up + swing * s, 0, s * float(_pose.apart))
		_elbows[i].rotation.x = -(bend + run * 1.1 * _go * float(_pose.free))
	_between.global_position = (_hands[0].global_position + _hands[1].global_position) * 0.5 - Vector3.UP * 0.02
	_between.global_rotation = Vector3(0, global_rotation.y, 0)
	_face(delta)
	_lay()


func _legs_go(run: float, sit: float) -> void:
	var stance: float = lerpf(0.60, 0.40, run)
	var reach: float = lerpf(0.36, 0.42, run) * _go * clampf(speed / 1.2, 0.3, 1.0)
	for i: int in 2:
		var c: float = fposmod(_cycle + 0.5 * i, 1.0)
		var z: float
		var y: float = 0.0
		if c < stance:  # on the ground: goes back exactly as fast as the body goes on
			z = lerpf(reach, -reach, c / stance)
		else:
			var w: float = (c - stance) / (1.0 - stance)
			z = lerpf(-reach, reach, smoothstep(0.0, 1.0, w))
			y = sin(w * PI) * lerpf(0.09, 0.24, run) * _go
		z = lerpf(z, 0.42, sit)
		var down: float = _hips.position.y - 0.06 - y
		var far: float = clampf(sqrt(z * z + down * down), 0.2, THIGH + SHIN - 0.002)
		var a: float = atan2(z, down)
		var b: float = acos(clampf((THIGH * THIGH + far * far - SHIN * SHIN) / (2.0 * THIGH * far), -1.0, 1.0))
		var knee: float = PI - acos(clampf((THIGH * THIGH + SHIN * SHIN - far * far) / (2.0 * THIGH * SHIN), -1.0, 1.0))
		_legs[i].rotation.x = -(a + b)
		_shins[i].rotation.x = knee
		_feet[i].rotation.x = (a + b) - knee + (0.35 * y / 0.1 if y > 0.0 and c < 0.8 else 0.0) * _go


## The pose for what the body is doing. Angles in radians, arms forward are positive.
func _wanted(run: float) -> Dictionary:
	var w: Dictionary = {"arm_l": 0.05, "arm_r": 0.05, "elbow_l": 0.18, "elbow_r": 0.18, "apart": 0.09, "lean": lerpf(0.02, 0.14, run) * _go, "free": 1.0, "sit": 0.0, "nod": 0.0}
	var t: float = _act_t
	if _held.has("both"):
		w.merge({"arm_l": 0.55, "arm_r": 0.55, "elbow_l": 1.0, "elbow_r": 1.0, "apart": -0.10, "free": 0.0}, true)
	elif _held.has("r"):
		w.merge({"arm_r": 0.35, "elbow_r": 1.0}, true)
	if _held.has("l"):
		w.merge({"arm_l": 0.35, "elbow_l": 1.0}, true)
	match action:
		"sit", "sit_talk": w.merge({"sit": 1.0, "arm_l": 0.6, "arm_r": 0.6, "elbow_l": 0.5, "elbow_r": 0.5}, true)
		"guitar_stand": w.merge({"arm_l": 0.7, "arm_r": 0.45, "elbow_l": 1.3, "elbow_r": 1.2 + sin(t * 9.0) * 0.15, "free": 0.0}, true)
		"work_farm": w.merge({"arm_l": 0.9 + sin(t * 2.6) * 0.5, "arm_r": 0.9 + sin(t * 2.6) * 0.5, "elbow_l": 0.5, "elbow_r": 0.5, "lean": 0.35 + sin(t * 2.6) * 0.15, "free": 0.0}, true)
		"work_shop", "work_clinic", "work_tea", "stir", "chop", "wash": w.merge({"arm_l": 0.6, "arm_r": 0.65 + sin(t * 3.0) * 0.12, "elbow_l": 0.9, "elbow_r": 0.8 + sin(t * 3.0 + 1.0) * 0.25, "lean": 0.12, "nod": 0.25}, true)
		"eat": w.merge({"arm_r": 0.8, "elbow_r": 1.5 + sin(t * 3.4) * 0.5}, true)
		"drink", "feed", "give", "take": w.merge({"arm_r": 1.1, "elbow_r": 0.9 if action != "give" else 0.3}, true)
		"pick_up", "put_down": w.merge({"lean": 0.7, "arm_r": 1.0, "elbow_r": 0.1}, true)
		"wave": w.merge({"arm_r": 2.6, "elbow_r": 0.5 + sin(t * 10.0) * 0.4}, true)
		"point": w.merge({"arm_r": 1.45, "elbow_r": 0.0}, true)
		"hug": w.merge({"arm_l": 1.3, "arm_r": 1.3, "elbow_l": 0.6, "elbow_r": 0.6}, true)
		"bow": w.merge({"lean": 0.6}, true)
		"cry", "mourn": w.merge({"nod": 0.5, "lean": 0.12}, true)
		"laugh": w.merge({"lean": -0.12 + sin(t * 16.0) * 0.03, "nod": -0.2}, true)
		"kick": w.merge({"lean": 0.1}, true)
		"swim": w.merge({"arm_l": 2.6 + sin(t * 3.0) * 0.6, "arm_r": 2.6 - sin(t * 3.0) * 0.6}, true)
		"fish_wait": w.merge({"arm_l": 0.8, "arm_r": 0.8, "elbow_l": 0.6, "elbow_r": 0.6, "free": 0.0}, true)
		"talk": w.merge({"arm_r": 0.35 + sin(t * 3.1) * 0.15, "elbow_r": 0.9 + sin(t * 4.3) * 0.35}, true)
	_react_t += get_process_delta_time()
	if _react != "" and _react_t < 1.6:
		var k: float = sin(minf(_react_t / 1.6, 1.0) * PI)
		match _react:
			"cough": w.merge({"lean": 0.28 * k + 0.08 * sin(_react_t * 22.0) * k, "arm_r": 1.0 * k, "elbow_r": 1.9 * k, "nod": 0.4 * k}, true)
			"wince": w.merge({"nod": 0.3 * k, "lean": 0.12 * k}, true)
			"nod": w.nod = 0.25 + 0.25 * sin(_react_t * 11.0)
	if float(person.needs.energy) < 25.0 or person.health < 45.0:
		w.lean = float(w.lean) + 0.13
		w.nod = float(w.nod) + 0.2
	return w


func _face(delta: float) -> void:
	_talk = maxf(_talk - delta, 0.0)
	_mouth.scale = Vector3(1.2, 0.25 + (absf(sin(_clock * 13.0)) * 0.6 if _talk > 0.0 else 0.0), 0.4)
	_blink -= delta
	if _blink < -0.13:
		_blink = randf_range(2.0, 6.0)
	var shut: bool = _blink < 0.0 or action in ["sleep", "faint"]
	for eye: MeshInstance3D in _eyes:
		eye.scale.y = 0.1 if shut else 1.15
	var turn: Vector2 = Vector2.ZERO
	if _look_at is Vector3 or (_look_at is Node3D and is_instance_valid(_look_at)):
		var to: Vector3 = _chest.to_local(_look_at if _look_at is Vector3 else (_look_at as Node3D).global_position)
		turn = Vector2(clampf(atan2(to.x, to.z), -1.0, 1.0), 0.0) if to.z > -0.3 else Vector2.ZERO
	_head.rotation.y = lerpf(_head.rotation.y, turn.x, 1.0 - exp(-delta * 6.0))
	var shake: float = sin(_react_t * 12.0) * 0.35 if _react == "shake_head" and _react_t < 1.4 else 0.0
	_head.rotation = Vector3(float(_pose.nod), _head.rotation.y + shake * 0.3, 0)


## Lying down turns the whole doll onto its back, on the bed when there is one.
func _lay() -> void:
	var w: float = smoothstep(0.0, 1.0, _lie)
	var bed: Variant = _targets.get("bed", _targets.get("seat"))
	var at: Vector3 = Vector3.ZERO
	var turn: Basis = Basis()
	if w > 0.0:
		turn = Basis(Vector3.RIGHT, -PI * 0.5 * w)
		at = Vector3(0, 0.14, 0.75) * w
		if bed is Vector3:
			var mid: Vector3 = to_local(bed)
			at = (mid + Vector3(0, 0.13, 0.8 * _size)) * w
	elif bed is Vector3 and float(_pose.sit) > 0.05:
		at = to_local(bed) * float(_pose.sit)
		at.y = to_local(bed).y * float(_pose.sit) - 0.44 * float(_pose.sit) * _size + 0.02
		at.z -= 0.1 * float(_pose.sit)
	var top: Node3D = _hips.get_parent()
	top.transform = Transform3D(turn.scaled(Vector3.ONE * _size), at)


# --- Making the doll ---

func _build(look: Dictionary, wide: float) -> void:
	var top: Node3D = Node3D.new()
	add_child(top)
	top.scale = Vector3.ONE * _size
	top.add_child(_hips)
	_hips.add_child(_chest)
	_chest.position.y = 0.08
	var skin: Color = _along(TONES, float(look.tone))
	var hair: Color = Color(0.62, 0.61, 0.60) if float(look.hair_colour) < 0.0 else _along(HAIRS, float(look.hair_colour))
	var n: int = int(look.outfit)
	var shirt: Color = TOPS[n % TOPS.size()]
	var low: Color = LOWS[(n * 3 + 1) % LOWS.size()]
	hand_colours = {"skin": skin, "cloth": shirt}
	var skirt: bool = person.sex == "f" and n % 3 == 1
	_add(_hips, _ball(0.155), low if not skirt else shirt, Vector3(0, 0.0, 0), Vector3(1.05 * wide, 0.8, 0.85))
	if skirt:
		_add(_hips, _cone(0.15, 0.25, 0.36), shirt, Vector3(0, -0.15, 0), Vector3(wide, 1, 0.9))
	_add(_chest, _pill(0.165, 0.52), shirt, Vector3(0, 0.20, 0), Vector3(1.05 * wide, 1.0, 0.80 * wide))
	_add(_chest, _pill(0.055, 0.2), skin, Vector3(0, 0.49, 0.0))
	_head.position = Vector3(0, 0.55, 0.01)
	_chest.add_child(_head)
	var f: int = int(look.face) if (look.face is int or look.face is float) else 0
	var head: Vector3 = [Vector3(1.0, 1.06, 1.0), Vector3(1.05, 1.0, 1.02), Vector3(0.95, 1.12, 1.0), Vector3(1.0, 1.02, 1.0)][f % 4]
	_add(_head, _ball(0.150), skin, Vector3(0, 0.13, 0), head)
	_add(_head, _ball(0.024), skin.darkened(0.06), Vector3(0, 0.105, 0.150), Vector3([1.0, 1.25, 0.85, 1.1][f % 4], 0.95, 1.0))
	for s: float in [-1.0, 1.0]:
		_add(_head, _ball(0.030), skin.darkened(0.05), Vector3(0.147 * s, 0.12, 0.0), Vector3(0.5, 1, 0.8))
		_eyes.append(_add(_head, _ball(0.030), Color(0.97, 0.96, 0.94), Vector3(0.056 * s, 0.142, 0.122), Vector3(1, 1.15, 0.6)))
		_eyes.append(_add(_head, _ball(0.018), Color(0.12, 0.08, 0.06), Vector3(0.054 * s, 0.142, 0.136), Vector3(1, 1.2, 0.5), 0.15))
		_add(_head, _ball(0.030), hair, Vector3(0.056 * s, 0.192, 0.127), Vector3(1.15, 0.24, 0.5))
	_mouth = _add(_head, _ball(0.024), Color(0.55, 0.22, 0.18), Vector3(0, 0.055, 0.137), Vector3(1.2, 0.25, 0.4))
	_hair(String(look.hair), hair)
	for i: int in 2:
		var s: float = -1.0 if i == 0 else 1.0
		var leg: Node3D = _pivot(_hips, Vector3(0.082 * s, -0.02, 0))
		_add(leg, _pill(0.072, THIGH + 0.1), low if not skirt else skin, Vector3(0, -THIGH * 0.5, 0))
		var shin: Node3D = _pivot(leg, Vector3(0, -THIGH, 0))
		_add(shin, _pill(0.056, SHIN + 0.06), low if not skirt else skin, Vector3(0, -SHIN * 0.5, 0))
		var foot: Node3D = _pivot(shin, Vector3(0, -SHIN, 0))
		_add(foot, _ball(0.075), Color(0.30, 0.20, 0.15), Vector3(0, -0.005, 0.045), Vector3(0.75, 0.62, 1.45))
		_legs.append(leg)
		_shins.append(shin)
		_feet.append(foot)
		var arm: Node3D = _pivot(_chest, Vector3(0.185 * wide * s, 0.40, 0))
		_add(arm, _pill(0.052, 0.31), shirt, Vector3(0, -0.12, 0))
		var elbow: Node3D = _pivot(arm, Vector3(0, -0.25, 0))
		_add(elbow, _pill(0.043, 0.28), skin if n % 2 == 0 else shirt, Vector3(0, -0.11, 0))
		_add(elbow, _ball(0.052), skin, Vector3(0, -0.26, 0), Vector3(0.8, 1.15, 0.95))
		_arms.append(arm)
		_elbows.append(elbow)
		_hands.append(_pivot(elbow, Vector3(0, -0.28, 0)))
	_chest.add_child(_between)


func _hair(kind: String, c: Color) -> void:
	_add(_head, _ball(0.160), c, Vector3(0, 0.165, -0.028), Vector3(1.03, 0.92, 1.0))
	match kind:
		"bob":
			_add(_head, _pill(0.10, 0.27), c, Vector3(0, 0.08, -0.075), Vector3(1.55, 1.0, 0.85))
		"long":
			_add(_head, _pill(0.10, 0.44), c, Vector3(0, -0.02, -0.085), Vector3(1.45, 1.0, 0.75))
		"bun":
			_add(_head, _ball(0.072), c, Vector3(0, 0.27, -0.12))
		"tail":
			_add(_head, _pill(0.048, 0.32), c, Vector3(0, 0.05, -0.195))
		"curls":
			for i: int in 7:
				var a: float = float(i) / 7.0 * TAU
				_add(_head, _ball(0.075), c, Vector3(cos(a) * 0.115, 0.20 + 0.03 * sin(a * 2.0), sin(a) * 0.115 - 0.045))
		"swept":
			_add(_head, _pill(0.055, 0.2), c, Vector3(0.03, 0.275, 0.05), Vector3(1.4, 0.8, 1.0))


func _pivot(parent: Node3D, at: Vector3) -> Node3D:
	var n: Node3D = Node3D.new()
	n.position = at
	parent.add_child(n)
	return n


static func _along(row: Array[Color], w: float) -> Color:
	var at: float = clampf(w, 0.0, 1.0) * (row.size() - 1)
	var i: int = mini(int(at), row.size() - 2)
	return row[i].lerp(row[i + 1], at - i)


func _add(parent: Node3D, mesh: Mesh, colour: Color, at: Vector3, size: Vector3 = Vector3.ONE, rough: float = 0.75) -> MeshInstance3D:
	var m: MeshInstance3D = MeshInstance3D.new()
	m.mesh = mesh
	m.position = at
	m.scale = size
	var key: String = "%s %s" % [colour.to_html(), rough]
	if not _paints.has(key):
		var p: StandardMaterial3D = StandardMaterial3D.new()
		p.albedo_color = colour
		p.roughness = rough
		_paints[key] = p
	m.material_override = _paints[key]
	parent.add_child(m)
	return m


static func _ball(r: float) -> Mesh:
	var key: String = "ball %.3f" % r
	if not _meshes.has(key):
		var m: SphereMesh = SphereMesh.new()
		m.radius = r
		m.height = r * 2.0
		m.radial_segments = 20 if r > 0.05 else 10
		m.rings = 10 if r > 0.05 else 5
		_meshes[key] = m
	return _meshes[key]


static func _pill(r: float, h: float) -> Mesh:
	var key: String = "pill %.3f %.3f" % [r, h]
	if not _meshes.has(key):
		var m: CapsuleMesh = CapsuleMesh.new()
		m.radius = r
		m.height = maxf(h, r * 2.0)
		m.radial_segments = 14
		m.rings = 4
		_meshes[key] = m
	return _meshes[key]


static func _cone(top: float, bottom: float, h: float) -> Mesh:
	var key: String = "cone %.3f %.3f" % [top, bottom]
	if not _meshes.has(key):
		var m: CylinderMesh = CylinderMesh.new()
		m.top_radius = top
		m.bottom_radius = bottom
		m.height = h
		m.radial_segments = 20
		m.rings = 1
		_meshes[key] = m
	return _meshes[key]
