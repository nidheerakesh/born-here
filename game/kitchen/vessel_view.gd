class_name VesselView extends Node3D
## One pot, pan, bowl, plate or board with the food in it. Reads FoodPieces and draws; decides nothing.

const MODELS: Dictionary = {"pot": "props/pot", "pan": "props/pan", "steam": "props/steam", "bowl": "props/bowl", "plate": "props/plate", "board": "props/board"}
const PUFFS: int = 14

var id: int
var food: FoodPieces
## Seconds of steady running, for things that ease in.
var tilt_down: Vector3 = Vector3.DOWN
var stirred: float = 0.0
## How hard it boils and fries, 0 to 1. Also read by the sound.
var boil: float = 0.0
var fry: float = 0.0
var smoke: float = 0.0

var _many: Dictionary = {}
## The numbers last given to each of them, and whether all of them must be written again.
var _rows: Dictionary = {}
var _all_new: bool = true
var _liquid: MeshInstance3D
var _oil: MeshInstance3D
var _bed: MeshInstance3D
var _steam: MultiMeshInstance3D
var _smoke: MultiMeshInstance3D
var _seen: int = -1
var _seen_mix: Vector2 = Vector2(-1, -1)
var _dirty: bool = true

static var _k: Dictionary = Data.dict("kitchen")


func setup(item: Item, f: FoodPieces) -> void:
	id = item.id
	food = f
	for row: Array in FoodMeshes.parts(MODELS[item.kind]):
		var m: MeshInstance3D = MeshInstance3D.new()
		m.mesh = row[0]
		m.transform = row[1]
		add_child(m)


## Call after the simulation was read. Finds out what must be made anew.
func refresh() -> void:
	var m: Dictionary = food.mix
	if m.is_empty():
		return
	var heights: Vector2 = Vector2(m.bed, m.level)
	if food.changed != _seen or heights.distance_to(_seen_mix) > 0.0004:
		LooseMotion.settle(food)
		_seen_mix = heights
	_seen = food.changed
	_dirty = true
	_all_new = true
	var hot: bool = food.temp_c > 93.0 and food.heat > 0
	var wet: bool = food.water > 3.0
	boil = clampf((food.temp_c - 92.0) / 8.0, 0.0, 1.0) * [0.0, 0.3, 0.7, 1.0][food.heat] if hot and food.water > 8.0 and food.kind != "steam" else 0.0
	var solid: bool = food.pieces.any(func(p: FoodPieces.Piece) -> bool: return p.brown < 1.4)
	fry = clampf((food.temp_c - 105.0) / 80.0, 0.0, 1.0) if not wet and solid and food.kind in ["pan", "pot"] else 0.0
	smoke = clampf((float(m.brown) - 0.85) * 1.6, 0.0, 1.0) * clampf((food.temp_c - 110.0) / 60.0, 0.0, 1.0)
	if food.oil > 1.0 and food.temp_c > 215.0 and not wet:
		smoke = maxf(smoke, clampf((food.temp_c - 215.0) / 50.0, 0.0, 0.5))
	_liquids()
	_bed_of_grains()
	_vapour()


## Every frame while something moves.
func draw() -> void:
	if not _dirty:
		return
	_dirty = false
	var rows: Dictionary = {}
	for p: FoodPieces.Piece in food.pieces:
		if p.form == "melt" or p.held:
			continue
		var key: String = FoodMeshes.key_of(p)
		if not rows.has(key):
			rows[key] = [] as Array[FoodPieces.Piece]
		rows[key].append(p)
	for key: String in _many:
		if not rows.has(key):
			(_many[key] as MultiMeshInstance3D).visible = false
	for key: String in rows:
		_draw_many(key, rows[key])
	_all_new = false


func touch() -> void:
	_dirty = true


