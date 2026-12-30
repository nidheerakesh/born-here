class_name KitchenExtras extends Node3D
## Round the food: flame, knob, tap, falling water, the light over the counter, the bag, the label.

var kitchen: Kitchen
var _light: SpotLight3D
var _stream: MeshInstance3D
var _stream_left: float = 0.0
var _stream_to: float = 0.0
var _bag: Node3D
var _label: KitchenLabel = KitchenLabel.new()
var _clock: float = 0.0
var _parts: Dictionary = {}

static var _k: Dictionary = Data.dict("kitchen")


func setup(the_kitchen: Kitchen) -> void:
	kitchen = the_kitchen
	add_child(_label)
	kitchen.told.connect(_label.tell)
	_light = SpotLight3D.new()
	_light.light_color = Color(1.0, 0.90, 0.74)
	# The browser's renderer adds light up in another way and comes out brighter.
	_light.light_energy = 0.9 if RenderingServer.get_current_rendering_method() == "gl_compatibility" else 2.4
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


func open() -> void:
	_label.open()
	_parts.clear()
	for name_in: String in ["stove_flame_1", "stove_flame_2", "stove_flame_3", "stove_flame_4", "stove_knob_3", "tap_stream", "tap_handle"]:
		_parts[name_in] = kitchen.part(name_in)


func close() -> void:
	_label.close()
	_stream.visible = false
	if _parts.get("tap_stream") != null:
		(_parts.tap_stream as Node3D).visible = false
	_parts.clear()
	if _bag != null:
		_bag.visible = false


func show_bag(on: bool) -> void:
	if on and _bag == null:
		_bag = HeldView.thing("basket")
		add_child(_bag)
	if _bag != null:
		_bag.visible = on
		_bag.global_position = kitchen.plan.bag_at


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
	var knob: Node3D = _parts.stove_knob_3
	if knob != null:
		knob.rotation.z = lerp_angle(knob.rotation.z, -0.8 * heat, 0.3)


func _water() -> void:
	if _parts.tap_stream != null:
		(_parts.tap_stream as Node3D).visible = kitchen.bench.tap_open
	var h: Node3D = _parts.tap_handle
	if h != null:
		h.rotation.y = lerp_angle(h.rotation.y, 0.9 if kitchen.bench.tap_open else 0.0, 0.25)
