class_name Look extends RefCounted
## Colours, letters and boxes of every screen. Warm cream, ink and one tomato red, as on the landing page.

const CREAM: Color = Color("fffaf0")
const CARD: Color = Color("fbefdb")
const INK: Color = Color("2a1d18")
const SOFT: Color = Color("66534a")
const EDGE: Color = Color("e6d5ba")
const RED: Color = Color("c93b16")
const RED_DEEP: Color = Color("a82e0e")
const SMALLEST: int = 18

static var _theme: Theme
static var _fonts: Dictionary = {}


static func title_font() -> Font:
	return load("res://game/ui/fonts/bricolage_bold.ttf") as Font


static func words_font(bold: bool = false) -> Font:
	if not _fonts.has(bold):
		var f: FontVariation = FontVariation.new()
		f.base_font = load("res://game/ui/fonts/figtree.woff2") as Font
		f.fallbacks = [load("res://game/ui/fonts/figtree_ext.woff2") as Font]
		f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 600 if bold else 400}
		_fonts[bold] = f
	return _fonts[bold]


static func box(fill: Color, edge: Color = EDGE, pad: int = 14, wide: int = 1) -> StyleBoxFlat:
	var b: StyleBoxFlat = StyleBoxFlat.new()
	b.bg_color = fill
	b.border_color = edge
	b.set_border_width_all(wide)
	b.set_corner_radius_all(4)
	b.content_margin_left = pad
	b.content_margin_right = pad
	b.content_margin_top = pad * 0.6
	b.content_margin_bottom = pad * 0.6
	return b


static func theme() -> Theme:
	if _theme != null:
		return _theme
	var t: Theme = Theme.new()
	t.default_font = words_font()
	t.default_font_size = 22
	t.set_color("font_color", "Label", INK)
	t.set_stylebox("panel", "PanelContainer", box(CREAM))
	for kind: String in ["Button", "OptionButton", "CheckButton"]:
		t.set_font("font", kind, words_font(true))
		t.set_font_size("font_size", kind, 24)
		t.set_stylebox("normal", kind, box(CREAM, INK, 20))
		t.set_stylebox("hover", kind, box(CARD, INK, 20))
		t.set_stylebox("pressed", kind, box(EDGE, INK, 20))
		t.set_stylebox("focus", kind, _ring())
		t.set_stylebox("disabled", kind, box(CREAM, EDGE, 20))
		for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			t.set_color(state, kind, INK)
		t.set_color("font_disabled_color", kind, SOFT)
	t.set_stylebox("normal", "LineEdit", box(Color.WHITE, INK, 14))
	t.set_stylebox("focus", "LineEdit", box(Color.WHITE, RED, 14, 2))
	t.set_color("font_color", "LineEdit", INK)
	t.set_color("font_placeholder_color", "LineEdit", SOFT)
	t.set_color("caret_color", "LineEdit", RED)
	t.set_color("selection_color", "LineEdit", EDGE)
	t.set_font_size("font_size", "LineEdit", 24)
	var bar: StyleBoxFlat = box(EDGE, EDGE, 0)
	bar.content_margin_top = 4
	bar.content_margin_bottom = 4
	t.set_stylebox("slider", "HSlider", bar)
	t.set_stylebox("grabber_area", "HSlider", box(INK, INK, 0))
	t.set_stylebox("grabber_area_highlight", "HSlider", box(INK, INK, 0))
	_theme = t
	return t


static func _ring() -> StyleBoxFlat:
	var b: StyleBoxFlat = box(Color.TRANSPARENT, RED, 0, 3)
	b.set_expand_margin_all(3)
	return b


static func label(text: String = "", size: int = 22, colour: Color = INK, bold: bool = false) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", maxi(size, SMALLEST))
	l.add_theme_color_override("font_color", colour)
	if bold:
		l.add_theme_font_override("font", words_font(true))
	return l


static func title(text: String, size: int) -> Label:
	var l: Label = label(text, size)
	l.add_theme_font_override("font", title_font())
	return l


## The one red button of a screen.
static func red(b: Button) -> Button:
	b.add_theme_stylebox_override("normal", box(RED, RED, 20))
	b.add_theme_stylebox_override("hover", box(RED_DEEP, RED_DEEP, 20))
	b.add_theme_stylebox_override("pressed", box(RED_DEEP, INK, 20))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(state, CREAM)
	return b


## Puts the keyboard or gamepad on a control once it is on the screen.
static func focus(c: Control) -> void:
	(func() -> void:
		if is_instance_valid(c) and c.is_inside_tree():
			c.grab_focus()).call_deferred()
