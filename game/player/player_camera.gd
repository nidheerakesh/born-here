class_name PlayerCamera extends Node3D
## Looks over the shoulder. Walls and roofs stop it, and it draws closer indoors.

## Roofs and ceilings, which only the camera minds.
const ROOF_LAYER: int = 2

var yaw: float = 0.0
var pitch: float = -0.12
var eye: Camera3D = Camera3D.new()
## 0 outside to 1 inside.
var inside: float = 0.0
## Metres between the eye and the head.
var gap: float = 2.0

var _town: Town
var _roofs: StaticBody3D = StaticBody3D.new()
var _far: float = 2.0
var _probe: SphereShape3D = SphereShape3D.new()


func setup(town: Town) -> void:
	_town = town
	add_child(eye)
	eye.near = 0.05
	eye.far = float(Settings.level().view_m)
	_probe.radius = float(_d().skin)
	_roofs.name = "Roofs"
	_roofs.collision_layer = ROOF_LAYER
	_roofs.collision_mask = 0
	town.add_child(_roofs)
	for id: String in town.buildings:
		var room: AABB = town.room(id)
		if room.size == Vector3.ZERO:
			continue
		var s: CollisionShape3D = CollisionShape3D.new()
		var b: BoxShape3D = BoxShape3D.new()
		b.size = Vector3(room.size.x + 1.4, 3.0, room.size.z + 1.4)
		s.shape = b
		s.position = room.get_center()
		s.position.y = room.end.y - 0.04 + 1.5
		_roofs.add_child(s)


## The roofs go with the eye they are for.
func _exit_tree() -> void:
	_roofs.queue_free()


static func _d() -> Dictionary:
	return Data.dict("play").camera


func turn(by: Vector2) -> void:
	yaw = wrapf(yaw - by.x, -PI, PI)
	pitch = clampf(pitch - by.y, deg_to_rad(float(_d().low_deg)), deg_to_rad(float(_d().high_deg)))


func ahead() -> Vector3:
	return -eye.global_basis.z


## Puts the eye behind the head that stands at `feet`. `low` is how far the head has sunk, when sitting or lying.
func follow(feet: Vector3, low: float, delta: float, at_once: bool = false) -> void:
	var d: Dictionary = _d()
	var under_roof: bool = _town.room(World.sim.map.place_at(feet)).has_point(feet + Vector3.UP)
	inside = 1.0 if under_roof and at_once else move_toward(inside, 1.0 if under_roof else 0.0, delta * 2.5)
	var w: float = smoothstep(0.0, 1.0, inside)
	var back: float = lerpf(float(d.outside.back), float(d.inside.back), w)
	var side: float = lerpf(float(d.outside.side), float(d.inside.side), w)
	eye.fov = lerpf(float(d.outside.fov), float(d.inside.fov), w)
	var head: Vector3 = feet + Vector3.UP * maxf(lerpf(float(d.outside.up), float(d.inside.up), w) - low, 0.45)
	var turned: Basis = Basis.from_euler(Vector3(pitch, yaw, 0))
	var flat: Basis = Basis(Vector3.UP, yaw)
	var shoulder: Vector3 = head + flat.x * side * _free(head, flat.x * side)
	var want: float = back * _free(shoulder, turned.z * back)
	if at_once or want < _far:
		_far = want if at_once else lerpf(_far, want, 1.0 - exp(-delta * float(d.in_speed) * 2.0))
		_far = minf(_far, want + 0.05)
	else:
		_far = lerpf(_far, want, 1.0 - exp(-delta * float(d.out_speed)))
	eye.global_transform = Transform3D(turned, shoulder + turned.z * _far)
	gap = eye.global_position.distance_to(head)


## How much of a move a ball the size of the eye can make before it touches something, 0 to 1.
func _free(from: Vector3, move: Vector3) -> float:
	var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	q.shape = _probe
	q.transform = Transform3D(Basis(), from)
	q.motion = move
	q.collision_mask = 1 | ROOF_LAYER
	return get_world_3d().direct_space_state.cast_motion(q)[0]


## True when the eye is outside every wall and roof. For tests.
func is_free() -> bool:
	var q: PhysicsPointQueryParameters3D = PhysicsPointQueryParameters3D.new()
	q.position = eye.global_position
	q.collision_mask = 1 | ROOF_LAYER
	return get_world_3d().direct_space_state.intersect_point(q, 1).is_empty()
