extends Node3D
## The game: the start screen over the living town, then a life in it. Holds the town, the player and the screens.


var lives: Lives = Lives.new()
## The id of the life that is played, under which it is kept.
var life: String = ""
## Whether the last time it was written down went well.
var kept: bool = false
var town: Town = Town.new()
var player: Player
var screens: Screens = Screens.new()
## {person id: look}, kept with the save because the simulation knows no looks.
var looks: Dictionary = {}
var playing: bool = false
## False while the town is still being put up behind the start screen.
var built: bool = false

var _backdrop: Camera3D = Camera3D.new()
var _turned: float = 0.0
var _keep_in: float = 0.0
## Seconds of the first morning still spent in bed. Below 0 when it is over.
var _wake_in: float = -1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Controls.setup()
	Settings.read()
	if not OS.get_cmdline_user_args().size() > 0:  # tools and tests keep their own window
		Settings.apply_window()
	Settings.apply(get_viewport())
	World.paused = true
	get_tree().auto_accept_quit = false
	add_child(town)
	add_child(_backdrop)
	add_child(screens)
	screens.setup(self)
	screens.show_start()
	await town.build()
	World.event.connect(_on_event)
	built = true
	to_start()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		leave()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT and playing and OS.has_feature("web"):
		keep()  # a browser tab can go without a word


# --- From one part of the game to another ---

func to_start() -> void:
	if playing:
		keep()
	playing = false
	World.paused = false
	World.speed = 1.0
	if player != null:
		player.camera.queue_free()
		player.queue_free()
		player = null
	_backdrop.far = 260.0
	_backdrop.make_current()
	_show_player(false)
	screens.show_start()


func has_life() -> bool:
	return not lives.all().is_empty()


## A new town, with the player as they made themselves, waking at home on the first morning.
func new_life(called: String, sex: String, look: Dictionary, seed_value: int = 0) -> void:
	_take(Sim.new_game(seed_value if seed_value != 0 else randi()))
	# Nothing has happened yet, so this is who was born and not a change to a life.
	World.me().name = called
	World.me().sex = sex
	looks = {World.player_id: look}
	life = lives.fresh()
	_begin()
	_first_morning()
	player.stand_where_i_am()
	town.things.sync()


## False when the life cannot be read. Then nothing has changed.
func go_on(id: String) -> bool:
	var got: Dictionary = lives.wake(id, World.player_id)
	if got.is_empty():
		return false
	_take(got.sim)
	looks = got.looks
	life = id
	_begin()
	return true


func _take(s: Sim) -> void:
	var old: Sim = World.sim
	World.use_sim(s)
	Lives.free_of(old)


func _begin() -> void:
	World.speed = 1.0
	World.paused = false
	playing = true
	town.renew(looks)
	player = Player.new()
	add_child(player)
	player.setup(town)
	_show_player(true)
	_keep_in = float(Data.dict("play").save_every_s)
	screens.show_play(player)
	var now: Dictionary = World.me().activity
	if now.get("verb", "") == "nursed":
		var owed: float = ((World.sim.system(&"needs") as Object).call("inner", World.me()) as Dictionary).bill
		screens.nursed({"cause": now.cause, "bill": int(Data.dict("needs").rescue.bill), "owed": int(owed)})


## Through the same verbs as any other day: over to the bed, a few minutes in it, and up again.
func _first_morning() -> void:
	var bed: String = "home/bed_2"
	World.ask(&"move_to", {"pos": World.sim.map.standing(World.sim.map.fixtures[bed].pos), "find_way": true})
	for n: int in 40:
		if World.sim.can_reach_fixture(World.me(), bed) and World.me().path.is_empty():
			break
		World.sim.step(0.1)
	World.ask(&"sleep", {"object": bed})
	_wake_in = float(Data.dict("play").first_wake_s)


## Writes the life down. The simulation is the same as if it had never stopped.
func keep() -> bool:
	if not playing:
		return false  # asked for just before the life was left, which kept it already
	kept = lives.keep(life, World.me().name, World.sim, looks)
	_keep_in = float(Data.dict("play").save_every_s)
	return kept


## Closes the game. A life that cannot be kept stays open the first time, on a screen that says so.
func leave() -> void:
	if playing and not keep() and not screens.page is PausePage:
		screens.show_pause()
		return
	get_tree().quit()


func pause(on: bool) -> void:
	World.paused = on
	if on:
		keep()


func change_level() -> void:
	Settings.apply(get_viewport())
	town.level(Settings.level())
	if player != null:
		player.camera.eye.far = float(Settings.level().view_m)


# --- While it runs ---

func _process(delta: float) -> void:
	if not built:
		return
	if not playing:
		_turned += delta * 0.03
		var middle: Vector3 = Vector3(-14, 1.8, 2)
		_backdrop.look_at_from_position(middle + Vector3(cos(_turned + 0.5) * 17.0, 3.6, sin(_turned + 0.5) * 4.0 - 1.0), middle + Vector3(-4, 0.2, -5))
		_backdrop.fov = 58
		return
	if World.paused:
		return
	_mind_speed(delta)
	_keep_in -= delta
	if _keep_in <= 0.0 and not keep():
		screens.hud.tell(Words.NOT_KEPT)


