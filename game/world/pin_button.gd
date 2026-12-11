class_name PinButton
extends Button
## One place on the main screen's map: a tappable marker that stays the same
## size at any zoom, with a 48 px or larger touch target and a spoken name.

## Where the marker's circle sits inside the button.
const ANCHOR := Vector2(44, 18)
const SPOKEN := ["ready to collect", "job available", "job running", "busy", "locked"]

var place: PlaceDef
var status := -1
var done := 0.0
var chosen := false
## Far out, only the marker shows; its name tag waits until you zoom in.
var compact := false:
	set(value):
		if value != compact:
			compact = value
			queue_redraw()


func setup(p: PlaceDef) -> void:
	place = p
	name = p.id
	flat = true
	text = ""
	custom_minimum_size = Vector2(88, 56)
	size = custom_minimum_size
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for look in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(look, StyleBoxEmpty.new())
	accessibility_name = p.title
	tooltip_text = p.title


func show_state(p_status: int, p_done: float, p_chosen: bool) -> void:
	visible = p_status >= 0
	if p_status == status and is_equal_approx(p_done, done) and p_chosen == chosen:
		return
	status = p_status
	done = p_done
	chosen = p_chosen
	if status >= 0:
		accessibility_name = "%s, %s" % [place.title, SPOKEN[status]]
	queue_redraw()


func _draw() -> void:
	if status < 0:
		return
	draw_set_transform(ANCHOR)
	PinLayer.paint(self, place, status, done, chosen, not compact)
