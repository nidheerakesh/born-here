class_name PausePage extends Control
## Time stands still while this is open.

var screens: Screens
var _kept: Label = Look.label("", 20, Look.SOFT)
var _said: bool = false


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
	v.custom_minimum_size.x = 320
	v.add_theme_constant_override("separation", 12)
	h.add_child(v)
	v.add_child(Look.title(Words.PAUSE.title, 60))
	_kept.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_kept)
	_say_kept()
	for row: Array in [["go_on", screens.resume], ["settings", _settings], ["leave", _leave]]:
		var b: Button = Button.new()
		b.text = Words.PAUSE[row[0]]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.y = 56
		b.pressed.connect(row[1])
		v.add_child(b)
		if row[0] == "go_on":
			Look.red(b)
			Look.focus(b)
	h.add_child(SettingsPage.keys_table())


func _settings() -> void:
	screens.show_settings(screens.show_pause)


func _say_kept() -> void:
	_kept.text = Words.PAUSE.saved % Words.clock(World.sim.clock) if screens.main.kept else Words.NOT_KEPT
	_kept.add_theme_color_override("font_color", Look.SOFT if screens.main.kept else Look.RED_DEEP)


## A life that cannot be kept is left only on a second press, once the screen has said so.
func _leave() -> void:
	if screens.main.keep() or _said:
		screens.main.to_start()
		return
	_said = true
	_say_kept()
