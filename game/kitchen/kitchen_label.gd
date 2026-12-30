class_name KitchenLabel extends CanvasLayer
## The small label by the hand: what is under it and how many grams. And, for a moment, why something did not work.

const CREAM: Color = Color("fffaf0")
const INK: Color = Color("2a1d18")
const EDGE: Color = Color("e6d5ba")

var _box: PanelContainer = PanelContainer.new()
var _text: Label = Label.new()
var _fact: PanelContainer = PanelContainer.new()
var _fact_text: Label = Label.new()
var _fact_left: float = 0.0
var _next: float = 0.0


func _init() -> void:
	layer = 5
	for row: Array in [[_box, _text], [_fact, _fact_text]]:
		var box: PanelContainer = row[0]
		var text: Label = row[1]
		var s: StyleBoxFlat = StyleBoxFlat.new()
		s.bg_color = Color(CREAM, 0.94)
		s.border_color = EDGE
		s.set_border_width_all(1)
		s.set_corner_radius_all(4)
		s.content_margin_left = 10
		s.content_margin_right = 10
		s.content_margin_top = 4
		s.content_margin_bottom = 5
		box.add_theme_stylebox_override("panel", s)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		text.add_theme_color_override("font_color", INK)
		text.add_theme_font_size_override("font_size", 22)
		text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(text)
		box.visible = false
		add_child(box)
	visible = false


func open() -> void:
	visible = true
	var font: String = "res://game/ui/fonts/figtree.woff2"  # the letters of the other screens, when they are there
	if ResourceLoader.exists(font):
		for l: Label in [_text, _fact_text]:
			l.add_theme_font_override("font", load(font) as Font)


func close() -> void:
	visible = false
	_fact.visible = false


func tell(text: String) -> void:
	_fact_text.text = text
	_fact.reset_size()
	_fact_left = 1.8
	_fact.visible = true


static func words(about: Dictionary) -> String:
	if about.is_empty():
		return ""
	var g: float = about.grams
	if g < 0.05:
		return about.name
	return "%s, %s g" % [about.name, str(roundi(g)) if g >= 10.0 else "%.1f" % g]


func step(kitchen: Kitchen, delta: float) -> void:
	_next -= delta
	if _next <= 0.0:
		_next = 0.15
		var now: String = words(_about(kitchen))
		if now != _text.text:
			_text.text = now
			_box.reset_size()
		_box.visible = now != ""
	var size: Vector2 = kitchen.get_viewport().get_visible_rect().size
	_box.position = (kitchen.input.at * size + Vector2(36, -78)).min(size - _box.size - Vector2(8, 8)).max(Vector2(8, 8))
	_fact_left -= delta
	_fact.visible = _fact_left > 0.0
	_fact.position = (_box.position + Vector2(0, -44)).min(size - _fact.size - Vector2(8, 8))


func _about(kitchen: Kitchen) -> Dictionary:
	var held: Dictionary = kitchen.bench.held
	if held.get("is", "") == "pieces":
		var g: float = 0.0
		for p: FoodPieces.Piece in held.pieces:
			g += p.grams()
		return {"name": Ingredients.kinds[held.kind].n, "grams": g}
	if held.has("item") and kitchen.tilt < 20.0 and held.is != "tool":
		return kitchen.bench.about({"on": "thing", "item": held.item})
	return kitchen.bench.about(kitchen.target)