func _draw_many(key: String, some: Array[FoodPieces.Piece]) -> void:
	var d: Dictionary = FoodMeshes.of(some[0])
	var node: MultiMeshInstance3D = _many.get(key)
	if node == null:
		node = MultiMeshInstance3D.new()
		node.multimesh = MultiMesh.new()
		node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		node.multimesh.use_colors = true  # the browser's renderer loses the colours of the mesh without these
		node.multimesh.use_custom_data = true
		node.multimesh.mesh = d.mesh
		node.material_override = d.paint
		if some[0].form in ["loose", "curd"]:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.custom_aabb = AABB(Vector3(-0.3, -0.05, -0.3), Vector3(0.6, 0.6, 0.6))
		add_child(node)
		_many[key] = node
	node.visible = true
	if node.multimesh.instance_count < some.size():
		node.multimesh.instance_count = nearest_po2(some.size())
	node.multimesh.visible_instance_count = some.size()
	var gloss: float = 0.85 if food.oil > 2.0 or food.water > 5.0 else 0.35
	var out: PackedFloat32Array = _rows.get(key, PackedFloat32Array())
	var fresh: bool = _all_new or out.size() != node.multimesh.instance_count * 20 or int(node.get_meta("n", -1)) != some.size()
	out.resize(node.multimesh.instance_count * 20)
	node.set_meta("n", some.size())
	for n: int in some.size():
		var p: FoodPieces.Piece = some[n]
		if not fresh and p.at == p.drawn_at and p.turn == p.drawn_turn:
			continue
		p.drawn_at = p.at
		p.drawn_turn = p.turn
		var t: Transform3D = place_of(p, d)
		var o: int = n * 20
		var b: Basis = t.basis
		out[o] = b.x.x; out[o + 1] = b.y.x; out[o + 2] = b.z.x; out[o + 3] = t.origin.x
		out[o + 4] = b.x.y; out[o + 5] = b.y.y; out[o + 6] = b.z.y; out[o + 7] = t.origin.y
		out[o + 8] = b.x.z; out[o + 9] = b.y.z; out[o + 10] = b.z.z; out[o + 11] = t.origin.z
		out[o + 12] = 1.0; out[o + 13] = 1.0; out[o + 14] = 1.0; out[o + 15] = 1.0
		out[o + 16] = p.cook; out[o + 17] = p.brown; out[o + 18] = gloss; out[o + 19] = p.q
	node.multimesh.buffer = out
	_rows[key] = out
	if some[0].form == "fried":
		node.material_override.render_priority = -1 if float(food.mix.level) > 0.012 else 1


## Where a piece is drawn, from its place and the size its cooking gave it.
func place_of(p: FoodPieces.Piece, d: Dictionary) -> Transform3D:
	var size: Vector3 = d.scale
	var at: Vector3 = p.at
	match p.form:
		"loose":
			if _k.loose[p.kind].has("swell"):
				size *= Vector3(1.0 + minf(p.hyd, 2.4) * 0.16, 1.0 + minf(p.hyd, 2.4) * float(_k.loose[p.kind].swell), 1.0 + minf(p.hyd, 2.4) * float(_k.loose[p.kind].swell)) * (1.0 - p.mush * 0.3)
			size *= 0.9 + 0.2 * p.q
		"curd":
			size *= clampf(pow(p.g / float(_k.curd_g), 0.333), 0.5, 1.7) * (0.8 + 0.45 * p.q)
		"fried":
			size *= clampf(pow(p.g / 50.0, 0.4), 0.3, 1.3)
		"ball":
			size *= clampf(pow(p.g * 0.36, 0.3333), 1.2, 7.0) * 0.01
		"omelette", "flat":
			return _round(p)
		_:
			var one: float = float(_k.pieces[p.kind].one) / float(_k.pieces[p.kind].n[FoodPieces.size_step(p.size)])
			size *= clampf(pow(p.g / one, 0.3333), 0.35, 1.25)
			size *= Vector3(1.0 + p.mush * 0.14, 1.0 - p.mush * 0.35, 1.0 + p.mush * 0.14)
	var b: Basis = Basis(p.turn).scaled_local(size)
	return Transform3D(b, at - b * (d.centre as Vector3))


