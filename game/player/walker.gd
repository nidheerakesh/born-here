class_name Walker extends Node
## Holds down the walk key and turns the view along a line of points. For the frame-rate route and the tests.

signal arrived

const NEAR_M: float = 0.45
const STUCK_S: float = 3.0

var player: Player
var points: Array[Vector3] = []
var again: bool = false
## Set when nothing has moved for a while with the key held down.
var stuck_at: Vector3 = Vector3.INF

var _next: int = 0
var _was: Vector3 = Vector3.INF
var _still_s: float = 0.0
var _on: bool = false


func walk(who: Player, way: Array[Vector3], round_and_round: bool = false, run: bool = false) -> void:
	player = who
	points = way
	again = round_and_round
	_next = 0
	_still_s = 0.0
	_was = Vector3.INF
	stuck_at = Vector3.INF
	_on = true
	Input.action_press("forward")
	if run:
		Input.action_press("run")


func stop() -> void:
	_on = false
	Input.action_release("forward")
	Input.action_release("run")


func _physics_process(delta: float) -> void:
	if not _on:
		return
	var at: Vector3 = player.global_position
	var to: Vector3 = points[_next] - at
	to.y = 0.0
	if to.length() < NEAR_M:
		_next += 1
		if _next == points.size():
			if not again:
				stop()
				arrived.emit()
				return
			points.reverse()
			_next = 0
		return
	player.camera.yaw = lerp_angle(player.camera.yaw, atan2(to.x, to.z) + PI, 1.0 - exp(-delta * 7.0))
	if _was != Vector3.INF and _was.distance_to(at) < 0.12:
		_still_s += delta
		if _still_s > STUCK_S:
			stuck_at = at
			stop()
			arrived.emit()
	else:
		_was = at
		_still_s = 0.0
