class_name Hud extends Control
## What is true right now: the hour, coins, the own body, what is carried, what is in front.

const TOLD_S: float = 2.6

var town: Town
var player: Player
var _clock: Label = Look.label("", 26, Look.INK, true)
var _coins: Label = Look.label("", 22)
var _bars: Dictionary[String, ColorRect] = {}
var _warm: Label = Look.label("", 20, Look.INK, true)
var _signs: Label = Look.label("", 20, Look.RED_DEEP, true)
var _slots: HBoxContainer = HBoxContainer.new()
var _slots_sign: String = ""
var _front: PanelContainer = PanelContainer.new()
var _who: Label = Look.label("", 20, Look.SOFT)
var _act: Label = Look.label("", 26, Look.INK, true)
var _other: Label = Look.label("", 22)
var _told: PanelContainer = PanelContainer.new()
var _told_text: Label = Look.label("", 24, Look.CREAM, true)
var _told_left: float = 0.0
var _next: float = 0.0
var _panels: Array[PanelContainer] = []
var _aside: bool = false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top: VBoxContainer = _panel(PRESET_TOP_LEFT, Vector2(24, 24))
	top.add_child(_clock)
	top.add_child(_coins)
	var low: VBoxContainer = _panel(PRESET_BOTTOM_LEFT, Vector2(24, -24))
	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 2)
	low.add_child(grid)
	for k: String in Words.BODY:
		grid.add_child(Look.label(Words.BODY[k], 20))
		if k == "temp_c":
			grid.add_child(_warm)
			continue
		var back: ColorRect = ColorRect.new()
		back.color = Look.EDGE
		back.custom_minimum_size = Vector2(130, 10)
		back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var bar: ColorRect = ColorRect.new()
		bar.color = Look.INK
		bar.size = Vector2(130, 10)
		back.add_child(bar)
		grid.add_child(back)
		_bars[k] = bar
	low.add_child(_signs)
	var middle: VBoxContainer = VBoxContainer.new()
	add_child(middle)
	middle.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	middle.offset_bottom = -24
	middle.grow_horizontal = Control.GROW_DIRECTION_BOTH
	middle.grow_vertical = Control.GROW_DIRECTION_BEGIN
	middle.alignment = BoxContainer.ALIGNMENT_END
	middle.add_theme_constant_override("separation", 12)
	for p: PanelContainer in [_told, _front]:
		p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		p.visible = false
		middle.add_child(p)
	_told.add_theme_stylebox_override("panel", Look.box(Look.INK, Look.INK, 18))
	_told.add_child(_told_text)
	var rows: VBoxContainer = VBoxContainer.new()
	rows.add_theme_constant_override("separation", 0)
	_front.add_child(rows)
	for l: Label in [_who, _act, _other]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rows.add_child(l)
	_slots.alignment = BoxContainer.ALIGNMENT_CENTER
	_slots.add_theme_constant_override("separation", 8)
	middle.add_child(_slots)


## Leaves only the plain facts on the screen while the kitchen is open.
func step_aside(on: bool) -> void:
	_aside = on
	for p: Control in _panels:
		p.visible = not on
	_slots.visible = not on
	_front.visible = _front.visible and not on
	queue_redraw()  # and the ring on the stove


func _panel(corner: LayoutPreset, off: Vector2) -> VBoxContainer:
	var p: PanelContainer = PanelContainer.new()
	add_child(p)
	_panels.append(p)
	p.set_anchors_and_offsets_preset(corner)
	p.position += off
	if corner == PRESET_BOTTOM_LEFT:
		p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	p.add_child(v)
	return v


func setup(the_town: Town, the_player: Player) -> void:
	town = the_town
	player = the_player
	_slots_sign = "-"
	step_aside(false)
	_told.visible = false


## A plain fact for a moment: why something did not happen.
func tell(text: String) -> void:
	_told_text.text = text
	_told.visible = true
	_told_left = TOLD_S


func _process(delta: float) -> void:
	if not visible or player == null or World.me() == null:
		return
	if _told_left > 0.0:
		_told_left -= delta
		_told.visible = _told_left > 0.0
	if _aside:
		return
	_next -= delta
	if _next > 0.0:
		return
	_next = 0.1
	var me: Person = World.me()
	_clock.text = Words.clock(World.sim.clock)
	_coins.text = Words.coins(me.money)
	for k: String in _bars:
		var v: float = me.health if k == "health" else float(me.needs[k])
		_bars[k].size.x = 130.0 * clampf(v / 100.0, 0.0, 1.0)
	_warm.text = "%.1f °C" % float(me.needs.temp_c)
	_signs.text = ", ".join(Words.signs(me))
	_signs.visible = _signs.text != ""
	_show_front(me)
	_show_slots()
	queue_redraw()


func _show_front(me: Person) -> void:
	var t: Dictionary = player.target
	var who: String = ""
	if t.get("type", "") == "person" and me.is_awake():
		var p: Person = World.sim.person(t.id)
		var seen: String = Words.looks(p)
		who = p.name + (", " + seen if seen != "" else "")
	elif t.get("far", false) and World.sim.item(t.id) != null:
		who = Words.thing(World.sim.item(t.id))
	_who.text = who
	_who.visible = who != ""
	for row: Array in [[_act, "act"], [_other, "other"]]:
		var text: String = player.acts.get(row[1], {}).get("text", "")
		if text != "" and Settings.get_value("keys_shown"):
			text = "%s   %s" % [Data.dict("play").keys[row[1]].key, text]
		(row[0] as Label).text = text
		(row[0] as Label).visible = text != ""
	_front.visible = _who.visible or _act.visible or _other.visible


## What is in the hands, then in the bag, numbered as the keys are.
func _show_slots() -> void:
	var all: Array[Item] = player.carried()
	var now: String = str(player.held_id)
	for i: Item in all:
		now += "|%d %s %s" % [i.id, i.where.slot, Words.carried(i)]
	if now == _slots_sign:
		return
	_slots_sign = now
	for c: Node in _slots.get_children():
		c.queue_free()
	for n: int in mini(all.size(), Player.SLOTS):
		var i: Item = all[n]
		var picked: bool = i.id == player.held_id
		var p: PanelContainer = PanelContainer.new()
		p.add_theme_stylebox_override("panel", Look.box(Look.CREAM, Look.RED if picked else Look.EDGE, 10, 3 if picked else 1))
		var v: VBoxContainer = VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		v.add_child(Look.label("%d %s" % [n + 1, Words.WHERE[i.where.slot]], 18, Look.SOFT))
		v.add_child(Look.label(Words.carried(i), 20, Look.INK, true))
		p.add_child(v)
		_slots.add_child(p)


## A small ring on a fixed thing that is in front. What can be taken has an outline instead.
func _draw() -> void:
	if player == null or _aside or player.target.is_empty() or not World.me().is_awake():
		return
	var cam: Camera3D = player.camera.eye
	var at: Vector3 = player.target.at
	if player.target.type == "person" or player.target.type == "item" or player.target.kind == "door" or cam.is_position_behind(at):
		return
	var p: Vector2 = cam.unproject_position(at)
	draw_circle(p, 7.0, Look.INK)
	draw_circle(p, 5.0, Look.CREAM)
