class_name Settings extends RefCounted
## What the person at the computer has chosen. Kept in user://settings.json.

## RenderingDevice.DEVICE_TYPE_DISCRETE_GPU, by number because the browser build does not know that class.
const OWN_CHIP: int = 2
const FILE: String = "user://settings.json"

static var values: Dictionary = {}


static func read() -> void:
	values = {"level": "", "mouse": 1.0, "invert": false, "full_screen": not OS.has_feature("web"), "keys_shown": false}
	if FileAccess.file_exists(FILE):
		var got: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE))
		if got is Dictionary:
			values.merge(got, true)
	if not (Data.dict("play").levels as Dictionary).has(values.level):
		values.level = level_for(RenderingServer.get_video_adapter_type())


## Low for graphics inside the processor, or none at all. A graphics chip of its own gets Medium.
static func level_for(chip: int) -> String:
	if OS.has_feature("web"):
		return "low"
	return "medium" if chip == OWN_CHIP else "low"


static func keep() -> void:
	var f: FileAccess = FileAccess.open(FILE, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(values, " "))


static func get_value(key: String) -> Variant:
	if values.is_empty():
		read()
	return values[key]


static func level() -> Dictionary:
	return Data.dict("play").levels[get_value("level")]


## Everything about drawing that is not part of the town itself.
static func apply(view: Viewport) -> void:
	var l: Dictionary = level()
	var plain: bool = TownLight.is_plain()  # it has neither the sharper scaling nor FXAA
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if float(l.scale) < 1.0 and not plain else Viewport.SCALING_3D_MODE_BILINEAR
	view.scaling_3d_scale = float(l.scale)
	view.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][clampi(maxi(int(l.msaa), 1 if plain else 0), 0, 2)]
	view.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if l.fxaa and not plain else Viewport.SCREEN_SPACE_AA_DISABLED
	view.mesh_lod_threshold = float(l.lod)
	RenderingServer.directional_shadow_atlas_set_size(int(l.shadow_size), true)


static func apply_window() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var want: DisplayServer.WindowMode = DisplayServer.WINDOW_MODE_FULLSCREEN if get_value("full_screen") else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != want:
		DisplayServer.window_set_mode(want)
