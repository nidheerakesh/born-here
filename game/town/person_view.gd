class_name PersonView extends Node3D
## Turns what the simulation says about one person into calls on a body, and nothing else.
## To change the body for the finished people, change make_body() and choices(): this is the only file that names it.

## Clips for the `gesture` verb. The short ones run over whatever else the body does.
const GESTURES: Dictionary = {"wave": "wave", "point": "point", "hug": "hug", "bow": "bow", "laugh": "laugh", "cry": "cry"}
const SHORT: Array[String] = ["nod", "shake_head"]
const JOBS: Dictionary = {"farm_hand": "work_farm", "shopkeeper": "work_shop", "clinic_assistant": "work_clinic", "tea_stall_cook": "work_tea"}
## Nothing else is done with the arms meanwhile.
const LYING: Array[String] = ["sleep", "faint", "swim"]
const TWO_HANDS: Array[String] = ["pot", "steam", "basket", "board"]

var person: Person
var body: StandIn
## True while another view draws this person, as the kitchen does with the hands.
var away: bool = false:
	set(on):
		away = on
		visible = not on
## What was last asked of the body because of the simulation, and moments that pass.
var _state: String = ""
var _clip: String = ""
var _moment: String = ""
var _moment_left: float = 0.0
var _town: Town
var _in_hands: Dictionary[String, int] = {}
var _check: float = 0.0


static func make_body() -> StandIn:
	return StandIn.new()


## What can be picked for a look: {"tone": [values], "hair": [names], ...}.
static func choices(age: float, sex: String) -> Dictionary:
	return StandIn.choices(age, sex)


