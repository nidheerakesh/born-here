class_name HandInput extends RefCounted
## Mouse and gamepad as one hand: where it points, whether it holds, and how far it tips.
##   left button or right trigger: take, put down, use    right button or left trigger: tip, press
##   wheel or d-pad: tip, turn, lean closer               A, D or the right stick: steps along the counter
##   Esc, Q, B or Menu: leave

signal took()
signal let_go()
signal pressed()
signal wheel(by: int)
signal wants_out()

## Where the hand points, in screen shares 0 to 1.
var at: Vector2 = Vector2(0.5, 0.55)
var moved: Vector2
var holding: bool = false
var tipping: bool = false
var step: float = 0.0
var _keys: Dictionary = {}

static var _k: Dictionary = Data.dict("kitchen").pad


func handle(e: InputEvent, size: Vector2) -> bool:
	if e is InputEventMouseMotion:
		# While the mouse is caught it only tells how far it moved. A browser frees it at any time with Esc.
		var m: InputEventMouseMotion = e
		var now: Vector2 = at + m.relative / size if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else m.position / size
		now = now.clamp(Vector2.ZERO, Vector2.ONE)
		moved += now - at
		at = now
		return true
	if e is InputEventMouseButton:
		var b: InputEventMouseButton = e
		match b.button_index:
			MOUSE_BUTTON_LEFT: _hold(b.pressed)
			MOUSE_BUTTON_RIGHT: _tip(b.pressed)
			MOUSE_BUTTON_WHEEL_UP:
				if b.pressed: wheel.emit(1)
			MOUSE_BUTTON_WHEEL_DOWN:
				if b.pressed: wheel.emit(-1)
			_: return false
		return true
	if e is InputEventJoypadMotion:
		var j: InputEventJoypadMotion = e
		if j.axis == JOY_AXIS_TRIGGER_RIGHT and (j.axis_value > 0.5) != holding:
			_hold(j.axis_value > 0.5)
		elif j.axis == JOY_AXIS_TRIGGER_LEFT and (j.axis_value > 0.5) != tipping:
			_tip(j.axis_value > 0.5)
		return true
	if e is InputEventJoypadButton and e.is_pressed():
		match (e as InputEventJoypadButton).button_index:
			JOY_BUTTON_DPAD_UP: wheel.emit(1)
			JOY_BUTTON_DPAD_DOWN: wheel.emit(-1)
			JOY_BUTTON_B, JOY_BUTTON_START: wants_out.emit()
			_: return false
		return true
	if e is InputEventKey:
		var k: InputEventKey = e
		if k.physical_keycode in [KEY_A, KEY_D, KEY_LEFT, KEY_RIGHT]:
			_keys[k.physical_keycode] = k.pressed
			return true
		if k.pressed and not k.echo and k.physical_keycode in [KEY_ESCAPE, KEY_Q]:
			wants_out.emit()
			return true
	return false


func poll(delta: float) -> void:
	var stick: Vector2 = Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
	if stick.length() > float(_k.dead):
		var by: Vector2 = stick * float(_k.speed) * delta * Vector2(1.0, 1.4)
		at = (at + by).clamp(Vector2.ZERO, Vector2.ONE)
		moved += by
	step = 0.0
	for row: Array in [[KEY_A, -1.0], [KEY_LEFT, -1.0], [KEY_D, 1.0], [KEY_RIGHT, 1.0]]:
		step += float(row[1]) if _keys.get(row[0], false) else 0.0
	var side: float = Input.get_joy_axis(0, JOY_AXIS_RIGHT_X)
	if absf(side) > float(_k.dead):
		step += side
	step = clampf(step, -1.0, 1.0)


func reset() -> void:
	holding = false
	tipping = false
	moved = Vector2.ZERO
	_keys.clear()


func _hold(on: bool) -> void:
	holding = on
	if on:
		took.emit()
	else:
		let_go.emit()


func _tip(on: bool) -> void:
	tipping = on
	if on:
		pressed.emit()
