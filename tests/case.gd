class_name TestCase extends RefCounted
## Base for all tests. Methods whose name starts with test_ are run.

var failures: Array[String] = []
var checks: int = 0


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures.append(what)


func same(got: Variant, want: Variant, what: String) -> void:
	check(got == want, "%s: got %s, want %s" % [what, got, want])


func close(got: float, want: float, within: float, what: String) -> void:
	check(absf(got - want) <= within, "%s: got %s, want %s" % [what, got, want])


## Runs a simulation for some game minutes.
func run(sim: Sim, game_min: float) -> void:
	sim.step(game_min)
