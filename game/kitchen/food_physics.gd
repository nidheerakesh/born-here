class_name FoodPhysics extends RefCounted
## Real bodies for the bigger pieces, in a physics space of their own. Each vessel has its own corner there and
## never moves in it: carrying a pan moves the picture, tilting it turns the pull of the ground. So nothing can
## fall through a wall. Lengths are ten times life size, because small bodies shake otherwise.

const HAS_BODY: Array[String] = ["body", "egg", "fried", "ball"]

var space: RID
var _corners: Dictionary = {}
var _shapes: Dictionary = {}
var _all: Array[RID] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

static var _k: Dictionary = Data.dict("kitchen")
static var _p: Dictionary = _k.physics
static var _s: float = _p.scale


func start() -> void:
	space = PhysicsServer3D.space_create()
	PhysicsServer3D.space_set_active(space, true)
	PhysicsServer3D.area_set_param(space, PhysicsServer3D.AREA_PARAM_GRAVITY, 0.0)
	_rng.seed = 7


func stop(food: Dictionary[int, FoodPieces]) -> void:
	for f: FoodPieces in food.values():
		for p: FoodPieces.Piece in f.pieces:
			p.body = RID()
	for r: RID in _all:
		PhysicsServer3D.free_rid(r)
	_all.clear()
	_shapes.clear()
	_corners.clear()
	if space.is_valid():
		PhysicsServer3D.free_rid(space)
	space = RID()


## Gives new pieces a body and takes away those of pieces that went. Call when `f.changed` moved on.
func sync(id: int, f: FoodPieces) -> void:
	if not _corners.has(id):
		_corners[id] = {"x": float(_corners.size()) * float(_p.slot_m), "bodies": {}, "walls": _walls(f.shape, float(_corners.size()) * float(_p.slot_m))}
	var bodies: Dictionary = _corners[id].bodies
	var here: Dictionary = {}
	for p: FoodPieces.Piece in f.pieces:
		if p.form in HAS_BODY:
			here[p] = true
			if not p.body.is_valid() and not p.held:
				_embody(id, p)
			elif p.body.is_valid() and p.held:
				_drop(p.body)
				p.body = RID()
				bodies.erase(p)
	for p: FoodPieces.Piece in bodies.keys():
		if not here.has(p):
			_drop(bodies[p])
			p.body = RID()
			bodies.erase(p)


## Pushes and reads every body of a vessel. Returns how many are not at rest. `down` is the way things fall, seen from the vessel.
func step(id: int, f: FoodPieces, down: Vector3, boil: float, _delta: float) -> int:
	var moving: int = 0
	if not _corners.has(id):
		return 0
	var x: float = _corners[id].x
	var pull: float = float(_p.gravity) * _s
	var level: float = (f.shape.floor_y + float(f.mix.level)) * _s
	var wet: bool = float(f.mix.level) > 0.004
	var server: Object = PhysicsServer3D
	for p: FoodPieces.Piece in _corners[id].bodies:
		var asleep: bool = server.body_get_state(p.body, PhysicsServer3D.BODY_STATE_SLEEPING)
		if asleep and not wet and down.y < -0.999 and not p.awake:
			continue
		moving += 1
		var t: Transform3D = server.body_get_state(p.body, PhysicsServer3D.BODY_STATE_TRANSFORM)
		var at: Vector3 = Vector3(t.origin.x - x, t.origin.y, t.origin.z)
		p.at = at / _s
		p.turn = t.basis.get_rotation_quaternion()
		if p.at.y < -0.02 or not f.shape.over(p.at.x, p.at.z, 0.03) and down.y < -0.9:
			_put(p, x, f.shape.inside(Vector3(p.at.x, f.shape.rim_y(), p.at.z), 0.02))
			continue
		var r: float = _half_height(p) * _s
		var under: float = clampf((level - (at.y - r)) / (2.0 * r), 0.0, 1.0) if wet else 0.0
		var dense: float = float(_k.pieces[p.kind].dense) if _k.pieces.has(p.kind) else 1.05
		var force: Vector3 = down * pull * (1.0 - under / dense)
		if boil > 0.0 and under > 0.3:
			force += Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.4, 1.4), _rng.randf_range(-1, 1)) * boil * float(_p.boil_push) * _s
		if not asleep or absf(force.y) > pull * 0.03 and under > 0.0 or p.awake or down.y > -0.999:
			if asleep:
				server.body_set_state(p.body, PhysicsServer3D.BODY_STATE_SLEEPING, false)
			server.body_set_constant_force(p.body, force)
			var drag: float = lerpf(float(_p.drag), float(_p.water_drag), under)
			server.body_set_param(p.body, PhysicsServer3D.BODY_PARAM_LINEAR_DAMP, drag)
		p.awake = false
	return moving


