extends Node
## Holds the running simulation. Scenes read `sim` and send intents with `ask`.

signal event(e: Dictionary)

var sim: Sim
var player_id: int = 1
var paused: bool = false
## Game speed. Above 1 only while the lone player sleeps, see docs/decisions.md.
var speed: float = 1.0


func _ready() -> void:
	start_new()


func start_new(seed_value: int = 1) -> void:
	use_sim(Sim.new_game(seed_value))


func use_sim(s: Sim) -> void:
	sim = s
	sim.event.connect(func(e: Dictionary) -> void: event.emit(e))


func me() -> Person:
	return sim.person(player_id)


func ask(verb: StringName, args: Dictionary = {}) -> Dictionary:
	return sim.submit(player_id, verb, args)


func _process(delta: float) -> void:
	if not paused:
		sim.step(delta * float(Data.dict("time").game_min_per_real_sec) * speed)
