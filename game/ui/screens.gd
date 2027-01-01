class_name Screens extends CanvasLayer
## Every screen, one at a time, and the picture-darkening behind them. main.gd says which part of the game it is.

var main: Node3D
var hud: Hud
var speech: SpeechLayer
var page: Control
var kitchen: Node
## The place where the kitchen is open, or "".
var _kitchen_at: String = ""
var _root: Control = Control.new()
var _dark: ColorRect = ColorRect.new()
var _frames: Label
var _bill: PanelContainer
var _bill_left: float = 0.0
var _player: Player
var _night: float = 0.0
var _had_mouse: bool = false
var _freed_at: int = -1000


func setup(the_main: Node3D) -> void:
	main = the_main
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root.theme = Look.theme()
	_fill(_root)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	speech = SpeechLayer.new()
	speech.town = main.town
	_put(speech)
	_dark.color = Color(Look.INK, 0.0)
	_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_put(_dark)
	hud = Hud.new()
	_put(hud)
	hud.visible = false
	_frames = Look.label("", 20, Look.INK, true)
	_frames.add_theme_stylebox_override("normal", Look.box(Look.CREAM))
	_frames.position = Vector2(1560, 24)
	_frames.visible = false
	_root.add_child(_frames)


static func _fill(c: Control) -> void:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _put(c: Control) -> void:
	_root.add_child(c)
	_fill(c)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE


# --- Which screen ---

func show_start() -> void:
	_player = null
	if kitchen != null:
		if kitchen.has_method("close"):
			kitchen.call("close")
		_kitchen_closed()
		kitchen.queue_free()
		kitchen = null
	hud.visible = false
	speech.visible = false
	_dark.color.a = 0.0
	_drop_bill()
	_open(StartPage.new())


func show_make() -> void:
	_open(MakePage.new())


func show_lives() -> void:
	_open(LivesPage.new())


func show_settings(back: Callable) -> void:
	var p: SettingsPage = SettingsPage.new()
	p.back = back
	_open(p)


func show_pause() -> void:
	main.pause(true)
	_listen(false)
	_open(PausePage.new())


func show_play(player: Player) -> void:
	_close()
	_player = player
	hud.setup(main.town, player)
	hud.visible = true
	speech.visible = true
	_night = 1.0
	_dark.color.a = 1.0
	player.told.connect(hud.tell)
	player.wants_talk.connect(show_talk)
	player.wants_kitchen.connect(show_kitchen)
	_listen(true)


func resume() -> void:
	_close()
	main.pause(false)
	_listen(true)


## One line to type. The world goes on meanwhile.
func show_talk(to: int) -> void:
	var t: TalkLine = TalkLine.new()
	t.to = to
	_listen(false)
	_open(t)


## Hands over to game/kitchen: Kitchen.open(fixture id), until it says `closed`. It draws the hands, and
## what it cooks with, itself.
func show_kitchen(fixture: String) -> void:
	if kitchen == null:
		take_kitchen((load(Acts.KITCHEN) as PackedScene).instantiate())
	var me: PersonView = _player.view()
	for k: String in ["skin", "cloth"]:
		kitchen.set(k, me.hand_colours()[k])
	_kitchen_at = World.me().place
	_player.listening = false
	hud.step_aside(true)
	me.away = true
	main.town.fixtures.hide_at(_kitchen_at)
	kitchen.set("building", main.town.buildings.get(_kitchen_at))
	kitchen.call("open", fixture)


func take_kitchen(k: Node) -> void:
	kitchen = k
	main.add_child(k)
	k.connect("closed", _kitchen_closed)
	if k.has_signal("told"):
		k.connect("told", hud.tell)
		k.set("shows_facts", false)
	if k.has_signal("drawing"):
		k.connect("drawing", func(ids: Array) -> void:
			if _kitchen_at != "":
				main.town.things.hide_at(_kitchen_at, ids))


func _kitchen_closed() -> void:
	if _kitchen_at == "":
		return
	main.town.fixtures.show_at(_kitchen_at)
	main.town.things.show_at(_kitchen_at)
	_kitchen_at = ""
	hud.step_aside(false)
	if _player == null:
		return
	_player.view().away = false
	_player.camera.eye.make_current()
	_freed_at = Time.get_ticks_msec()  # the Esc that left the kitchen does not pause too
	_listen(true)


func _open(p: Control) -> void:
	_close()
	page = p
	p.set("screens", self)
	_root.add_child(p)
	_fill(p)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_root.move_child(_frames, -1)