## A spoon or knife passing through, in the vessel's own metres.
func push(id: int, at: Vector3, speed: Vector3, wide: float) -> void:
	if not _corners.has(id):
		return
	for p: FoodPieces.Piece in _corners[id].bodies:
		var off: Vector3 = Vector3(p.at.x - at.x, 0, p.at.z - at.z)
		var near: float = wide + _half_width(p)
		if off.length() < near:
			var by: Vector3 = (speed * 0.8 + off.normalized() * speed.length() * 0.45) * float(_p.stir_push) * _s
			PhysicsServer3D.body_set_state(p.body, PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY, by + Vector3.UP * 0.06 * _s)
			PhysicsServer3D.body_set_state(p.body, PhysicsServer3D.BODY_STATE_ANGULAR_VELOCITY, Vector3.UP.cross(by) * 0.12)
			p.awake = true


func count() -> int:
	var n: int = 0
	for c: Dictionary in _corners.values():
		n += (c.bodies as Dictionary).size()
	return n


# --- Inside ---

func _embody(id: int, p: FoodPieces.Piece) -> void:
	var b: RID = PhysicsServer3D.body_create()
	_all.append(b)
	PhysicsServer3D.body_set_mode(b, PhysicsServer3D.BODY_MODE_RIGID)
	PhysicsServer3D.body_add_shape(b, _shape(p))
	PhysicsServer3D.body_set_param(b, PhysicsServer3D.BODY_PARAM_MASS, 1.0)
	PhysicsServer3D.body_set_param(b, PhysicsServer3D.BODY_PARAM_FRICTION, float(_p.rub))
	PhysicsServer3D.body_set_param(b, PhysicsServer3D.BODY_PARAM_BOUNCE, float(_p.bounce))
	PhysicsServer3D.body_set_param(b, PhysicsServer3D.BODY_PARAM_ANGULAR_DAMP, float(_p.spin_drag))
	PhysicsServer3D.body_set_param(b, PhysicsServer3D.BODY_PARAM_LINEAR_DAMP, float(_p.drag))
	if p.form == "fried":  # an egg slides, it does not tumble
		PhysicsServer3D.body_set_axis_lock(b, PhysicsServer3D.BODY_AXIS_ANGULAR_X, true)
		PhysicsServer3D.body_set_axis_lock(b, PhysicsServer3D.BODY_AXIS_ANGULAR_Z, true)
	p.body = b
	_corners[id].bodies[p] = b
	_put(p, _corners[id].x, p.at)
	PhysicsServer3D.body_set_space(b, space)
	PhysicsServer3D.body_set_constant_force(b, Vector3.DOWN * float(_p.gravity) * _s)
	p.awake = true


func _put(p: FoodPieces.Piece, x: float, at: Vector3) -> void:
	p.at = at
	PhysicsServer3D.body_set_state(p.body, PhysicsServer3D.BODY_STATE_TRANSFORM, Transform3D(Basis(p.turn), at * _s + Vector3.RIGHT * x))
	PhysicsServer3D.body_set_state(p.body, PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY, p.speed * _s)
	p.speed = Vector3.ZERO


func _drop(b: RID) -> void:
	_all.erase(b)
	PhysicsServer3D.free_rid(b)


