class_name Controls extends RefCounted
## The keys and gamepad buttons, from "keys" in data/play.json.

const PAD: Dictionary = {0: "A", 1: "B", 2: "X", 3: "Y", 6: "Menu", 7: "Left stick press", 9: "Left bumper", 10: "Right bumper"}
## The hands at the stove, see game/kitchen/hand_input.gd.
const KITCHEN: Array[Array] = [
	["Kitchen: pick up, put down, cut, pour", "Left button", "Right trigger"],
	["Kitchen: tilt, press", "Right button", "Left trigger"],
	["Kitchen: tilt, lean closer, turn", "Wheel", "Up and down"],
	["Kitchen: along the counter", "A, D", "Right stick"],
	["Kitchen: leave", "Esc, Q", "B"],
]


static func setup() -> void:
	var keys: Dictionary = Data.dict("play").keys
	for a: String in keys:
		if InputMap.has_action(a):
			continue
		InputMap.add_action(a, 0.2)
		var k: Dictionary = keys[a]
		if k.has("key"):
			var e: InputEventKey = InputEventKey.new()
			e.physical_keycode = OS.find_keycode_from_string(k.key)
			InputMap.action_add_event(a, e)
		if k.has("wheel"):
			var w: InputEventMouseButton = InputEventMouseButton.new()
			w.button_index = MOUSE_BUTTON_WHEEL_UP if k.wheel == "up" else MOUSE_BUTTON_WHEEL_DOWN
			InputMap.action_add_event(a, w)
		if k.has("pad"):
			var b: InputEventJoypadButton = InputEventJoypadButton.new()
			b.button_index = int(k.pad) as JoyButton
			InputMap.action_add_event(a, b)
		if k.has("pad_axis"):
			var m: InputEventJoypadMotion = InputEventJoypadMotion.new()
			m.axis = int(k.pad_axis[0]) as JoyAxis
			m.axis_value = float(k.pad_axis[1])
			InputMap.action_add_event(a, m)


## [[what it does, key, gamepad button]] for the settings and pause screens.
static func rows() -> Array[Array]:
	var out: Array[Array] = []
	var keys: Dictionary = Data.dict("play").keys
	for a: String in keys:
		var k: Dictionary = keys[a]
		if not k.has("name"):
			continue
		var pad: String = PAD.get(int(k.pad), "") if k.has("pad") else ("Left stick" if k.has("pad_axis") else "")
		out.append([k.name, k.get("key", "Wheel " + String(k.get("wheel", ""))).replace("Escape", "Esc"), pad])
	out.append(["Pick what is carried", "1 to 9", ""])
	out.append(["Look round", "Mouse", "Right stick"])
	out.append_array(KITCHEN)
	return out
