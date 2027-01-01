class_name MakePage extends Control
## Name, sex and look. What can be picked comes from the bodies themselves, so nothing here knows any hair by name.

const STAND: Vector3 = Vector3(-36.0, 0, -6.4)

var screens: Screens
var name_line: LineEdit = LineEdit.new()
var sex: String = "f"
var picks: Dictionary[String, int] = {}

var _rows: VBoxContainer = VBoxContainer.new()
var _values: Dictionary[String, Label] = {}
var _no: Label = Look.label("", 20, Look.RED_DEEP, true)
var _stage: Node3D = Node3D.new()
var _eye: Camera3D = Camera3D.new()
var _body: Node3D
var _spin: float = 0.35


func _ready() -> void:
	var p: PanelContainer = PanelContainer.new()
	p.add_theme_stylebox_override("panel", Look.box(Look.CREAM, Look.EDGE, 36))
	add_child(p)
	p.set_anchors_and_offsets_preset(PRESET_CENTER_LEFT)
	p.offset_left = 110
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	v.add_child(Look.title(Words.MAKE.title, 60))
	v.add_child(Look.label(Words.MAKE.name, 20, Look.SOFT))
	name_line.max_length = 20
	name_line.custom_minimum_size.x = 460
	v.add_child(name_line)
	_rows.add_theme_constant_override("separation", 6)
	v.add_child(_rows)
	v.add_child(_no)
	_no.visible = false
	var ends: HBoxContainer = HBoxContainer.new()
	ends.add_theme_constant_override("separation", 12)
	v.add_child(ends)
	var go: Button = Look.red(_button(Words.MAKE.begin, _begin))
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ends.add_child(go)
	ends.add_child(_button(Words.MAKE.back, screens.show_start))
	screens.main.town.add_child(_stage)
	_stage.position = STAND
	_stage.add_child(_eye)
	_eye.position = Vector3(-0.62, 1.25, 2.55)
	_eye.rotation_degrees = Vector3(-6, 0, 0)
	_eye.fov = 48
	_eye.make_current()
	_list()
	Look.focus(name_line)
	var side: PanelContainer = PanelContainer.new()
	side.add_theme_stylebox_override("panel", Look.box(Look.CREAM, Look.EDGE, 32))
	add_child(side)
	side.set_anchors_and_offsets_preset(PRESET_CENTER_RIGHT)
	side.offset_right = -60
	side.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	side.grow_vertical = Control.GROW_DIRECTION_BOTH
	side.add_child(SettingsPage.keys_table())


func _exit_tree() -> void:
	_stage.queue_free()


func _button(text: String, does: Callable) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.pressed.connect(does)
	return b


## One row for the sex and one for each thing the bodies let you pick.
func _list() -> void:
	for c: Node in _rows.get_children():
		c.queue_free()
	_values.clear()
	_row("sex", Words.MAKE.sex)
	var all: Dictionary = PersonView.choices(World.me().age, sex)
	for k: String in all:
		if (all[k] as Array).size() > 1 and Words.MAKE.has(k):
			picks[k] = int(picks.get(k, 0)) % (all[k] as Array).size()
			_row(k, Words.MAKE[k])
	_show()


func _row(k: String, called: String) -> void:
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var l: Label = Look.label(called, 22)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	var back: Button = _button("<", _step.bind(k, -1))
	var on: Button = _button(">", _step.bind(k, 1))
	var now: Label = Look.label("", 22, Look.INK, true)
	now.custom_minimum_size.x = 130
	now.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_values[k] = now
	for c: Control in [back, now, on]:
		h.add_child(c)
	_rows.add_child(h)


func _step(k: String, by: int) -> void:
	if k == "sex":
		sex = "m" if sex == "f" else "f"
		_list()
		return
	picks[k] = posmod(picks[k] + by, (PersonView.choices(World.me().age, sex)[k] as Array).size())
	_show()


func look() -> Dictionary:
	var out: Dictionary = {}
	var all: Dictionary = PersonView.choices(World.me().age, sex)
	for k: String in all:
		out[k] = all[k][int(picks.get(k, 0)) % (all[k] as Array).size()]
	return out


func _show() -> void:
	var all: Dictionary = PersonView.choices(World.me().age, sex)
	for k: String in _values:
		if k == "sex":
			_values[k].text = Words.MAKE[sex]
		elif all[k][picks[k]] is String:
			_values[k].text = String(all[k][picks[k]]).capitalize()
		else:
			_values[k].text = "%d of %d" % [picks[k] + 1, (all[k] as Array).size()]
	if _body != null:
		_body.free()
	var p: Person = Person.new()
	p.id = World.player_id
	p.age = World.me().age
	p.sex = sex
	_body = PersonView.make_body()
	_stage.add_child(_body)
	_body.call("setup", p, look())
	_body.rotation.y = _spin


func _process(delta: float) -> void:
	_spin += Input.get_axis("look_left", "look_right") * delta * 2.0


func _begin() -> void:
	var called: String = name_line.text.strip_edges()
	if called == "":
		_no.text = Words.MAKE.no_name
		_no.visible = true
		name_line.grab_focus()
		return
	screens.main.new_life(called, sex, look())
