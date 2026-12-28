class_name Intents extends RefCounted
## Checks the shape of an intent against data/verbs.json before any system sees it.


## Returns "" when the intent is well formed, else a failure reason.
static func check(verb: StringName, args: Dictionary) -> String:
	var all: Dictionary = Data.dict("verbs")
	if not all.has(String(verb)):
		return "no_such_verb"
	var need: Dictionary = all[String(verb)].need
	var may: Dictionary = all[String(verb)].may
	for k: String in need:
		if not args.has(k):
			return "bad_args"
	for k: Variant in args:
		var kind: String = need.get(str(k), may.get(str(k), ""))
		if not _fits(kind, args[k]):
			return "bad_args"
	return ""


static func _fits(kind: String, v: Variant) -> bool:
	match kind:
		"int": return v is int
		"num": return (v is int or v is float) and is_finite(float(v))
		"bool": return v is bool
		"text": return v is String or v is StringName
		"vec3": return v is Vector3 and (v as Vector3).is_finite()
	return false
