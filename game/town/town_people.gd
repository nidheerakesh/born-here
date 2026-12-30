class_name TownPeople extends Node3D
## One PersonView for everybody in the simulation, and what is being said right now.

var views: Dictionary[int, PersonView] = {}
## {person id: {text, to, left: seconds}}. Read by the screen, which draws it.
var speech: Dictionary[int, Dictionary] = {}
var _town: Town
var _looks: Dictionary = {}


func build(town: Town, looks: Dictionary) -> void:
	_town = town
	_looks = looks
	World.event.connect(_on_event)
	sync()


func renew(looks: Dictionary) -> void:
	_looks = looks
	speech.clear()
	for id: int in views.keys():
		views[id].free()
	views.clear()
	sync()


func _process(delta: float) -> void:
	sync()
	for id: int in speech.keys():
		speech[id].left -= delta
		if speech[id].left <= 0.0:
			speech.erase(id)


func sync() -> void:
	for p: Person in World.sim.people.values():
		if p.alive and not views.has(p.id):
			var v: PersonView = PersonView.new()
			add_child(v)
			v.setup(_town, p, _look_of(p))
			views[p.id] = v
		elif not p.alive and views.has(p.id):
			views[p.id].queue_free()
			views.erase(p.id)


func remake(id: int, look: Dictionary) -> void:
	_looks[id] = look
	for each: int in views.keys():
		if each == id or _is_kin(World.sim.person(each), id):
			views[each].free()
			views.erase(each)
	sync()


func _look_of(p: Person) -> Dictionary:
	if _looks.has(p.id):
		return _looks[p.id]
	for id: int in _looks:
		if _is_kin(p, id):
			return PersonView.relative(_looks[id])
	return {}


static func _is_kin(p: Person, id: int) -> bool:
	return (p.relations.get(id, {}) as Dictionary).get("kind", "") in ["child", "mother", "father", "sister", "brother"]


func view(id: int) -> PersonView:
	return views.get(id)


func _on_event(e: Dictionary) -> void:
	var v: PersonView = views.get(int(e.actor))
	if v == null:
		return
	var d: Dictionary = e.data
	match e.type:
		&"said":
			var s: Dictionary = Data.dict("play").speech
			var left: float = minf(float(s.seconds) + String(d.text).length() * float(s.per_letter), float(s.most))
			speech[v.person.id] = {"text": d.text, "to": int(d.get("to", 0)), "left": left}
			v.say(left * 0.7, views.get(int(d.get("to", 0))))
		&"gestured":
			v.gesture(d.kind, views.get(int(d.get("to", 0))))
		&"ate", &"drank":
			var by: int = int(d.get("fed_by", v.person.id))
			var clip: String = "eat" if e.type == &"ate" else "drink"
			if by != v.person.id and views.has(by):
				views[by].moment("feed", 3.0, {"person": v.body})
			v.moment(clip, 3.0)
		&"gave":
			v.moment("give", 1.6, {"person": views[int(d.to)].body} if views.has(int(d.to)) else {})
		&"took", &"bought":
			v.moment("take", 0.9)
		&"put":
			v.moment("take", 0.9)