## A round lies on the floor of the vessel, as wide as its weight makes it.
func _round(p: FoodPieces.Piece) -> Transform3D:
	var all: float = 0.0
	for q: FoodPieces.Piece in food.pieces:
		all += q.grams()
	var thin: float = 0.0065 if p.form == "flat" and int(food.mix.dough) == 1 else 0.0085
	var r: float = minf(sqrt(all / 1000000.0 / (PI * thin)), food.shape.low_r * 0.97)
	var h: float = all / 1000000.0 / (PI * r * r)
	return Transform3D(Basis(Vector3.UP, p.q * TAU).scaled_local(Vector3(r, clampf(h, 0.003, 0.03), r)), Vector3(0, food.shape.floor_y + 0.0008, 0))


func _surface(name: String, first: int) -> MeshInstance3D:
	var m: MeshInstance3D = MeshInstance3D.new()
	m.mesh = FoodMeshes.surface()
	var paint: ShaderMaterial = ShaderMaterial.new()
	paint.shader = FoodMeshes.shader(name)
	paint.render_priority = first
	m.material_override = paint
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.custom_aabb = AABB(Vector3(-1, -1, -1), Vector3(2, 2, 2))
	add_child(m)
	return m


func _liquids() -> void:
	var m: Dictionary = food.mix
	var s: VesselShape = food.shape
	var ml: float = food.water + food.milk * 0.13
	var show_it: bool = ml > 1.0 and food.kind != "steam" and (float(m.level) > 0.0 or float(m.bed) <= 0.0)
	if show_it and _liquid == null:
		_liquid = _surface("liquid", 0)
	if _liquid != null:
		_liquid.visible = show_it
	if show_it:
		var level: float = m.level
		var r: float = s.radius(level) - 0.0005
		if s.flat or level < 0.004:
			r = minf(s.low_r, sqrt((ml + food.oil) / 1000000.0 / (PI * float(_k.pool.thin_m))))
			level = maxf(level, 0.0012)
		if s.flat:
			r = minf(r, s.half.y * 0.95)
		_liquid.position = Vector3(0, s.floor_y + level, 0)
		_liquid.scale = Vector3(r, 1, r)
		var c: Color = m.colour
		c.a = maxf(float(m.alpha), 0.16)
		var p: ShaderMaterial = _liquid.material_override
		p.set_shader_parameter("colour", c)
		p.set_shader_parameter("boil", boil)
		p.set_shader_parameter("thick", float(m.thick))
		p.set_shader_parameter("setting", clampf(float(m.set) * 1.2, 0.0, 1.0))
		p.set_shader_parameter("oil", clampf(food.oil / 40.0, 0.0, 0.9) if food.oil > 1.0 else 0.0)
		p.set_shader_parameter("turned", stirred)
	var film: bool = food.oil > 1.0 and not show_it and food.kind != "steam" and float(m.bed) <= 0.0
	if film and _oil == null:
		_oil = _surface("liquid", 0)
	if _oil != null:
		_oil.visible = film
	if film:
		var deep: float = s.level(food.oil) if food.oil > 60.0 else 0.0
		var r: float = minf(s.radius(deep) * 0.985, sqrt(food.oil / 1000000.0 / (PI * float(_k.pool.oil_m))))
		if s.flat:
			r = minf(r, s.half.y * 0.95)
		_oil.position = Vector3(0, s.floor_y + maxf(deep, 0.0009), 0)
		_oil.scale = Vector3(r, 1, r)
		var p: ShaderMaterial = _oil.material_override
		p.set_shader_parameter("colour", Color(0.93, 0.66, 0.13, 0.36 + clampf(food.oil / 200.0, 0.0, 0.35)).lerp(Color(0.12, 0.06, 0.02, 0.8), smoke * 0.8))
		p.set_shader_parameter("oil", 2.0)
		p.set_shader_parameter("shimmer", clampf((food.temp_c - 90.0) / 110.0, 0.0, 1.0))
		p.set_shader_parameter("boil", fry * 0.12 if not food.pieces.is_empty() else 0.0)


