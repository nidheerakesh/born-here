extends Node3D
## A kitchen to try things in: the real home, daylight, somebody at the stove and a full bag. Nothing in the
## game uses it. Run this scene, or take pictures of it with tools/shot.sh, see kitchen_shots.gd.

const BAG: Dictionary = {"egg": 300.0, "onion": 180.0, "potato": 240.0, "tomato": 210.0, "oil": 300.0, "fish": 200.0, "chilli": 30.0, "turmeric": 30.0, "milk": 500.0, "flour": 500.0}

var kitchen: Kitchen


func _ready() -> void:
	if get_tree().current_scene == self:
		start({})
		kitchen.closed.connect(func() -> void: get_tree().quit())


func start(o: Dictionary) -> void:
	var home: Node3D = (load("res://art/export/town/home.glb") as PackedScene).instantiate()
	add_child(home)
	home.position = World.sim.map.centre("home")
	for n: Node in home.find_children("*_flame_*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).visible = false
	(home.find_child("goods_shelf", true, false) as Node3D).visible = false  # painted food, as in the town
	for l: Node in home.find_children("*", "OmniLight3D", true, false):
		(l as OmniLight3D).visible = o.get("lamps", "0") == "1"
	var room: Node3D = (load("res://game/town/art_check.gd") as Script).new()
	add_child(room)
	room.call("_sky", String(o.get("time", "day")), o.get("low", "1") == "1")
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		for l: Node in room.find_children("*", "DirectionalLight3D", true, false):
			(l as DirectionalLight3D).light_energy *= 0.8
		for r: Node in home.find_children("*", "ReflectionProbe", true, false):
			(r as ReflectionProbe).ambient_color_energy *= 1.35
	var me: Person = World.me()
	me.place = "home"
	me.pos = World.sim.map.fixtures["home/stove"].pos + Vector3(0.62, 0, 0.62)
	for kind: String in BAG:
		World.sim.make_item(kind, BAG[kind], Sim.in_bag(me), me.key())
	kitchen = (load("res://game/kitchen/kitchen.tscn") as PackedScene).instantiate()
	kitchen.listening = o.is_empty()
	kitchen.building = home
	add_child(kitchen)
	kitchen.open("home/stove")


func shot(o: Dictionary) -> void:
	o.hands = "script"
	start(o)
	await KitchenShots.new(kitchen).run(o)
