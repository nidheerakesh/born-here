extends Node3D
## Grey-box view of the running simulation: a capsule for each person.

var _bodies: Dictionary = {}


func _ready() -> void:
	for p: Person in World.sim.people.values():
		var m: MeshInstance3D = MeshInstance3D.new()
		var c: CapsuleMesh = CapsuleMesh.new()
		c.radius = 0.35
		c.height = 1.7
		m.mesh = c
		var l: Label3D = Label3D.new()
		l.text = p.name
		l.font_size = 90
		l.position.y = 1.6
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		m.add_child(l)
		add_child(m)
		_bodies[p.id] = m


func _process(_delta: float) -> void:
	for id: int in _bodies:
		_bodies[id].position = World.sim.person(id).pos + Vector3.UP * 0.85


func shot(options: Dictionary) -> void:
	World.sim.step(float(options.get("skip", "0")))
