extends TestCase
## Small parts of the client that need no scene.


func test_level_by_chip() -> void:
	same(Settings.level_for(RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU), "low", "graphics inside the processor")
	same(Settings.level_for(RenderingDevice.DEVICE_TYPE_DISCRETE_GPU), "medium", "a chip of its own")
	same(Settings.level_for(RenderingDevice.DEVICE_TYPE_CPU), "low", "no graphics chip")
	var low: Dictionary = Data.dict("play").levels.low
	check(low.ssao == false and int(low.shadow_bands) == 2 and float(low.shadow_m) <= 30.0, "Low stays cheap")


func test_text_is_large_and_clear() -> void:
	check(Look.SMALLEST >= 18, "at least 18 px at 1080p")
	for pair: Array in [[Look.INK, Look.CREAM], [Look.SOFT, Look.CREAM], [Look.RED_DEEP, Look.CREAM], [Look.CREAM, Look.RED], [Look.CREAM, Look.INK], [Look.INK, Look.CARD]]:
		var c: float = _contrast(pair[0], pair[1])
		check(c >= 4.5, "contrast %.1f of %s on %s" % [c, pair[0].to_html(false), pair[1].to_html(false)])


static func _contrast(a: Color, b: Color) -> float:
	var x: float = a.srgb_to_linear().get_luminance()
	var y: float = b.srgb_to_linear().get_luminance()
	return (maxf(x, y) + 0.05) / (minf(x, y) + 0.05)


func test_light_follows_the_hours() -> void:
	check(float(TownLight.at_hour(12.0).day) == 1.0 and float(TownLight.at_hour(0.5).day) == 0.0, "day and night")
	var was: Dictionary = TownLight.at_hour(0.0)
	for n: int in range(1, 24 * 12):
		var now: Dictionary = TownLight.at_hour(n / 12.0)
		check(absf(float(now.energy) - float(was.energy)) < 0.12 and absf(float(now.room) - float(was.room)) < 0.12, "no jump in the light at %.2f" % (n / 12.0))
		was = now


func test_keys_have_names_and_no_two_are_alike() -> void:
	var used: Dictionary = {}
	for row: Array in Controls.rows():
		check(row[0] != "" and row[1] != "", "%s has a key" % [row])
		check(not used.has(row[1]), "%s is used once" % row[1])
		used[row[1]] = true