func _close() -> void:
	if page != null and is_instance_valid(page):
		_root.remove_child(page)
		page.queue_free()
	page = null


func close_talk() -> void:
	_close()
	_listen(true)


func _listen(on: bool) -> void:
	if _player != null:
		_player.listening = on
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE


## A browser gives the mouse only after a click, and takes it back on Esc without telling: then time stops.
func _input(e: InputEvent) -> void:
	if e.is_action_pressed("pause") and get_viewport().gui_get_focus_owner() is LineEdit:
		get_viewport().set_input_as_handled()  # a line to type in would keep the first Esc for itself
		_step_back()
	if e is InputEventMouseButton and e.is_pressed() and _wants_mouse() and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _wants_mouse() -> bool:
	return _player != null and page == null and _player.listening


func mind_mouse() -> void:
	if not _wants_mouse():
		_had_mouse = false
	elif Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_had_mouse = true
	elif _had_mouse:
		_had_mouse = false
		_freed_at = Time.get_ticks_msec()
		show_pause()


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("frames"):
		_frames.visible = not _frames.visible
	elif e.is_action_pressed("pause"):
		_step_back()


## Esc, one step back each time.
func _step_back() -> void:
	if Time.get_ticks_msec() - _freed_at < 400:
		return  # the same press of Esc that freed the mouse
	if _kitchen_at != "":
		return  # the kitchen has its own way out
	if not main.playing:
		if page != null and not page is StartPage:
			show_start()
		return
	if page == null:
		show_pause()
	elif page is TalkLine:
		close_talk()
	elif page is SettingsPage:
		(page as SettingsPage).back.call()
	else:
		resume()


# --- Asleep, fainted, nursed ---

## The clinic took care of them. What it cost is a fact on the wall.
func nursed(d: Dictionary) -> void:
	_drop_bill()
	_bill = PanelContainer.new()
	_bill.add_theme_stylebox_override("panel", Look.box(Look.CREAM, Look.EDGE, 28))
	var rows: VBoxContainer = VBoxContainer.new()
	rows.add_child(Look.title(Words.NURSED.title, 40))
	var why: String = String(Words.CONDITIONS.get(d.get("cause", ""), ""))
	if why != "":
		rows.add_child(Look.label(why.capitalize(), 24))
	rows.add_child(Look.label(Words.NURSED.bill % int(d.bill), 24, Look.INK, true))
	if int(d.get("owed", 0)) > 0:
		rows.add_child(Look.label(Words.NURSED.owed % int(d.owed), 24))
	_bill.add_child(rows)
	_root.add_child(_bill)
	_bill.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_bill.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_bill.grow_vertical = Control.GROW_DIRECTION_BOTH
	_bill_left = 7.0


func _drop_bill() -> void:
	if _bill != null:
		_bill.queue_free()
	_bill = null


func _process(delta: float) -> void:
	if OS.has_feature("web"):
		mind_mouse()
	if _frames.visible:
		_frames.text = "%d frames a second, %d draw calls, %s triangles" % [Engine.get_frames_per_second(), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), String.num_int64(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))]
		_frames.position.x = _root.size.x - _frames.size.x - 24.0
	if _player == null or World.me() == null:
		return
	var verb: String = World.me().activity.get("verb", "")
	var want: float = {"sleep": 0.62, "faint": 0.86, "nursed": 1.0}.get(verb, 0.0)
	_night = move_toward(_night, want, delta * (0.45 if want < _night else 0.7))
	_dark.color.a = _night
	if _bill != null and verb != "nursed":
		_bill_left -= delta
		if _bill_left <= 0.0:
			_drop_bill()


func clear_dark() -> void:
	_night = 0.0


## For pictures: does what a word names, such as talk, pause or say:hello.
func act_out(what: String) -> void:
	_night = 0.0
	match what.get_slice(":", 0):
		"pause": show_pause()
		"settings": show_settings(show_start)
		"talk":
			_player.look()
			show_talk(int(_player.target.get("id", 0)) if _player.target.get("type", "") == "person" else 0)
			(page as TalkLine).line.text = what.get_slice(":", 1) if ":" in what else ""
		"say":
			World.ask(&"say", {"text": what.get_slice(":", 1)})
			World.sim.step(3.0)
		"nursed": nursed({"cause": "exhaustion", "bill": 240, "owed": 100})
		"frames": _frames.visible = true
		"act", "other": _player.do_act(what)