## The look of somebody of the same blood.
static func relative(look: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	if look.has("tone"):
		out.tone = clampf(float(look.tone) + 0.05, 0.0, 1.0)
	if look.has("face"):
		out.face = look.face
	return out


func setup(town: Town, p: Person, look: Dictionary = {}) -> void:
	_town = town
	person = p
	name = "Person%d" % p.id
	body = make_body()
	add_child(body)
	body.setup(p, look)


## For the player, whose body goes with the keys and not with the last tick.
func drive(at: Vector3, yaw: float) -> void:
	body.driven = true
	body.place(at, yaw)


## {skin, cloth} of the hands and sleeves.
func hand_colours() -> Dictionary:
	return body.hand_colours


func at() -> Vector3:
	return body.global_position


## Where words over the head begin.
func top() -> Vector3:
	return body.spot("top")


func chest() -> Vector3:
	return body.spot("chest")


func say(seconds: float, to: PersonView) -> void:
	body.say_mouth(seconds)
	if to != null:
		body.look_at_thing(to.top())
	if _state == "" and _moment == "":
		moment("talk", seconds)


## A thing the body does once and is done with.
func moment(clip: String, seconds: float, targets: Dictionary = {}) -> void:
	if _clip in LYING:
		return
	_moment = clip
	_moment_left = seconds
	body.do_action(clip, targets)


func gesture(kind: String, to: PersonView) -> void:
	if kind in SHORT:
		body.react(kind)
	elif GESTURES.has(kind):
		moment(GESTURES[kind], 2.4, {"person": to.body} if to != null else {})
	if to != null:
		body.look_at_thing(to.top())


func _process(delta: float) -> void:
	if person == null:
		return
	position.y = lerpf(position.y, _town.land(person.pos), 1.0 - exp(-delta * 10.0)) if person.place == "pond" else 0.0
	if _moment != "":
		_moment_left -= delta
		if _moment_left <= 0.0 or body.speed > 0.6 and _moment not in ["talk", "wave"]:
			_moment = ""
			body.look_at_thing(null)
			_state = "?"
	_check -= delta
	if _check > 0.0:
		return
	_check = 0.1
	var now: Dictionary = _doing()
	_clip = now.clip
	_hands()
	if _clip in LYING and _moment != "":
		_moment = ""
		_state = "?"
	var key: String = String(now.clip) + str(now.targets.get("bed", now.targets.get("seat", "")))
	if key != _state and _moment == "":
		_state = key if now.clip != "" else ""
		if now.clip == "":
			body.stop_action()
		else:
			body.do_action(now.clip, now.targets)


## {clip, targets} for what the simulation says this person is busy with.
func _doing() -> Dictionary:
	var a: Dictionary = person.activity
	if not person.alive:
		return {"clip": "faint", "targets": {}}
	match a.get("verb", ""):
		"sleep", "faint", "nursed":
			var bed: String = a.get("bed", "clinic/bed_1" if a.verb == "nursed" else "")
			var targets: Dictionary = {}
			if bed != "":
				targets = {"bed": _town.mark(bed.get_slice("/", 0), bed.get_slice("/", 1) + "_lie", World.sim.map.fixtures[bed].pos), "yaw": -PI * 0.5 if not bed.begins_with("clinic") else PI * 0.5}
			return {"clip": "faint" if a.verb == "faint" and bed == "" else "sleep", "targets": targets}
		"work":
			return {"clip": JOBS.get(person.job, "work_shop"), "targets": {}}
		"play":
			return _play(a)
	if body.speed < 0.2 and (World.sim.system(&"npc") as Object).call("doing", person) == "cook" and _at_stove():
		return {"clip": "stir", "targets": {}}
	return {"clip": "", "targets": {}}


func _play(a: Dictionary) -> Dictionary:
	var f: String = a.get("object", "")
	match a.kind:
		"sit":
			var place: String = f.get_slice("/", 0)
			var seat: Vector3 = _town.mark(place, f.get_slice("/", 1) + "_sit", World.sim.map.fixtures[f].pos + Vector3.UP * 0.45)
			var n: int = 0
			for o: Person in World.sim.living():
				if o.id < person.id and o.activity.get("object", "") == f:
					n += 1
			var middle: Vector3 = World.sim.map.centre(place)
			var yaw: float = 0.0 if middle.z > seat.z else PI
			return {"clip": "sit", "targets": {"seat": seat + Vector3([0.0, 0.5, -0.5][n % 3], 0, 0), "yaw": yaw}}
		"music": return {"clip": "guitar_stand", "targets": {}}
		"swim":
			return {"clip": "swim", "targets": {"bed": _town.mark("pond", "swim") + Vector3((person.id % 5 - 2) * 1.2, -0.12, (person.id % 3 - 1) * 1.5), "yaw": float(person.id)}}
		"fish": return {"clip": "fish_wait", "targets": {}}
		"ball": return {"clip": "kick", "targets": {}}
	return {"clip": "", "targets": {}}


func _at_stove() -> bool:
	return World.sim.map.fixtures.has(person.home + "/stove") and World.sim.near(person, World.sim.map.fixtures[person.home + "/stove"].pos, 1.6)


## Shows what the simulation says is in the hands: one big thing between them, or one in each.
func _hands() -> void:
	var want: Dictionary[String, Item] = {}
	var held: Array[Item] = []
	if _clip not in LYING:  # laid aside meanwhile
		held = World.sim.carried(person.id, "hands")
	for i: Item in held:
		if i.kind in TWO_HANDS and want.is_empty():
			want["both"] = i
		elif not want.has("r") and not want.has("both"):
			want["r"] = i
		elif not want.has("l") and not want.has("both"):
			want["l"] = i
	for hand: String in _in_hands.keys():
		if not want.has(hand) or want[hand].id != _in_hands[hand]:
			var old: Node3D = body.release(hand)
			if old != null:
				old.queue_free()
			_in_hands.erase(hand)
	for hand: String in want:
		if not _in_hands.has(hand):
			body.hold(TownThings.in_hand(want[hand]), hand, "bowl" if want[hand].kind in ["bowl", "plate"] else "cup")
			_in_hands[hand] = want[hand].id
		else:
			var v: ThingView = _held(hand)
			if v != null:
				v.show_item(want[hand])


func _held(hand: String) -> ThingView:
	for v: Node in body.find_children("*", "Node3D", true, false):
		if v is ThingView and (v as ThingView).id == _in_hands[hand]:
			return v
	return null


## The ids of the things seen in this person's hands.
func holding() -> Array[int]:
	var out: Array[int] = []
	out.assign(_in_hands.values())
	return out
