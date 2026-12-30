class_name StartPage extends Control
## The first screen, over the town in the morning.

var screens: Screens
var _no: Label = Look.label("", 20, Look.SOFT)


func _ready() -> void:
	var p: PanelContainer = PanelContainer.new()
	p.add_theme_stylebox_override("panel", Look.box(Look.CREAM, Look.EDGE, 48))
	add_child(p)
	p.set_anchors_and_offsets_preset(PRESET_CENTER_LEFT)
	p.offset_left = 110
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	var t: Label = Look.title("Born\nHere", 132)
	t.add_theme_constant_override("line_spacing", -44)
	v.add_child(t)
	var space: Control = Control.new()
	space.custom_minimum_size.y = 18
	v.add_child(space)
	var first: Button = null
	for row: Array in [["new", screens.show_make], ["go_on", _go_on], ["settings", _settings], ["leave", screens.main.leave]]:
		var b: Button = Button.new()
		b.text = Words.START[row[0]]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(320, 56)
		b.pressed.connect(row[1])
		v.add_child(b)
		if row[0] == ("go_on" if screens.main.has_life() else "new"):
			Look.red(b)
			first = b
	v.add_child(_no)
	_no.visible = false
	first.grab_focus.call_deferred()


func _go_on() -> void:
	if not screens.main.has_life() or not screens.main.go_on():
		_no.text = Words.NO_LIFE
		_no.visible = true


func _settings() -> void:
	screens.show_settings(screens.show_start)
