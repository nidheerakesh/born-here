class_name KitchenHands extends Node3D
## The person's own hands. Stand-ins until the final people have hands of their own: a right hand in four poses,
## and the same mirrored for the left. They follow what the kitchen does and decide nothing.

const POSES: Array[String] = ["grip", "pinch", "cup"]

## The skin of whoever is cooking.
var skin: Color = Color(0.72, 0.48, 0.34):
	set(c):
		skin = c
		_paint.set_shader_parameter("skin", c)
var cloth: Color = Color(0.86, 0.36, 0.22):
	set(c):
		cloth = c
		_paint.set_shader_parameter("cloth", c)

var _right: MeshInstance3D
var _left: MeshInstance3D
var _paint: ShaderMaterial = ShaderMaterial.new()
var _at: Dictionary = {}
var _clock: float = 0.0
## Fresh movements: how far a press has gone, 0 to 1.
var _press: float = 0.0


func _init() -> void:
	_at = JSON.parse_string(FileAccess.get_file_as_string("res://art/export/kitchen/hands.json"))
	_paint.shader = FoodMeshes.shader("hand")
	_paint.set_shader_parameter("skin", skin)
	_paint.set_shader_parameter("cloth", cloth)
	var src: Node3D = (load("res://art/export/kitchen/hands.glb") as PackedScene).instantiate()
	var mesh: Mesh = (src.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	src.free()
	_right = _hand(mesh)
	_left = _hand(mesh)


func _hand(mesh: Mesh) -> MeshInstance3D:
	var m: MeshInstance3D = MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = _paint
	m.extra_cull_margin = 2.0  # the shader makes the sleeve longer
	m.visible = false
	add_child(m)
	return m


func press() -> void:
	_press = 1.0


func hide_all() -> void:
	_right.visible = false
	_left.visible = false


## `where` says what each hand does: {"right": {pose, at, bar, arm}, "left": ...}. `at` is the spot held, `bar` the
## way a held bar runs from the little finger's side to the thumb's, `arm` the way to the elbow.
func step(where: Dictionary, delta: float) -> void:
	_clock += delta
	_press = maxf(0.0, _press - delta * 5.0)
	_follow(_right, where.get("right", {}), false, delta)
	_follow(_left, where.get("left", {}), true, delta)


func _follow(m: MeshInstance3D, w: Dictionary, mirror: bool, delta: float) -> void:
	if w.is_empty():
		m.visible = false
		return
	var pose: String = w.pose
	var arm: Vector3 = (w.arm as Vector3).normalized()
	var bar: Vector3 = w.bar
	var x: Vector3 = (-bar if not mirror else bar)
	x = (x - arm * x.dot(arm)).normalized()
	var basis_now: Basis = Basis(x, arm.cross(x), arm)
	var hold: Vector3 = Vector3(_at[pose][0], _at[pose][1], _at[pose][2])
	if mirror:
		basis_now.x = -basis_now.x
	var breath: Vector3 = Vector3.UP * sin(_clock * 1.9 + (1.0 if mirror else 0.0)) * 0.0012
	var goal: Transform3D = Transform3D(basis_now, (w.at as Vector3) - basis_now * hold + breath + Vector3.DOWN * 0.012 * sin(_press * PI))
	var first: bool = not m.visible
	m.visible = true
	var soft: float = 1.0 if first or w.get("stiff", false) else 1.0 - exp(-22.0 * delta)
	var was: Transform3D = m.global_transform
	if soft < 1.0 and was.basis.determinant() * goal.basis.determinant() > 0.0:
		var flip: Basis = Basis.from_scale(Vector3(-1 if mirror else 1, 1, 1))
		var q: Quaternion = (was.basis * flip).get_rotation_quaternion().slerp((goal.basis * flip).get_rotation_quaternion(), soft)
		m.global_transform = Transform3D(Basis(q) * flip, was.origin.lerp(goal.origin, soft))
	else:
		m.global_transform = goal
	for n: int in POSES.size():
		var i: int = m.find_blend_shape_by_name(POSES[n])
		var want: float = 1.0 if POSES[n] == pose else 0.0
		m.set_blend_shape_value(i, want if first else lerpf(m.get_blend_shape_value(i), want, 1.0 - exp(-18.0 * delta)))
