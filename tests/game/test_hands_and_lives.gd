extends "res://tests/game/running.gd"
## Walls, kept lives and the two action keys, each played in the running project.


func test_walls() -> void:
	_run("part.tscn", "walls.gd")


func test_saving() -> void:
	_run("part.tscn", "saving.gd")


func test_hands() -> void:
	_run("part.tscn", "hands.gd")
