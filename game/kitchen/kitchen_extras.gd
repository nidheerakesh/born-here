class_name KitchenExtras extends Node3D
## Round the food: flame, knob, tap, falling water, the light over the counter, the cloth, the label.

var kitchen: Kitchen
var _light: SpotLight3D
var _stream: MeshInstance3D
var _stream_left: float = 0.0
var _stream_to: float = 0.0
var _cloth: Node3D = Node3D.new()
## The same flame once more, wide enough to lick out round the vessel, and its light on the stove.
var _ring: MeshInstance3D = MeshInstance3D.new()
var _glow: MeshInstance3D = MeshInstance3D.new()
var _label: KitchenLabel = KitchenLabel.new()
var _clock: float = 0.0
var _parts: Dictionary = {}

static var _k: Dictionary = Data.dict("kitchen")


func setup(the_kitchen: Kitchen) -> void:
	kitchen = the_kitchen
	add_child(_label)
	kitchen.told.connect(func(t: String) -> void:
		if kitchen.shows_facts:
			_label.tell(t))
	_light = SpotLight3D.new()
	_light.light_color = Color(1.0, 0.90, 0.74)
	# The browser's renderer adds light up in another way and comes out brighter.
	_light.light_energy = 0.3 if RenderingServer.get_current_rendering_method() == "gl_compatibility" else 2.4
	_light.spot_range = 2.6
	_light.spot_angle = 52.0
	_light.spot_angle_attenuation = 0.7
	_light.spot_attenuation = 0.8
	_light.shadow_enabled = true
	_light.shadow_blur = 1.6
	_light.shadow_bias = 0.02
	_light.shadow_normal_bias = 0.6
	_light.light_specular = 0.8
	add_child(_light)
	_stream = MeshInstance3D.new()
	var c: CylinderMesh = CylinderMesh.new()
	c.top_radius = 0.0042
	c.bottom_radius = 0.0028
	c.height = 1.0
	c.radial_segments = 8
	c.rings = 1
	_stream.mesh = c
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.08
	_stream.material_override = m
	_stream.visible = false
	add_child(_stream)


	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)
	var quad: PlaneMesh = PlaneMesh.new()
	quad.size = Vector2(0.36, 0.36)
	_glow.mesh = quad
	var shine: ShaderMaterial = ShaderMaterial.new()
	shine.shader = load("res://game/kitchen/glow.gdshader")
	_glow.material_override = shine
	_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_glow)
	add_child(_cloth)
	for row: Array in [[Color("ece0c6"), 0.0, 1.0, 0.004], [Color("c65f45"), -0.455, 0.035, 0.005], [Color("c65f45"), 0.455, 0.035, 0.005]]:
		var strip: MeshInstance3D = MeshInstance3D.new()
		var box: BoxMesh = BoxMesh.new()
		box.size = Vector3(row[2], row[3], 1.0)
		strip.mesh = box
		strip.position = Vector3(row[1], 0.0, 0.0)
		var linen: StandardMaterial3D = StandardMaterial3D.new()
		linen.albedo_color = row[0]
		linen.roughness = 1.0
		strip.material_override = linen
		strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_cloth.add_child(strip)


func open() -> void:
	_label.open()
	_parts.clear()
	for name_in: String in ["stove_flame_1", "stove_flame_2", "stove_flame_3", "stove_flame_4", "stove_knob_1", "stove_knob_2", "stove_knob_3", "stove_knob_4", "tap_stream", "tap_handle"]:
		_parts[name_in] = kitchen.part(name_in)
	var flame: MeshInstance3D = _parts.stove_flame_3 as MeshInstance3D
	_ring.mesh = flame.mesh if flame != null else null
	for n: int in flame.mesh.get_surface_count() if flame != null else 0:
		_ring.set_surface_override_material(n, flame.get_active_material(n))


func close() -> void:
	_label.close()
	_stream.visible = false
	if _parts.get("tap_stream") != null:
		(_parts.tap_stream as Node3D).visible = false
	for n: int in [1, 2, 4]:  # the town turns only the third
		if _parts.get("stove_knob_%d" % n) != null:
			(_parts["stove_knob_%d" % n] as Node3D).rotation.z = 0.0
	_parts.clear()


