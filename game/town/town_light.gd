class_name TownLight extends Node3D
## Sun, moon, sky, haze, room light and lamps, all from the clock. The hours are rows of "sky" in data/play.json.

var env: Environment = Environment.new()
var sun: DirectionalLight3D = DirectionalLight3D.new()
var sky: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
## 0 at night to 1 by day, for anyone who needs to know.
var day: float = 1.0

var _town: Town
var _probes: Dictionary[ReflectionProbe, float] = {}
## {place: {lights: [], bulbs: []}}
var _rooms: Dictionary[String, Dictionary] = {}
var _next: float = 0.0
var _next_sky: float = 0.0
var _dark: StandardMaterial3D = StandardMaterial3D.new()
## Windows of a lit room, seen from the dark outside.
var _glow: StandardMaterial3D = StandardMaterial3D.new()
var _street_on: int = -1
var _reflect: float = 1.0
## What the light is multiplied by. The browser's renderer adds light up in another way and comes out brighter.
var _mild: Dictionary = {}


func build(town: Town) -> void:
	_town = town
	_mild = Data.dict("play").light["plain" if is_plain() else "full"]
	_dark.albedo_color = Color(0.86, 0.82, 0.74)
	_dark.roughness = 0.4
	_glow.albedo_color = Color(1.0, 0.72, 0.38, 0.75)
	_glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glow.emission_enabled = true
	_glow.emission = Color(1.0, 0.66, 0.32)
	_glow.emission_energy_multiplier = 0.9
	sky.ground_bottom_color = Color(0.22, 0.21, 0.17)
	sky.sun_angle_max = 3.0
	sky.sky_cover = load(Town.DIR + "tex/clouds.png") as Texture2D
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	# About half of the fill light is a warm cream, so shade stays rich instead of turning blue.
	env.ambient_light_sky_contribution = 0.45
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 3.0
	env.ssao_intensity = 1.0
	env.fog_enabled = true
	env.fog_density = float(Data.dict("play").haze_density)
	env.fog_sky_affect = 0.0
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun.shadow_enabled = true
	sun.light_angular_distance = 0.5
	add_child(sun)
	for id: String in town.buildings:
		var b: Node3D = town.buildings[id]
		for p: ReflectionProbe in b.find_children("RoomProbe", "ReflectionProbe", true, false):
			_probes[p] = p.ambient_color_energy
		for o: OmniLight3D in b.find_children("*", "OmniLight3D", true, false):
			o.light_energy *= float(_mild.lamps)
		_rooms[id] = {"lights": b.find_children("*", "OmniLight3D", true, false), "bulbs": b.find_children("*_bulb", "MeshInstance3D", true, false), "glass": b.find_children("glass", "MeshInstance3D", true, false)}
	update(true)


## True for the simpler renderer that browsers and old graphics chips use.
static func is_plain() -> bool:
	return RenderingServer.get_current_rendering_method() == "gl_compatibility"


## Kept here so that the changed ones stay in use.
static var _fitted: Array[Shader] = []


## The plain renderer mixes colours as the screen shows them, so the painted colours, which are kept as
## amounts of light, have to be turned round first. Otherwise every wall and roof comes out too dark and strong.
static func fit_colours() -> void:
	if not is_plain():
		return
	for f: String in ResourceLoader.list_directory(Town.DIR + "mat"):
		if f.ends_with(".gdshader"):
			var s: Shader = load(Town.DIR + "mat/" + f)
			if not s.code.contains("OUTPUT_IS_SRGB") and s not in _fitted:
				_fitted.append(s)
				s.code = s.code.replace("COLOR.rgb", "pow(COLOR.rgb, vec3(0.4545))")


func level(l: Dictionary) -> void:
	sun.directional_shadow_max_distance = float(l.shadow_m)
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if int(l.shadow_bands) == 2 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_split_1 = 0.28 if int(l.shadow_bands) == 2 else 0.1
	env.ssao_enabled = l.ssao
	env.sky.radiance_size = Sky.RADIANCE_SIZE_64 if int(l.sky) == 64 else Sky.RADIANCE_SIZE_128
	_reflect = 1.0 if l.room_reflections else 0.0
	for id: String in _rooms:
		for o: OmniLight3D in _rooms[id].lights:
			_reach(o, float(l.lamp_m))
	for o: OmniLight3D in _town.scatter.lamps:
		_reach(o, float(l.lamp_m) * 1.6)
	update(true)


