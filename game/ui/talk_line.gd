class_name TalkLine extends Control
## One line of free text, said out loud. Nobody offers any words.

var screens: Screens
var to: int = 0
var line: LineEdit = LineEdit.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var p: PanelContainer = PanelContainer.new()
	add_child(p)
	p.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	p.offset_bottom = -250
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var v: VBoxContainer = VBoxContainer.new()
	p.add_child(v)
	var who: Person = World.sim.person(to)
	v.add_child(Look.label(Words.TALK.to % who.name if who != null else Words.TALK.all, 20, Look.SOFT))
	line.custom_minimum_size = Vector2(720, 0)
	line.max_length = 200
	v.add_child(line)
	line.text_submitted.connect(_say)
	line.grab_focus.call_deferred()


func _say(text: String) -> void:
	var r: Dictionary = {"ok": false, "why": ""}
	if text.strip_edges() == "":
		screens.hud.tell(Words.TALK.empty)
	else:
		r = World.ask(&"say", {"text": text, "to": to} if to != 0 else {"text": text})
		if not r.ok:
			screens.hud.tell(Words.no(&"say", r.why))
	screens.close_talk()