func show_cloth() -> void:
	var plan: CounterPlan = kitchen.plan
	_cloth.global_transform = Transform3D(Basis(plan.right * plan.cloth_wide, Vector3.UP, plan.out * (float(_k.counter.deep_m) * 2.0 - 0.01)), plan.spot(plan.cloth_x + plan.cloth_wide * 0.5) + Vector3.UP * 0.003)


func did(what: String, about: Dictionary) -> void:
	if what != "pour" or not kitchen.views.has(about.get("vessel", 0)):
		return
	var kind: String = about.kind
	var v: VesselView = kitchen.views[about.vessel]
	if kind in ["oil", "milk"] or kind == "food" and v.food.water + v.food.oil > 5.0:
		_stream_left = 0.24
		_stream_to = v.global_position.y + v.food.shape.floor_y + float(v.food.mix.level)
		var c: Color = {"oil": Color(0.95, 0.72, 0.16, 0.85), "milk": Color(0.99, 0.98, 0.94, 0.98)}.get(kind, v.food.mix.colour)
		c.a = maxf(c.a, 0.6)
		(_stream.material_override as StandardMaterial3D).albedo_color = c


func step(delta: float) -> void:
	_clock += delta
	var plan: CounterPlan = kitchen.plan
	_light.look_at_from_position(plan.spot(kitchen.camera.along - 0.25, 0.62) + Vector3.UP * 1.12, plan.spot(kitchen.camera.along + 0.02, -0.02))
	_flame()
	_water()
	_stream_left -= delta
	_stream.visible = _stream_left > 0.0 and not kitchen.bench.held.is_empty()
	if _stream.visible:
		var from: Vector3 = kitchen.hand_at + Vector3.UP * 0.01
		_stream.global_position = Vector3(from.x, (from.y + _stream_to) * 0.5, from.z)
		_stream.scale = Vector3(1, maxf(from.y - _stream_to, 0.01), 1)
	_label.step(kitchen, delta)


func _flame() -> void:
	var heat: int = kitchen.bench.heat()
	for n: int in range(1, 5):
		var f: Node3D = _parts["stove_flame_%d" % n]
		if f != null:
			f.visible = heat > 0 and n == 3
			f.scale = Vector3(1, [1.0, 0.5, 0.85, 1.25][heat] * (1.0 + 0.08 * sin(_clock * 31.0) + 0.06 * sin(_clock * 47.0)), 1)
	for n: int in range(1, 5):  # one flame, so every knob is the same knob
		var knob: Node3D = _parts["stove_knob_%d" % n]
		if knob != null:
			knob.rotation.z = lerp_angle(knob.rotation.z, -0.8 * heat, 0.3)
	_round_the_pot(heat)


func _round_the_pot(heat: int) -> void:
	var v: VesselView = kitchen.views.get(kitchen.bench.on_stove())
	_ring.visible = heat > 0 and v != null
	_glow.visible = heat > 0
	if heat == 0:
		return
	var at: Vector3 = kitchen.plan.burner
	_glow.global_position = at + Vector3.DOWN * 0.012
	(_glow.material_override as ShaderMaterial).set_shader_parameter("heat", [0.0, 0.28, 0.45, 0.7][heat])
	if v != null:
		var tips: float = maxf(v.food.shape.low_r + 0.03, v.food.shape.top_r + [0.0, 0.0, 0.006, 0.014][heat])
		var wide: float = tips / 0.072  # where the tips of the flame are in its model
		_ring.global_position = at + Vector3.DOWN * 0.026
		_ring.rotation.y = 0.26
		_ring.scale = Vector3(wide, [0.0, 1.3, 2.0, 3.0][heat] * (1.0 + 0.10 * sin(_clock * 29.0) + 0.08 * sin(_clock * 43.0)), wide)


func _water() -> void:
	if _parts.tap_stream != null:
		(_parts.tap_stream as Node3D).visible = kitchen.bench.tap_open
	var h: Node3D = _parts.tap_handle
	if h != null:
		h.rotation.y = lerp_angle(h.rotation.y, 0.9 if kitchen.bench.tap_open else 0.0, 0.25)
