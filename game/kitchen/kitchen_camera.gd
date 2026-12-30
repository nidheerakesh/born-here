class_name KitchenCamera extends Camera3D
## Leans in over the counter, looks a little to where the hand goes, and leans back out again.

var plan: CounterPlan
## Where it is along the worktop, and how close it leans in (0 to 1).
var along: float = 0.0
var closer: float = 0.0
## Where along the worktop it leans in to, and how far from the wall.
var focus: float = 0.0
var focus_in: float = 0.0
var look: Vector2 = Vector2(0.5, 0.5)
var on_way: float = 0.0
var _from: Transform3D
var _from_fov: float = 60.0
var _closer_now: float = 0.0
var _focus_now: float = 0.0
var _look_now: Vector2 = Vector2(0.5, 0.5)

static var _k: Dictionary = Data.dict("kitchen").look_at


func lean_in(the_plan: CounterPlan, x: float, from: Camera3D) -> void:
	plan = the_plan
	along = x
	near = 0.04
	far = 200.0
	fov = float(_k.fov)
	closer = 0.0
	_closer_now = 0.0
	focus = x
	_focus_now = x
	on_way = 0.0
	if from != null and from != self:
		_from = from.global_transform
		_from_fov = from.fov
	else:
		on_way = 1.0
	make_current()


func glide(to_x: float, delta: float) -> void:
	along = lerpf(along, to_x, 1.0 - exp(-float(_k.glide) * delta))
	_closer_now = lerpf(_closer_now, closer, 1.0 - exp(-5.0 * delta))
	_focus_now = lerpf(_focus_now, focus, 1.0 - exp(-5.0 * delta))
	_look_now = _look_now.lerp(look, 1.0 - exp(-3.5 * delta))
	on_way = minf(1.0, on_way + delta / float(_k.lean_s))
	_set_view()


## Jumps to where it is going.
func arrive(to_x: float) -> void:
	along = to_x
	_closer_now = closer
	_focus_now = focus
	_look_now = look
	on_way = 1.0
	_set_view()


func _set_view() -> void:
	var side: float = (_look_now.x - 0.5) * 2.0
	var x: float = mid()
	var aim: Vector3 = plan.spot(x + side * lerpf(0.26, 0.12, _closer_now), lerpf(float(_k.aim_in), focus_in, _closer_now))
	aim.y = float(_k.aim_y) + (plan.top_y - 0.9) + 0.06 * _closer_now
	var eye: Vector3 = plan.spot(x + side * 0.12, lerpf(float(_k.eye_out), float(_k.eye_out_close), _closer_now))
	eye.y = lerpf(float(_k.eye_y), float(_k.eye_y_close), _closer_now) + (plan.top_y - 0.9)
	eye = eye.lerp(aim, _closer_now * float(_k.closer_m))
	var t: Transform3D = Transform3D(Basis.IDENTITY, eye).looking_at(aim)
	# High up the screen means looking up to the shelf, low down means the near edge.
	var up: float = clampf((0.24 - _look_now.y) / 0.24, 0.0, 1.0) * (1.0 - _closer_now * 0.6)
	var down: float = clampf((_look_now.y - 0.8) / 0.2, 0.0, 1.0)
	t.basis = t.basis * Basis(Vector3.RIGHT, deg_to_rad(float(_k.up_deg) * up * up - 5.0 * down))
	if on_way < 1.0:
		var e: float = on_way * on_way * (3.0 - 2.0 * on_way)
		global_transform = _from.interpolate_with(t, e)
		fov = lerpf(_from_fov, float(_k.fov), e)
	else:
		global_transform = t
		fov = float(_k.fov)


## Where along the worktop it looks now.
func mid() -> float:
	return lerpf(along, _focus_now, _closer_now)
