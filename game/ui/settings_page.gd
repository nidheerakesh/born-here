class_name SettingsPage extends Control
## Graphics, mouse and the list of keys.

var screens: Screens
var back: Callable
var _levels: Dictionary[String, Button] = {}


func _ready() -> void:
	var p: PanelContainer = PanelContainer.new()
	p.add_theme_stylebox_override("panel", Look.box(Look.CREAM, Look.EDGE, 40))
	add_child(p)
	p.set_anchors_and_offsets_preset(PRESET_CENTER)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", 64)
	p.add_child(h)
	var v: VBoxContainer = VBoxContainer.new()
	v.custom_minimum_size.x = 520
	v.add_theme_constant_override("separation", 14)
	h.add_child(v)
	v.add_child(Look.title(Words.SETTINGS.title, 60))
	v.add_child(Look.label(Words.SETTINGS.level, 22, Look.INK, true))
	var levels: HBoxContainer = HBoxContainer.new()
	levels.add_theme_constant_override("separation", 8)
	v.add_child(levels)
	for k: String in Data.dict("play").levels:
		var b: Button = Button.new()
		b.text = Data.dict("play").levels[k].name
		b.custom_minimum_size.x = 150
		b.pressed.connect(_level.bind(k))
		levels.add_child(b)
		_levels[k] = b
	v.add_child(Look.label(Words.SETTINGS.chip % RenderingServer.get_video_adapter_name(), 18, Look.SOFT))
	v.add_child(Look.label(Words.SETTINGS.mouse, 22, Look.INK, true))
	var s: HSlider = HSlider.new()
	s.min_value = 0.2
	s.max_value = 3.0
	s.step = 0.05
	s.value = Settings.get_value("mouse")
	s.custom_minimum_size = Vector2(460, 28)
	s.value_changed.connect(func(x: float) -> void: _change("mouse", x))
	v.add_child(s)
	for k: String in ["invert", "full_screen", "keys_shown"]:
		var c: CheckButton = CheckButton.new()
		c.text = Words.SETTINGS[k]
		c.button_pressed = Settings.get_value(k)
		c.toggled.connect(func(on: bool) -> void: _change(k, on))
		v.add_child(c)
	var b_back: Button = Look.red(Button.new())
	b_back.text = Words.SETTINGS.back
	b_back.pressed.connect(back)
	v.add_child(b_back)
	h.add_child(keys_table())
	_paint()
	b_back.grab_focus.call_deferred()


static func keys_table() -> Control:
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.add_child(Look.label(Words.SETTINGS.keys, 22, Look.INK, true))
	var g: GridContainer = GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 28)
	g.add_theme_constant_override("v_separation", 4)
	for row: Array in Controls.rows():
		g.add_child(Look.label(row[0], 20))
		g.add_child(Look.label(row[1], 20, Look.INK, true))
		g.add_child(Look.label(row[2], 20, Look.SOFT))
	v.add_child(g)
	return v


func _level(k: String) -> void:
	Settings.values.level = k
	Settings.keep()
	screens.main.change_level()
	_paint()


func _paint() -> void:
	for k: String in _levels:
		var on: bool = k == Settings.get_value("level")
		_levels[k].add_theme_stylebox_override("normal", Look.box(Look.INK if on else Look.CREAM, Look.INK, 20))
		_levels[k].add_theme_stylebox_override("hover", Look.box(Look.INK if on else Look.CARD, Look.INK, 20))
		for state: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
			_levels[k].add_theme_color_override(state, Look.CREAM if on and state != "font_pressed_color" else Look.INK)


func _change(k: String, value: Variant) -> void:
	Settings.values[k] = value
	Settings.keep()
	if k == "full_screen":
		Settings.apply_window()
