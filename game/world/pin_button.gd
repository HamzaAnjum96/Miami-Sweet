class_name PinButton
extends Button
## One place on the map: a pixel marker that stays the same size at any zoom,
## with a touch target of at least 32 canvas pixels (about 48 dp at 4x) and a
## spoken name.

## Where the marker's centre sits inside the button.
const ANCHOR := Vector2(28, 22)
const GUIDE_ARROW := Rect2(-7, -22, 15, 13)
const GUIDE_BOUNDS := Rect2(-14, -22, 29, 37)
const SPOKEN := {
	JobBoard.Status.READY: "ready to collect",
	JobBoard.Status.RUNNING: "job running",
	JobBoard.Status.AVAILABLE: "job available",
	JobBoard.Status.BLOCKED: "job unavailable",
	JobBoard.Status.LOCKED: "locked",
	JobBoard.Status.IDLE: "no current offers",
}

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
var motion := true:
	set(value):
		if motion != value:
			motion = value
			_update_animation()
			queue_redraw()
## Draw the opening guide when the full pin and arrow are in view.
var guided := false:
	set(value):
		if guided != value:
			guided = value
			_update_animation()
			_update_name()
			queue_redraw()
var _phase := 0.0
## Far out, only the marker shows; its name tag waits until you zoom in.
## A tap where two targets overlap belongs to the nearer marker.
var pick_at: Callable
## Which side of the marker the name sits on: 1 under, -1 over, 0 hidden.
var tag_side := 1:
	set(value):
		if tag_side != value:
			tag_side = value
			queue_redraw()


func _has_point(point: Vector2) -> bool:
	return Rect2(Vector2.ZERO, size).has_point(point) and (not pick_at.is_valid() or pick_at.call(position + point) == self)


func setup(p: PlaceDef) -> void:
	place = p
	name = p.id
	flat = true
	text = ""
	custom_minimum_size = Vector2(56, 48)
	size = custom_minimum_size
	set_process(false)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for look in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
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
	_update_name()
	_update_animation()
	queue_redraw()


func _update_name() -> void:
	if status >= 0:
		accessibility_name = "%s, %s%s" % [place.title, SPOKEN[status], ", tutorial stop" if guided else ""]


func _update_animation() -> void:
	var animate := status != JobBoard.Status.RUNNING if guided else status == JobBoard.Status.READY or chosen
	set_process(motion and status >= 0 and animate)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var before := floori(_phase * 4.0)
	_phase = fmod(_phase + delta * 0.8, 1.0)
	if floori(_phase * 4.0) != before:
		queue_redraw()


func _draw() -> void:
	if status < 0:
		return
	draw_set_transform(ANCHOR)
	if guided:
		var frame := floori(_phase * 4.0) if motion and status != JobBoard.Status.RUNNING else 0
		PinLayer.ring(self, Vector2.ZERO, PinLayer.RADIUS + 3 + frame, Color(PinLayer.GUIDE, 0.94 - frame * 0.16))
	elif motion and (status == JobBoard.Status.READY or chosen):
		# A ring that steps outwards in four frames, like a radar blip.
		var tone := PinLayer.MINT if status == JobBoard.Status.READY else PinLayer.CORAL
		var frame := floori(_phase * 4.0)
		PinLayer.ring(self, Vector2.ZERO, PinLayer.RADIUS + 3 + frame * 2, Color(tone, 0.8 - frame * 0.18))
	if boosted:
		PinLayer.ring(self, Vector2.ZERO, PinLayer.RADIUS + 4, PinLayer.GOLD, 1.0, true)
	PinLayer.paint(self, place, status, done, chosen, tag_side)
	if guided:
		_draw_guide_arrow()


func _draw_guide_arrow() -> void:
	draw_rect(Rect2(-3, -22, 7, 7), PinLayer.NIGHT)
	draw_rect(Rect2(-7, -17, 15, 2), PinLayer.NIGHT)
	for row in 6:
		draw_rect(Rect2(row - 6, row - 15, 13 - row * 2, 1), PinLayer.NIGHT)
	draw_rect(Rect2(-2, -21, 5, 5), PinLayer.GUIDE)
	for row in 6:
		draw_rect(Rect2(row - 5, row - 16, 11 - row * 2, 1), PinLayer.GUIDE)
