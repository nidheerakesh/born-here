extends "res://tests/game/running.gd"
## The client's checks need the running project, so each part starts it without a window and reads what it says.


func test_plays() -> void:
	_run("live.tscn")


func test_words() -> void:
	_run("cases.tscn", "words_case.gd")


func test_one_life_after_another() -> void:
	_run("part.tscn", "lives_case.gd")


func test_pack() -> void:
	_run("cases.tscn", "pack_case.gd")


func test_parts() -> void:
	_run("cases.tscn", "parts_case.gd")
