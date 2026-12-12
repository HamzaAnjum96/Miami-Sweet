class_name AppIcon
extends Button
## One app on the home screen: a 32 px pixel tile in the app's colour with
## its glyph and a lip underneath, and a badge for what's waiting inside.

const StreetStyle = preload("res://game/skin.gd")
const SIZE := 32.0
const GLYPHS := {"maps": "map", "messages": "chat", "estate": "house", "stash": "inventory", "settings": "gear"}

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
	var ring := StreetStyle.box(Color.TRANSPARENT, 4, StreetStyle.PAPER, 1)
	ring.draw_center = false
	ring.expand_margin_left = 2
	ring.expand_margin_right = 2
	ring.expand_margin_top = 2
	ring.expand_margin_bottom = 2
	add_theme_stylebox_override("focus", ring)
	_speak()


func _speak() -> void:
	accessibility_name = title if badge <= 0 else "%s, %d new" % [title, badge]


func _draw() -> void:
	var down := 2 if is_pressed() else 0
	var face := fill.darkened(0.1) if is_pressed() else fill
	# A tile with cut corners and a darker lip that vanishes when pressed.
	draw_rect(Rect2(1, 2, SIZE - 2, SIZE - 2), fill.darkened(0.45))
	draw_rect(Rect2(1, down, SIZE - 2, SIZE - 2), face)
	draw_rect(Rect2(0, down + 1, SIZE, SIZE - 4), face)
	draw_rect(Rect2(1, down, SIZE - 2, 1), face.lightened(0.3))
	var ink := StreetStyle.INK
	if app_id == "calendar":
		draw_rect(Rect2(1, down, SIZE - 2, 9), StreetStyle.CORAL)
		draw_rect(Rect2(0, down + 1, SIZE, 8), StreetStyle.CORAL)
		var number := str(day)
		var f: Font = StreetStyle.DISPLAY
		var w := f.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, StreetStyle.TITLE_SIZE).x
		draw_string(f, Vector2(floorf((SIZE - w) * 0.5), down + 27), number, HORIZONTAL_ALIGNMENT_LEFT, -1,
			StreetStyle.TITLE_SIZE, ink)
	else:
		draw_texture(StreetStyle.ICONS[GLYPHS[app_id]], Vector2(8, 7 + down), ink)
	if badge > 0 or dot:
		var label := str(mini(badge, 99)) if badge > 0 else ""
		var f: Font = StreetStyle.SMALL
		var w := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
		var pill := Rect2(SIZE - maxf(10.0, w + 5.0) + 3.0, -3.0, maxf(10.0, w + 5.0), 10.0) if badge > 0 \
			else Rect2(SIZE - 5.0, -2.0, 6.0, 6.0)
		draw_rect(pill.grow(1), StreetStyle.NIGHT)
		draw_rect(pill, StreetStyle.ALERT)
		if badge > 0:
			draw_string(f, Vector2(floorf(pill.get_center().x - w * 0.5) + 1, pill.position.y + 8), label,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 8, StreetStyle.PAPER)