static func _reach(o: OmniLight3D, metres: float) -> void:
	o.distance_fade_enabled = true
	o.distance_fade_begin = metres
	o.distance_fade_length = metres * 0.3


func _process(delta: float) -> void:
	_next -= delta
	_next_sky -= delta
	if _next <= 0.0:
		update(_next_sky <= 0.0)


## Sets the light for the hour. The sky is repainted less often, because that costs more.
func update(with_sky: bool = false) -> void:
	_next = float(Data.dict("play").light_every_s)
	var now: Dictionary = at_hour(World.sim.clock.hour())
	day = now.day
	sun.rotation_degrees = Vector3(now.pitch, now.yaw, 0)
	sun.light_color = now.sun
	sun.light_energy = float(now.energy) * float(_mild.sun)
	sun.visible = float(now.energy) > 0.01
	env.ambient_light_energy = float(now.ambient) * float(_mild.fill)
	env.ambient_light_color = now.fill
	env.fog_light_color = now.haze
	for p: ReflectionProbe in _probes:
		p.ambient_color_energy = _probes[p] * float(now.room) * float(_mild.room)
		p.intensity = _reflect * lerpf(0.15, 1.0, day)
	if with_sky:
		_next_sky = float(Data.dict("play").sky_every_s)
		sky.sky_top_color = now.top
		sky.sky_horizon_color = now.low
		sky.sky_cover_modulate = now.clouds
		sky.ground_horizon_color = now.land
	_lamps(float(now.room))


## The row of the day for an hour, blended between the two nearest.
static func at_hour(h: float) -> Dictionary:
	var rows: Array = Data.dict("play").sky
	var i: int = 0
	while i < rows.size() - 2 and float(rows[i + 1].h) <= h:
		i += 1
	var a: Dictionary = rows[i]
	var b: Dictionary = rows[i + 1]
	var w: float = clampf(inverse_lerp(float(a.h), float(b.h), h), 0.0, 1.0)
	var out: Dictionary = {}
	for k: String in a:
		if a[k] is Array:
			out[k] = Color(a[k][0], a[k][1], a[k][2]).lerp(Color(b[k][0], b[k][1], b[k][2]), w)
		else:
			out[k] = lerpf(float(a[k]), float(b[k]), w)
	return out


## Street lamps go by the hour. A room is lit when it is dark and somebody is up in it, or it is open for work.
func _lamps(room: float) -> void:
	var l: Dictionary = Data.dict("play").lamps
	var on: int = 1 if World.sim.clock.between(l.street[0], l.street[1]) else 0
	if on != _street_on:
		_street_on = on
		for o: OmniLight3D in _town.scatter.lamps:
			o.visible = on == 1
			o.light_energy = float(l.street_energy) * float(_mild.lamps)
		for g: Node3D in _town.scatter.glasses:
			(g as GeometryInstance3D).material_override = null if on == 1 else _dark
	var up: Dictionary = {}
	if room < float(l.room_below):
		for p: Person in World.sim.living():
			if p.is_awake():
				up[p.place] = true
	for id: String in l.open_lit:  # places of work keep their lamps on while they are open
		if ThingFacts.open_now(id) == 1:
			up[id] = true
	for id: String in _rooms:
		var lit: bool = up.has(id)
		var shines: bool = lit and room < float(l.windows_below) and World.me() != null and World.me().place != id
		if _rooms[id].get("shines") != shines:
			_rooms[id].shines = shines
			for g: MeshInstance3D in _rooms[id].glass:
				g.material_override = _glow if shines else null
		if _rooms[id].get("lit") == lit:
			continue
		_rooms[id].lit = lit
		for o: OmniLight3D in _rooms[id].lights:
			o.visible = lit
		for b: MeshInstance3D in _rooms[id].bulbs:
			b.material_override = null if lit else _dark


func is_lit(place: String) -> bool:
	return _rooms.get(place, {}).get("lit", false)
