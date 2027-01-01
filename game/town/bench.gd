extends Node
## Walks a fixed route for a minute and prints how fast the pictures come. Started by tools/bench.sh.
## Options after -- : level=low|medium|high  seconds=15

const PARTS: Array[Dictionary] = [
	{"name": "Home, 07:00", "hour": 7.0, "way": [[-36, -10.5], [-37.5, -16.4], [-33, -13]]},
	{"name": "Street, 09:00", "hour": 9.0, "way": [[-36, -5.5], [-35.5, 0], [-6, 0]]},
	{"name": "Market, noon", "hour": 12.0, "way": [[14, 9], [7.5, 16.2], [20.5, 16.2]]},
	{"name": "Street, dusk", "hour": 18.6, "way": [[14, 4], [2, 0], [-30, 0]]}]
const WARM_S: float = 1.5

var _times: PackedFloat64Array = []
var _last: int = 0
var _measuring: bool = false


func _ready() -> void:
	var o: Dictionary = {}
	for a: String in OS.get_cmdline_user_args():
		o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	Settings.read()
	if o.has("level"):
		Settings.values.level = o.level
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var main: Node3D = (load("res://game/main.tscn") as PackedScene).instantiate()
	(main.get("lives") as Lives).folder = "user://bench"
	add_child(main)
	_run(main, float(o.get("seconds", "15")))


func _run(main: Node3D, seconds: float) -> void:
	await get_tree().process_frame
	await main.call("shot", {"level": Settings.get_value("level")})
	var view: Viewport = get_viewport()
	RenderingServer.viewport_set_measure_render_time(view.get_viewport_rid(), true)
	print("\nBorn Here, frame rate")
	print("Graphics chip  %s" % RenderingServer.get_video_adapter_name())
	print("Processor      %s" % OS.get_processor_name())
	print("Picture        %d x %d, drawn at %d%%, level %s\n" % [view.get_visible_rect().size.x if view is SubViewport else get_window().size.x, get_window().size.y, roundi(view.scaling_3d_scale * 100), Settings.level().name])
	print("%-16s %10s %12s %10s %12s %10s %10s" % ["", "average", "slowest 1%", "draws", "triangles", "chip ms", "code ms"])
	var walker: Walker = Walker.new()
	add_child(walker)
	var all: PackedFloat64Array = []
	for p: Dictionary in PARTS:
		var way: Array[Vector3] = []
		for w: Array in p.way:
			way.append(Vector3(w[0], 0, w[1]))
		main.call("pass_until", p.hour)
		main.call("put_player", way[0])
		walker.walk(main.get("player"), way, true)
		await get_tree().create_timer(WARM_S).timeout
		_times.clear()
		_last = 0
		_measuring = true
		var draws: float = 0.0
		var tris: float = 0.0
		var chip: float = 0.0
		var code: float = 0.0
		var n: int = 0
		var until: int = Time.get_ticks_msec() + int(seconds * 1000.0)
		while Time.get_ticks_msec() < until:
			await get_tree().process_frame
			draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
			tris += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
			chip += RenderingServer.viewport_get_measured_render_time_gpu(view.get_viewport_rid())
			code += (Performance.get_monitor(Performance.TIME_PROCESS) + Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0
			n += 1
		_measuring = false
		walker.stop()
		_print_row(p.name, _times, draws / n, tris / n, chip / n, code / n)
		all.append_array(_times)
	_print_row("Whole minute", all)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://bench.dat"))
	get_tree().quit()


func _process(_delta: float) -> void:
	if not _measuring:
		return
	var now: int = Time.get_ticks_usec()
	if _last != 0:
		_times.append((now - _last) / 1000.0)
	_last = now


## `times` are milliseconds from one picture to the next.
static func _print_row(called: String, times: PackedFloat64Array, draws: float = -1.0, tris: float = 0.0, chip: float = 0.0, code: float = 0.0) -> void:
	var sorted: PackedFloat64Array = times.duplicate()
	sorted.sort()
	var sum: float = 0.0
	for t: float in sorted:
		sum += t
	var worst: int = maxi(sorted.size() / 100, 1)
	var slow: float = 0.0
	for i: int in worst:
		slow += sorted[sorted.size() - 1 - i]
	var row: String = "%-16s %6.1f fps %8.1f fps" % [called, 1000.0 * sorted.size() / sum, 1000.0 * worst / slow]
	if draws >= 0.0:
		row += " %10d %12d %10.1f %10.1f" % [roundi(draws), roundi(tris), chip, code]
	print(row)
