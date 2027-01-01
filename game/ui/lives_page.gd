class_name LivesPage extends Control
## The kept lives by name and day, when there is more than one.

var screens: Screens
var _rows: VBoxContainer = VBoxContainer.new()
var _no: Label = Look.label(Words.UNREAD, 20, Look.RED_DEEP, true)
## The life that is asked about before it is deleted.
var _asked: String = ""


func _ready() -> void:
	var p: PanelContainer = PanelContainer.new()
	p.add_theme_stylebox_override("panel", Look.box(Look.CREAM, Look.EDGE, 40))
	add_child(p)
	p.set_anchors_and_offsets_preset(PRESET_CENTER_LEFT)
	p.offset_left = 110
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	p.add_child(v)
	v.add_child(Look.title(Words.LIVES.title, 60))
	var s: ScrollContainer = ScrollContainer.new()
	s.custom_minimum_size = Vector2(620, 420)
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.follow_focus = true
	v.add_child(s)
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 8)
	var room: MarginContainer = MarginContainer.new()  # for the ring round the row in use, and the scroll bar
	room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side: String in ["left", "top", "bottom", "right"]:
		room.add_theme_constant_override("margin_" + side, 5 if side != "right" else 18)
	s.add_child(room)
	room.add_child(_rows)
	v.add_child(_no)
	_no.visible = false
	v.add_child(_button(Words.LIVES.back, screens.show_start))
	_list()


func _list() -> void:
	for c: Node in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	var first: Button = null
	for l: Dictionary in screens.main.lives.all():
		var called: String = Words.LIVES.row % [l.name, int(l.t / Clock.per_day()) + 1] if l.ok else Words.LIVES.unread
		var h: HBoxContainer = HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		_rows.add_child(h)
		if l.id == _asked:
			var sure: Label = Look.label(Words.LIVES.sure % (called if l.ok else called.to_lower()), 24)
			sure.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h.add_child(sure)
			h.add_child(Look.red(_button(Words.LIVES.delete, _delete.bind(l.id))))
			var no: Button = _button(Words.LIVES.no, _ask.bind(""))
			h.add_child(no)
			first = no
			continue
		var b: Button = _button(called, _go_on.bind(l.id))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(b)
		h.add_child(_button(Words.LIVES.delete, _ask.bind(l.id)))
		if first == null:
			first = b
	if first != null:
		Look.focus(first)


func _button(text: String, does: Callable) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.custom_minimum_size.y = 52
	b.pressed.connect(does)
	return b


func _go_on(id: String) -> void:
	_no.visible = not screens.main.go_on(id)


func _ask(id: String) -> void:
	_asked = id
	_list()


func _delete(id: String) -> void:
	screens.main.lives.forget(id)
	_asked = ""
	if screens.main.has_life():
		_list()
	else:
		screens.show_start()
