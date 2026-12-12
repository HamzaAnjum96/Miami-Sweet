class_name AppIcon
extends Button
## One app on the home screen: a glossy pixel tile drawn at 2x, with a badge
## for what's waiting inside. The tile drops two units when pressed.

const StreetStyle = preload("res://game/skin.gd")
const SIZE := 64.0

var app_id := ""
var fill := Color.WHITE
var badge := 0:
	set(value):
		if value != badge:
			badge = value
			queue_redraw()
			_speak()
## A dot instead of a number, e.g. an event on today.
var dot := false:
	set(value):
		if value != dot:
			dot = value
			queue_redraw()
var title := ""
var day := 1


func setup(id: String, p_title: String, p_fill: Color) -> void:
	app_id = id
	title = p_title
	fill = p_fill
	name = id.capitalize() + "Icon"
	flat = true
	text = ""
	custom_minimum_size = Vector2(SIZE, SIZE)
	size = custom_minimum_size
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for look in ["normal", "hover", "pressed", "disabled"]:
		add_theme_stylebox_override(look, StyleBoxEmpty.new())
	var ring := StreetStyle.box(Color.TRANSPARENT, 8, StreetStyle.PAPER, 2)
	ring.draw_center = false
	add_theme_stylebox_override("focus", ring)
	_speak()


func _speak() -> void:
	accessibility_name = title if badge <= 0 else "%s, %d new" % [title, badge]


func _draw() -> void:
	var down := 2.0 if is_pressed() else 0.0
	var tile: Texture2D = StreetStyle.APP_TILES[app_id]
	draw_texture_rect(tile, Rect2(0, down, SIZE, SIZE), false, Color(0.9, 0.9, 0.9) if is_pressed() else Color.WHITE)
	if app_id == "calendar":
		var number := str(day)
		var f: Font = StreetStyle.PIXEL
		# Dark digits with a grey edge on their right, as on a desk calendar,
		# set tight by their ink: a 1 is three font pixels wide, others five.
		var px := 3.0
		var total := 0.0
		for ch in number:
			total += (3.0 if ch == "1" else 5.0) * px + px
		var x := floorf((SIZE - (total - px)) * 0.5) + 1.0
		for ch in number:
			var at := Vector2(x - (px if ch == "1" else 0.0), down + 49.0)
			draw_string(f, at + Vector2(2, 0), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color("#8b837a"))
			draw_string(f, at, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color("#171425"))
			x += (3.0 if ch == "1" else 5.0) * px + px
	if badge > 0 or dot:
		var label := str(mini(badge, 99)) if badge > 0 else ""
		var f: Font = StreetStyle.BODY_MEDIUM
		var w := ceilf(f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x)
		var pill := Rect2(SIZE - maxf(20.0, w + 10.0) + 6.0, -6.0, maxf(20.0, w + 10.0), 20.0) if badge > 0 \
			else Rect2(SIZE - 8.0, -4.0, 12.0, 12.0)
		StreetStyle.box(StreetStyle.ALERT, 4, Color("#ffd4cf"), 1).draw(get_canvas_item(), pill)
		if badge > 0:
			draw_string(f, Vector2(floorf(pill.get_center().x - w * 0.5), pill.position.y + 15), label,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 12, StreetStyle.PAPER)
