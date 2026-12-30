@tool
extends EditorScenePostImport
## Finishes a town model: shared materials, solid boxes, lamps, marks and how far each part is drawn.
## The notes come from the model's "info" node, written by glb.py.

const MATERIALS: String = "res://art/export/town/mat/%s.tres"

## Nearer than this a building's own walls and roof cast its shadow, farther off its plain far version does: a few hundred triangles, not thousands.
const FULL_SHADOW_TO: float = 28.0


func _post_import(scene: Node) -> Object:
	var note: Node = scene.get_node_or_null("info")
	var info: Dictionary = {}
	if note != null:
		var extras: Dictionary = note.get_meta("extras", {})
		info = JSON.parse_string(String(extras.get("town", "{}")))
		scene.remove_child(note)
		note.free()
	for m: Node in scene.find_children("*", "MeshInstance3D", true, false):
		_mesh(m as MeshInstance3D, info)
	_plain_shadow(scene)
	_solids(scene, info)
	for l: Dictionary in info.get("lights", []):
		_light(scene, l)
	for k: String in info.get("points", {}):
		var mark: Marker3D = Marker3D.new()
		mark.name = k
		_add(scene, mark, info.points[k])
	if info.has("probe"):
		_probe(scene, info.probe)
	scene.set_meta("town", info.get("meta", {}))
	return scene


func _mesh(m: MeshInstance3D, info: Dictionary) -> void:
	for i: int in m.mesh.get_surface_count():
		var had: Material = m.mesh.surface_get_material(i)
		var path: String = MATERIALS % had.resource_name if had != null else ""
		if ResourceLoader.exists(path):
			m.mesh.surface_set_material(i, load(path) as Material)
	var n: String = m.name
	var ends: Dictionary = info.get("ends", {})
	if n.ends_with("_far"):
		m.visibility_range_begin = float(info.get("far_from", 60.0))
		m.visibility_range_begin_margin = 2.0
		m.visibility_range_end = float(info.get("far_to", 0.0))
	elif info.has("far_from"):
		m.visibility_range_end = float(info.far_from)
		m.visibility_range_end_margin = 2.0
	var best: String = ""                          # the longest name that fits says how far the part is drawn
	for k: String in ends:
		if n.begins_with(k) and k.length() > best.length():
			best = k
	if ends.has(best):                            # "" stands for every part
		m.visibility_range_end = float(ends[best])
		m.visibility_range_end_margin = 1.0
	var quiet: bool = n.contains("flame") or n.contains("glass")
	for k: String in info.get("no_shadow", []):    # "bed*" means every part whose name begins with bed
		quiet = quiet or (n == k if not k.ends_with("*") else n.begins_with(k.trim_suffix("*")))
	if quiet:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if n in info.get("hidden", []):
		m.visible = false


## Two shadow-only parts take over from the shell: shell_shadow near, far_shadow beyond. Hide them too if the building must cast none.
func _plain_shadow(scene: Node) -> void:
	var shell: MeshInstance3D = scene.find_child("shell", true, false) as MeshInstance3D
	var far: MeshInstance3D = scene.find_child("*_far", true, false) as MeshInstance3D
	if shell == null or far == null or shell.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		return
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for from: MeshInstance3D in [shell, far]:
		var caster: MeshInstance3D = MeshInstance3D.new()
		caster.name = "shell_shadow" if from == shell else "far_shadow"
		caster.mesh = from.mesh
		caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		caster.transform = from.transform
		if from == shell:
			caster.visibility_range_end = FULL_SHADOW_TO
		else:
			caster.visibility_range_begin = FULL_SHADOW_TO
			var mid: Vector3 = from.mesh.get_aabb().get_center()      # a little smaller, so that it never darkens the real walls
			caster.scale = Vector3(0.97, 0.985, 0.97)
			caster.position += Vector3(mid.x * 0.03, 0.0, mid.z * 0.03)
		scene.add_child(caster, true)
		caster.owner = scene


func _solids(scene: Node, info: Dictionary) -> void:
	var boxes: Array = info.get("boxes", [])
	if boxes.is_empty() and not info.has("sphere") and not info.has("walk_on"):
		return
	var body: Node = scene
	if scene is RigidBody3D:
		(scene as RigidBody3D).mass = float(info.get("mass", 1.0))
		(scene as RigidBody3D).freeze = true
	else:
		body = StaticBody3D.new()
		body.name = "Solid"
		_add(scene, body as Node3D, [0, 0, 0])
	if info.has("sphere"):
		var round_shape: CollisionShape3D = CollisionShape3D.new()
		var ball: SphereShape3D = SphereShape3D.new()
		ball.radius = float(info.sphere.radius)
		round_shape.shape = ball
		round_shape.name = "Ball"
		_add_under(body, round_shape, scene, info.sphere.at)
	for n: String in info.get("walk_on", []):       # uneven ground: its own faces are solid
		var land: CollisionShape3D = CollisionShape3D.new()
		land.shape = (scene.find_child(n, true, false) as MeshInstance3D).mesh.create_trimesh_shape()
		land.name = "Land"
		body.add_child(land, true)
		land.owner = scene
	for b: Dictionary in boxes:
		var shape: CollisionShape3D = CollisionShape3D.new()
		var box: BoxShape3D = BoxShape3D.new()
		box.size = _vec(b.size)
		shape.shape = box
		shape.name = String(b.get("tag", "Box"))
		body.add_child(shape, true)
		shape.owner = scene
		shape.position = _vec(b.at)
		if b.has("turn"):
			shape.rotation_degrees = _vec(b.turn)


func _add_under(body: Node, node: Node3D, scene: Node, at: Array) -> void:
	body.add_child(node, true)
	node.owner = scene
	node.position = _vec(at)


func _light(scene: Node, l: Dictionary) -> void:
	var lamp: OmniLight3D = OmniLight3D.new()
	lamp.name = l.name
	lamp.light_color = Color(1.0, 0.78, 0.52)
	lamp.light_energy = float(l.get("energy", 1.5))
	lamp.omni_range = float(l.get("range", 7.0))
	lamp.omni_attenuation = 1.2
	lamp.light_size = 0.08
	lamp.visible = false
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 35.0
	_add(scene, lamp, l.at)


func _probe(scene: Node, p: Dictionary) -> void:
	var probe: ReflectionProbe = ReflectionProbe.new()
	probe.name = "RoomProbe"
	probe.size = _vec(p.size) + Vector3(0.28, 0.1, 0.28)
	probe.interior = false
	probe.box_projection = true
	probe.max_distance = 20.0
	probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	var tone: Array = p.get("colour", [0.95, 0.90, 0.82])
	probe.ambient_color = Color(tone[0], tone[1], tone[2])
	probe.ambient_color_energy = float(p.get("energy", 1.0))
	probe.blend_distance = 0.01
	_add(scene, probe, p.at)


func _add(scene: Node, node: Node3D, at: Array) -> void:
	scene.add_child(node, true)
	node.owner = scene
	node.position = _vec(at)


func _vec(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])
