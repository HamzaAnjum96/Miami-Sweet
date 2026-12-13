class_name EdgeArrow
extends Button
## A marker at the edge of the map pointing to a place that is off screen:
## a job ready to collect, or the next stop the phone suggests. Tap it to
## glide there.

const SIZE := Vector2(32, 32)
const MINT := Color("#85e6cd")
const CORAL := Color("#ff9f89")
const NIGHT := Color("#0b0716")

var place: PlaceDef
var ready_to_collect := false
## Direction to the place, in radians.
var heading := 0.0


func setup(p: PlaceDef) -> void:
	place = p
	name = "Arrow_" + p.id
	flat = true
	text = ""
	custom_minimum_size = SIZE
	size = SIZE
	focus_mode = Control.FOCUS_NONE
	for look in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(look, StyleBoxEmpty.new())
	accessibility_name = "%s, off screen" % p.title


func point(at: Vector2, p_heading: float, p_ready: bool) -> void:
	position = (at - SIZE * 0.5).round()
	var snapped := snappedf(p_heading, PI / 4.0)
	if not is_equal_approx(snapped, heading) or p_ready != ready_to_collect:
		heading = snapped
		ready_to_collect = p_ready
		accessibility_name = "%s, %s, off screen" % [place.title, "ready to collect" if p_ready else "next stop"]
		queue_redraw()


func _draw() -> void:
	var c := (SIZE * 0.5).floor()
	PinLayer.disc(self, c + Vector2(1, 1), 9, Color(0, 0, 0, 0.45))
	PinLayer.disc(self, c, 9, NIGHT)
	PinLayer.disc(self, c, 8, MINT if ready_to_collect else CORAL)
	# A blocky arrowhead in one of eight directions.
	var dir := Vector2.from_angle(heading)
	var side := dir.orthogonal()
	for k in range(0, 6):
		var base := c + dir * (3 - k)
		var half := k
		for s in range(-half, half + 1):
			var p := (base + side * s * 0.75).round()
			draw_rect(Rect2(p, Vector2.ONE), NIGHT)
