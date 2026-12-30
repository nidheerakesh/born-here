class_name FakeModel extends RefCounted
## Stands in for a language model. `answer` decides what comes back.

var asked: Array[Dictionary] = []   # {id, kind, facts, system}
var answer: Callable                # (ask) -> {text, error} or null for no answer yet
var late: int = 0                   # looks before an answer comes
var _out: Array[Dictionary] = []


func _init(how: Callable, wait: int = 0) -> void:
	answer = how
	late = wait


func start(id: int, messages: Array[Dictionary]) -> void:
	var a: Dictionary = {"id": id, "system": messages[0].content, "facts": JSON.parse_string(messages[1].content), "wait": late}
	a["kind"] = "line" if a.facts.has("they_said") else "react" if a.facts.has("just_happened") else "plan" if a.facts.has("may_do") else "life"
	asked.append(a)
	_out.append(a)


func poll() -> Array[Dictionary]:
	var done: Array[Dictionary] = []
	for a: Dictionary in _out.duplicate():
		a.wait -= 1
		if a.wait > 0:
			continue
		_out.erase(a)
		var r: Variant = answer.call(a)
		if r != null:
			done.append((r as Dictionary).merged({"id": a.id}))
	return done