## Time runs faster while the lone player sleeps or is nursed. See docs/decisions.md, 6.
func _mind_speed(delta: float) -> void:
	var s: Dictionary = Data.dict("play").speed
	var want: float = 1.0
	if _wake_in >= 0.0:  # the very first waking, with the eyes only just open
		_wake_in -= delta
		if _wake_in < 0.0 and World.me().activity.get("verb", "") == "sleep":
			World.ask(&"sleep", {"wake": true})
		return
	match World.me().activity.get("verb", ""):
		"sleep": want = float(s.asleep)
		"nursed": want = float(s.nursed)
		"faint": want = float(s.fainted)
	if want < World.speed:
		World.speed = want  # the day begins at its own pace
	else:
		World.speed = lerpf(World.speed, want, 1.0 - exp(-delta * float(s.ease) * 0.5))


func _on_event(e: Dictionary) -> void:
	if not playing or int(e.actor) != World.player_id:
		return
	match e.type:
		&"rescued":
			screens.nursed(e.data)
		&"woke":
			World.speed = 1.0
			if player != null:
				player.stand_where_i_am.call_deferred()
			keep.call_deferred()


func _show_player(on: bool) -> void:
	var v: PersonView = town.people.view(World.player_id)
	if v != null:
		v.visible = on


# --- Pictures and tests ---

## Sets up a view for tools/shot.sh: view=start|make|lives|play, at=x,z  look=x,y,z  hour=12  say=text  level=low
func shot(o: Dictionary) -> void:
	while not built:
		await get_tree().process_frame
	var view: String = o.get("view", "play")
	lives.folder = "user://shots"
	if o.has("level"):
		Settings.values.level = o.level
		change_level()
	if view == "start":
		return
	if view == "make":
		screens.show_make()
		return
	if view == "lives":
		screens.show_lives()
		return
	new_life("Ada", o.get("sex", "f"), {"tone": 0.45, "hair": "bob", "outfit": 0}, int(o.get("seed", "1")))
	World.ask(&"sleep", {"wake": true})
	if o.has("hour"):
		pass_until(float(o.hour))
	if o.has("at"):
		var a: PackedStringArray = String(o.at).split(",")
		put_player(Vector3(float(a[0]), 0, float(a[1])))
	if o.has("look"):
		var l: PackedStringArray = String(o.look).split(",")
		player.face(Vector3(float(l[0]), 0, float(l[2])), float(o.get("pitch", "-0.12")))
	town.light.update(true)
	town.things.sync()
	screens.clear_dark()
	if o.has("then"):
		screens.act_out(String(o.then))
	if o.has("tour"):
		await _tour(String(o.tour), String(o.out))


## Many pictures in one run: tour=name@x,z>x,y,z@hour@then|name@...   out=folder. An empty part changes nothing.
func _tour(text: String, folder: String) -> void:
	for stop: String in text.split("|", false):
		var s: PackedStringArray = (stop + "@@@").split("@")
		if s[2] != "":
			pass_until(float(s[2]))
		if s[1] != "":
			var way: PackedStringArray = s[1].split(">")
			var a: PackedStringArray = way[0].split(",")
			put_player(Vector3(float(a[0]), 0, float(a[1])))
			var l: PackedStringArray = way[1].split(",")
			player.face(Vector3(float(l[0]), 0, float(l[2])), float(l[1]))
		town.light.update(true)
		for n: int in 3:
			await get_tree().process_frame
		if s[3] != "":
			_do(s[3])
		for n: int in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [folder, s[0]])
		print("%s: %s, %d draw calls, %d triangles" % [s[0], Words.clock(World.sim.clock), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])


## Lets the hours go by quickly.
func pass_until(hour: float) -> void:
	var want: float = floorf(World.sim.clock.t / Clock.per_day()) * Clock.per_day() + hour * 60.0
	if want < World.sim.clock.t:
		want += Clock.per_day()
	var was: float = World.sim.tick_min
	World.sim.tick_min = 0.5
	World.sim.step(want - World.sim.clock.t)
	World.sim.tick_min = was


## Walks there by the paths while the clock runs fast, as anybody would.
func put_player(at: Vector3) -> void:
	var place: String = World.sim.map.place_at(at)
	if place != "street" and place != World.me().place:
		World.ask(&"move_to", {"place": place, "run": true})
		_until_there()
	World.ask(&"move_to", {"pos": at, "run": true, "find_way": true})
	_until_there()
	player.stand_where_i_am()


func _until_there() -> void:
	for n: int in 2000:
		if World.me().path.is_empty():
			return
		World.sim.step(0.1)


func _do(what: String) -> void:
	for one: String in what.split(";", false):
		if one.begins_with("aim:"):
			_aim(one.get_slice(":", 1))
		else:
			screens.act_out(one)


## Points the eye at a thing of this kind nearby.
func _aim(kind: String) -> void:
	for id: int in town.things.views:
		if World.sim.item(id).kind != kind or not World.sim.near(World.me(), town.things.views[id].global_position, 4.0):
			continue
		for n: int in 20:
			var to: Vector3 = town.things.views[id].middle() - player.camera.eye.global_position
			player.face(player.global_position + Vector3(to.x, 0, to.z), asin(to.normalized().y))
		player.look()
		return