static func _dims(p: FoodPieces.Piece) -> Array:
	match p.form:
		"fried": return ["disc", 2.9, 0.28]
		"ball": return ["ball", clampf(pow(p.g * 0.36, 0.3333), 1.2, 7.0)]
	var d: Dictionary = _k.pieces[p.kind]
	return d.at[FoodPieces.size_step(p.size)]


static func _half_height(p: FoodPieces.Piece) -> float:
	var d: Array = _dims(p)
	return float(d[1] if d[0] == "ball" else d[2]) * 0.01


static func _half_width(p: FoodPieces.Piece) -> float:
	return float(_dims(p)[1]) * 0.01


func _shape(p: FoodPieces.Piece) -> RID:
	var d: Array = _dims(p)
	var key: String = str(d)
	if _shapes.has(key):
		return _shapes[key]
	var u: float = 0.01 * _s
	var r: RID
	match String(d[0]):
		"ball":
			r = PhysicsServer3D.sphere_shape_create()
			PhysicsServer3D.shape_set_data(r, float(d[1]) * u)
		"disc":
			r = PhysicsServer3D.cylinder_shape_create()
			PhysicsServer3D.shape_set_data(r, {"radius": float(d[1]) * u, "height": maxf(float(d[2]) * 2.0 * u, 0.05)})
		_:
			r = PhysicsServer3D.box_shape_create()
			PhysicsServer3D.shape_set_data(r, Vector3(d[1], d[2], d[3]) * u)
	PhysicsServer3D.shape_set_margin(r, 0.01)
	_all.append(r)
	_shapes[key] = r
	return r


## The inside of a vessel as thick slabs, going on straight up above the rim: what the simulation has in the
## vessel stays in the vessel.
func _walls(s: VesselShape, x: float) -> RID:
	var b: RID = PhysicsServer3D.body_create()
	_all.append(b)
	PhysicsServer3D.body_set_mode(b, PhysicsServer3D.BODY_MODE_STATIC)
	PhysicsServer3D.body_set_param(b, PhysicsServer3D.BODY_PARAM_FRICTION, 0.5)
	var up: float = float(_p.wall_m)
	_slab(b, Vector3(0.4, 0.05, 0.4), Transform3D(Basis.IDENTITY, Vector3(0, s.floor_y - 0.05, 0)))
	if s.flat:
		for side: int in [-1, 1]:
			_slab(b, Vector3(0.05, up, 0.4), Transform3D(Basis.IDENTITY, Vector3((s.half.x + 0.05) * side, up, 0)))
			_slab(b, Vector3(0.4, up, 0.05), Transform3D(Basis.IDENTITY, Vector3(0, up, (s.half.y + 0.05) * side)))
	else:
		var lean: float = atan2(s.top_r - s.low_r, s.height)
		var n: int = 16
		for i: int in n:
			var turn: Basis = Basis(Vector3.UP, TAU * i / n)
			var wide: float = (s.top_r + 0.05) * tan(PI / n) + 0.004
			var slope: Transform3D = Transform3D(turn, Vector3.ZERO) * Transform3D(Basis(Vector3.BACK, -lean), Vector3(s.low_r, s.floor_y, 0)) * Transform3D(Basis.IDENTITY, Vector3(0.03, s.height * 0.5, 0))
			_slab(b, Vector3(0.03, s.height * 0.6, wide), slope)
			_slab(b, Vector3(0.03, up, wide), Transform3D(turn, Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(s.top_r + 0.032, s.rim_y() + up, 0)))
	PhysicsServer3D.body_set_state(b, PhysicsServer3D.BODY_STATE_TRANSFORM, Transform3D(Basis.IDENTITY, Vector3(x, 0, 0)))
	PhysicsServer3D.body_set_space(b, space)
	return b


func _slab(b: RID, half: Vector3, at: Transform3D) -> void:
	var r: RID = PhysicsServer3D.box_shape_create()
	PhysicsServer3D.shape_set_data(r, half * _s)
	_all.append(r)
	at.origin *= _s
	PhysicsServer3D.body_add_shape(b, r, at)
