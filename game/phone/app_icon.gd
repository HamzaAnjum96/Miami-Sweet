class_name AppIcon
extends Button
## One app on the home screen: a rounded tile in the app's colour with its
## glyph, and a badge for what's waiting inside.

const StreetStyle = preload("res://game/skin.gd")
const SIZE := 60.0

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
	var ring := StreetStyle.box(Color.TRANSPARENT, 18, StreetStyle.PAPER, 2)
	ring.draw_center = false
	add_theme_stylebox_override("focus", ring)
	_speak()


func _speak() -> void:
	accessibility_name = title if badge <= 0 else "%s, %d new" % [title, badge]


func _draw() -> void:
	var tile := StreetStyle.box(fill.darkened(0.12) if is_pressed() else fill, 16)
	tile.anti_aliasing = true
	draw_style_box(tile, Rect2(Vector2.ZERO, Vector2(SIZE, SIZE)))
	var c := Vector2(SIZE, SIZE) * 0.5
	var ink := StreetStyle.INK
	match app_id:
		"maps":
			draw_texture_rect(StreetStyle.ICONS["map"], Rect2(c - Vector2(15, 15), Vector2(30, 30)), false, ink)
		"messages":
			draw_texture_rect(StreetStyle.ICONS["meet"], Rect2(c - Vector2(15, 15), Vector2(30, 30)), false, ink)
		"estate":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-14, -1), c + Vector2(0, -14), c + Vector2(14, -1)]), ink)
			draw_rect(Rect2(c + Vector2(-10, -1), Vector2(20, 14)), ink)
			draw_rect(Rect2(c + Vector2(-3, 5), Vector2(6, 8)), fill)
		"stash":
			draw_texture_rect(StreetStyle.ICONS["inventory"], Rect2(c - Vector2(15, 15), Vector2(30, 30)), false, ink)
		"calendar":
			var band := StreetStyle.box(StreetStyle.CORAL, 16)
			band.corner_radius_bottom_left = 0
			band.corner_radius_bottom_right = 0
			draw_style_box(band, Rect2(0, 0, SIZE, 17))
			var font := StreetStyle.DISPLAY
			var number := str(day)
			var width := font.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
			draw_string(font, Vector2(c.x - width * 0.5, 50), number, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, ink)
		"settings":
			for k in 8:
				var tooth := Vector2.from_angle(k * TAU / 8.0)
				draw_line(c + tooth * 9.0, c + tooth * 15.0, ink, 5.0, true)
			draw_circle(c, 11.0, ink, true, -1.0, true)
			draw_circle(c, 4.5, fill, true, -1.0, true)
	if badge > 0 or dot:
		var at := Vector2(SIZE - 3, 3)
		var label := str(mini(badge, 99)) if badge > 0 else ""
		var font := StreetStyle.BODY
		var width := maxf(20.0, font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 10.0) if badge > 0 else 12.0
		var pill := Rect2(at - Vector2(width * 0.5, width * 0.5 if badge <= 0 else 10.0), Vector2(width, 20.0 if badge > 0 else 12.0))
		var look := StreetStyle.box(StreetStyle.ALERT, 10, StreetStyle.INK, 2)
		look.anti_aliasing = true
		draw_style_box(look, pill)
		if badge > 0:
			var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			draw_string(font, Vector2(pill.get_center().x - w * 0.5, pill.position.y + 15), label,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 12, StreetStyle.PAPER)
