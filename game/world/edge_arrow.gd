class_name EdgeArrow
extends Button
## A marker at the edge of the map pointing to a place that is off screen:
## a job ready to collect, or the next stop the phone suggests. Tap it to
## glide there.

const SIZE := Vector2(54, 54)
const MINT := Color("#85e6cd")
const CORAL := Color("#ff9f89")
const INK := Color("#171425")
const PAPER := Color("#fff5e9")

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
	for look in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(look, StyleBoxEmpty.new())
	accessibility_name = "%s, off screen" % p.title


func point(at: Vector2, p_heading: float, p_ready: bool) -> void:
	position = (at - SIZE * 0.5).round()
	if not is_equal_approx(p_heading, heading) or p_ready != ready_to_collect:
		heading = p_heading
		ready_to_collect = p_ready
		accessibility_name = "%s, %s, off screen" % [place.title, "ready to collect" if p_ready else "next stop"]
		queue_redraw()


func _draw() -> void:
	var c := SIZE * 0.5
	var fill := MINT if ready_to_collect else CORAL
	draw_circle(c + Vector2(1, 2), 15.5, Color(0, 0, 0, 0.45), true, -1.0, true)
	draw_circle(c, 15.0, fill, true, -1.0, true)
	draw_circle(c, 15.0, PAPER, false, 1.5, true)
	var tip := c + Vector2.from_angle(heading) * 9.0
	var left := c + Vector2.from_angle(heading + 2.5) * 7.0
	var right := c + Vector2.from_angle(heading - 2.5) * 7.0
	draw_colored_polygon(PackedVector2Array([tip, left, c + Vector2.from_angle(heading) * -1.0, right]), INK)
