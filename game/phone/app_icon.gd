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
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	flat = true
	text = ""
	custom_minimum_size = Vector2(SIZE, SIZE)
	size = custom_minimum_size
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for look in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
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
		_draw_badge(str(mini(badge, 99)) if badge > 0 else "")


## Ink widths of the pixel digits, in font pixels: a 1 is narrow.
static func _ink(ch: String) -> int:
	return 3 if ch == "1" else 5


## The count badge, drawn on the art grid like the tiles: a stepped round
## shape with a dark outline, a lit top row and a darker base, sitting over
## the tile's top-right corner. An empty label draws a small dot.
func _draw_badge(label: String) -> void:
	var ink := 0
	for ch in label:
		ink += _ink(ch) + 1
	var art_w := maxi(12, ink + 5) if label != "" else 8
	var art_h := 12 if label != "" else 8
	var tex := _badge_texture(art_w, art_h)
	var w := art_w * 2.0
	var at := Vector2(SIZE + 8.0 - w, -8.0)
	draw_texture_rect(tex, Rect2(at, Vector2(w, art_h * 2.0)), false)
	if label == "":
		return
	var f: Font = StreetStyle.PIXEL
	var x := at.x + floorf((w - (ink - 1) * 2.0) * 0.5)
	for ch in label:
		var left := 2.0 if ch == "1" else 0.0
		draw_string(f, Vector2(x - left, at.y + 18.0), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("#ffeee8"))
		x += (_ink(ch) + 1) * 2.0


static var _badges := {}


static func _badge_texture(art_w: int, art_h: int) -> ImageTexture:
	var key := Vector2i(art_w, art_h)
	if _badges.has(key):
		return _badges[key]
	var insets: Array = [4, 2, 1, 1] if art_h >= 12 else [3, 1, 1]
	var inside := func(x: int, y: int) -> bool:
		if x < 0 or y < 0 or x >= art_w or y >= art_h:
			return false
		var row := mini(y, art_h - 1 - y)
		var cut: int = insets[row] if row < insets.size() else 0
		return x >= cut and x < art_w - cut
	var img := Image.create_empty(art_w, art_h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in art_h:
		for x in art_w:
			if not inside.call(x, y):
				continue
			var edge: bool = not (inside.call(x - 1, y) and inside.call(x + 1, y) and inside.call(x, y - 1) and inside.call(x, y + 1))
			var c := Color("#ff5a64")
			if edge:
				c = Color("#171425")
			elif not inside.call(x, y - 2):
				c = Color("#ff8f94")
			elif not inside.call(x, y + 2) or (not inside.call(x, y + 3) and (not inside.call(x - 2, y) or not inside.call(x + 2, y))):
				c = Color("#c54854")
			img.set_pixel(x, y, c)
	var tex := ImageTexture.create_from_image(img)
	_badges[key] = tex
	return tex