func _bed_of_grains() -> void:
	var m: Dictionary = food.mix
	var show_it: bool = float(m.bed) > 0.0
	if show_it and _bed == null:
		_bed = _surface("bed", 0)
	if _bed != null:
		_bed.visible = show_it
	if not show_it:
		return
	var s: VesselShape = food.shape
	var kind: String = m.bed_kind
	var c: Array = Ingredients.kinds[kind].col
	var raw: Color = Color8(int(c[0]), int(c[1]), int(c[2]))
	var p: ShaderMaterial = _bed.material_override
	var r: float = s.radius(m.bed)
	if s.flat or float(m.bed) < 0.003:
		r = minf(r, sqrt(float(m.bed_ml) / 1000000.0 / (PI * 0.004)))
	_bed.position = Vector3(0, s.floor_y + float(m.bed), 0)
	_bed.scale = Vector3(r, 1, r)
	p.set_shader_parameter("colour", raw.lerp(Color(1.0, 0.975, 0.93), float(m.bed_cook) * 0.8) if kind == "rice" else raw)
	p.set_shader_parameter("grain_mm", {"rice": 5.2 + 2.2 * float(m.bed_cook), "lentils": 4.6 + 1.6 * float(m.bed_cook)}.get(kind, 1.6))
	p.set_shader_parameter("slender", {"rice": 0.40, "lentils": 0.92}.get(kind, 0.9))
	p.set_shader_parameter("brown", float(m.bed_brown))
	p.set_shader_parameter("mush", clampf(float(m.bed_mush), 0.0, 1.0) if kind != "flour" else 0.8)
	p.set_shader_parameter("shine", clampf(float(m.bed_cook) * 0.7 + (0.3 if food.oil > 2.0 else 0.0), 0.0, 1.0))
	p.set_shader_parameter("dome", 0.0 if float(m.level) > float(m.bed) else float(_k.bed.dome_m) * clampf(1.0 - float(m.bed_mush), 0.2, 1.0))


func _vapour() -> void:
	var hot: float = clampf((food.temp_c - 55.0) / 45.0, 0.0, 1.0)
	var wet: bool = food.water > 2.0 or food.pieces.any(func(p: FoodPieces.Piece) -> bool: return p.brown < 0.8)
	var steam: float = hot * (0.20 + 0.5 * boil + 0.22 * fry) if wet and not food.pieces.is_empty() or food.water > 5.0 else 0.0
	if food.kind == "steam" and food.temp_c > 85.0:
		steam = 0.6
	_steam = _puffs(_steam, steam, Color(1.0, 0.99, 0.97), 0.30 + 0.12 * boil)
	_smoke = _puffs(_smoke, smoke, Color(0.20, 0.18, 0.17), 0.52)


func _puffs(node: MultiMeshInstance3D, much: float, colour: Color, rise: float) -> MultiMeshInstance3D:
	if much < 0.03:
		if node != null:
			node.visible = false
		return node
	if node == null:
		node = MultiMeshInstance3D.new()
		node.multimesh = MultiMesh.new()
		node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		node.multimesh.use_custom_data = true
		node.multimesh.mesh = FoodMeshes.quad()
		node.multimesh.instance_count = PUFFS
		for n: int in PUFFS:
			node.multimesh.set_instance_transform(n, Transform3D.IDENTITY)
			node.multimesh.set_instance_custom_data(n, Color(fposmod(n * 0.618, 1.0), float(n) / PUFFS, fposmod(n * 0.381, 1.0), fposmod(n * 0.7548, 1.0)))
		var paint: ShaderMaterial = ShaderMaterial.new()
		paint.shader = FoodMeshes.shader("steam")
		paint.render_priority = 5
		node.material_override = paint
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.custom_aabb = AABB(Vector3(-0.4, -0.1, -0.4), Vector3(0.8, 1.2, 0.8))
		add_child(node)
	node.visible = true
	node.position.y = food.shape.floor_y + maxf(float(food.mix.level), 0.01)
	var p: ShaderMaterial = node.material_override
	colour.a = clampf(much * 0.42, 0.0, 0.6)
	p.set_shader_parameter("colour", colour)
	p.set_shader_parameter("rise", rise)
	p.set_shader_parameter("wide", food.shape.low_r)
	return node
