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
	var rows: Array[Array] = [["new", screens.show_make], ["go_on", _go_on], ["settings", _settings]]
	if not OS.has_feature("web"):
		rows.append(["leave", screens.main.leave])
	for row: Array in rows:
		var b: Button = Button.new()
		b.text = Words.START[row[0]]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(320, 56)
		b.pressed.connect(row[1])
		v.add_child(b)
		if row[0] in ["new", "go_on"]:
			b.disabled = not screens.main.built
		if row[0] == ("go_on" if screens.main.has_life() else "new"):
			Look.red(b)
			first = b
	v.add_child(_no)
	_no.visible = false
	if not screens.main.built:
		var back: ColorRect = ColorRect.new()
		back.color = Look.CARD
		add_child(back)
		move_child(back, 0)
		back.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		_no.visible = true
		return
	Look.focus(first)


## While the town is being put up.
func _process(_delta: float) -> void:
	if not screens.main.built:
		_no.text = Words.BUILDING % int(screens.main.town.done * 100.0)


## The one life there is, or the list of them.
func _go_on() -> void:
	var all: Array[Dictionary] = screens.main.lives.all()
	if all.size() > 1:
		screens.show_lives()
	elif all.is_empty() or not screens.main.go_on(all[0].id):
		_no.text = Words.NO_LIFE if all.is_empty() else Words.UNREAD
		_no.visible = true


func _settings() -> void:
	screens.show_settings(screens.show_start)
