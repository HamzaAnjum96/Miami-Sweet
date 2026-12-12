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
## An event boosts a job here: a gold ring marks the spot.
var boosted := false:
	set(value):
		if value != boosted:
			boosted = value
			queue_redraw()
## Animate rings (off with Reduce motion).
var motion := true
var _phase := 0.0
## A tap in two overlapping targets belongs to the nearer marker.
var pick_at: Callable
var tag_side := 1:
	set(value):
		if tag_side != value:
			tag_side = value
			queue_redraw()


func _has_point(point: Vector2) -> bool:
	return Rect2(Vector2.ZERO, size).has_point(point) and (not pick_at.is_valid() or pick_at.call(position + point) == self)


func setup(p: PlaceDef) -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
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
	set_process(status == JobBoard.Status.READY or chosen)
	queue_redraw()


func _process(delta: float) -> void:
	if not motion or not visible:
		return
	_phase = fmod(_phase + delta * 0.8, 1.0)
	queue_redraw()


func _draw() -> void:
	if status < 0:
		return
	draw_set_transform(ANCHOR)
	if motion and (status == JobBoard.Status.READY or chosen):
		var tone := PinLayer.MINT if status == JobBoard.Status.READY else PinLayer.CORAL
		draw_arc(Vector2.ZERO, 17.0 + 12.0 * _phase, 0.0, TAU, 40, Color(tone, 0.55 * (1.0 - _phase)), 2.0, true)
	if boosted:
		for k in 12:
			var a := k * TAU / 12.0
			draw_arc(Vector2.ZERO, 21.0, a, a + TAU / 24.0, 4, PinLayer.GOLD, 2.0, true)
	PinLayer.paint(self, place, status, done, chosen, tag_side)
