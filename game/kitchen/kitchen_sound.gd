class_name KitchenSound extends Node
## What the kitchen sounds like. Loops grow and fade with what the cooking does; hits follow the hands.

const DIR: String = "res://art/export/kitchen/"
const LOOPS: Array[String] = ["sizzle", "boil", "plops", "pour", "tap", "flame", "grains", "stir"]
## What the hands do, and what is heard: [sound, loudness in decibels, lowest and highest pitch].
const HITS: Dictionary = {
	"chop": ["chop", -4.0, 0.92, 1.12], "knock": ["knock", -6.0, 0.9, 1.15], "crack": ["crack", -4.0, 0.92, 1.1],
	"flatten": ["thud", -8.0, 0.7, 0.8], "back": ["thud", -14.0, 1.1, 1.3], "stove": ["light", -7.0, 0.95, 1.05],
	"pan": ["clang", -9.0, 0.95, 1.05], "pot": ["clang", -9.0, 0.78, 0.85], "steam": ["clang", -10.0, 0.88, 0.95],
	"bowl": ["clink", -11.0, 0.8, 0.9], "plate": ["clink", -11.0, 1.0, 1.1], "wood": ["knock", -9.0, 0.8, 0.95],
	"soft": ["thud", -10.0, 0.95, 1.1], "wet": ["drop", -8.0, 0.8, 1.2],
}
const QUIET_DB: float = -60.0

var _loops: Dictionary = {}
var _hits: Array[AudioStreamPlayer] = []
var _loud: Dictionary = {}
var _next: int = 0
## Seconds that a poured or stirred sound still goes on.
var _going: Dictionary = {"pour": 0.0, "grains": 0.0, "stir": 0.0}
var _new_food: float = 0.0


func _ready() -> void:
	for name_in: String in LOOPS:
		var s: AudioStreamWAV = load(DIR + name_in + ".wav") as AudioStreamWAV
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = int(s.get_length() * s.mix_rate)
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.stream = s
		p.volume_db = QUIET_DB
		add_child(p)
		_loops[name_in] = p
		_loud[name_in] = 0.0
	for n: int in 5:
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		add_child(p)
		_hits.append(p)


func hush() -> void:
	for name_in: String in LOOPS:
		(_loops[name_in] as AudioStreamPlayer).stop()
		_loud[name_in] = 0.0
	for k: String in _going:
		_going[k] = 0.0


func step(k: Kitchen, delta: float) -> void:
	_new_food = maxf(0.0, _new_food - delta * 0.5)
	var want: Dictionary = {"flame": [0.0, 0.18, 0.28, 0.42][k.bench.heat()], "tap": 0.55 if k.bench.tap_open else 0.0, "sizzle": 0.0, "boil": 0.0, "plops": 0.0}
	for v: VesselView in k.views.values():
		var much: float = clampf(v.food.grams() / 150.0, 0.25, 1.0)
		want.sizzle = maxf(want.sizzle, v.fry * much * 0.8 + (_new_food if v.fry > 0.05 else 0.0))
		var thick: float = v.food.mix.get("thick", 0.0)
		want.boil = maxf(want.boil, v.boil * (1.0 - thick * 0.8) * 0.8)
		want.plops = maxf(want.plops, v.boil * smoothstep(0.25, 0.7, thick) * 0.8)
	for s: String in _going:
		_going[s] = maxf(0.0, float(_going[s]) - delta)
		want[s] = 0.6 if _going[s] > 0.0 else 0.0
	for s: String in LOOPS:
		var p: AudioStreamPlayer = _loops[s]
		var now: float = lerpf(_loud[s], minf(want[s], 1.0), 1.0 - exp(-(14.0 if s in _going else 5.0) * delta))
		_loud[s] = now
		if now < 0.004:
			if p.playing:
				p.stop()
			continue
		p.volume_db = linear_to_db(now)
		if not p.playing:
			p.play(randf() * p.stream.get_length() * 0.9)


## How loud a loop is, 0 to 1. For tests.
func loud(name_in: String) -> float:
	return _loud[name_in]


func did(what: String, about: Dictionary, k: Kitchen) -> void:
	var v: VesselView = k.views.get(about.get("vessel", 0))
	match what:
		"pour":
			_going["pour" if about.kind in ["oil", "milk"] or about.kind == "food" and v != null and v.food.water + v.food.oil > 5.0 else "grains"] = 0.28
			_new_food = maxf(_new_food, 0.15)
		"stir": _going.stir = 0.45
		"drop":
			_new_food = 0.35
			if v == null:
				return
			if about.kind == "egg" and v.food.kind != "pot" and not v.food.pieces.any(func(p: FoodPieces.Piece) -> bool: return p.form == "egg"):
				_hit("crack")
			_hit("wet" if v.food.water > 30.0 else "wood" if v.food.kind == "board" else "soft")
		"set": _hit(String(about.kind) if HITS.has(about.kind) else "wood" if about.kind in ["board", "spoon", "knife"] else "soft")
		"knob":
			if int(about.was) == 0:
				_hit("stove")
		"scoop": _hit("wet")
		_:
			if HITS.has(what):
				_hit(what)


func _hit(name_in: String) -> void:
	if not is_inside_tree():
		return
	var row: Array = HITS[name_in]
	var p: AudioStreamPlayer = _hits[_next]
	_next = (_next + 1) % _hits.size()
	p.stream = load(DIR + String(row[0]) + ".wav") as AudioStream
	p.volume_db = row[1]
	p.pitch_scale = randf_range(row[2], row[3])
	p.play()
