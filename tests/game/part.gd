extends Node
## Plays one part of the checks in the running project: the file named after --, which extends live.gd.


func _ready() -> void:
	var script: GDScript = load("res://tests/game/" + OS.get_cmdline_user_args()[0])
	add_child(script.new() as Node)
