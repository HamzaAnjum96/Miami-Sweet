extends RefCounted
## The pixel-art kit: palette, pixel fonts at the sizes they were drawn for,
## and panels and buttons with cut corners and hard edges. Everything is
## drawn on one pixel grid, so nothing here is smoothed.

## Fonts, each crisp at one size: Silkscreen 8 for small caps, VT323 16 for
## body text, Jersey 10 at 20 for titles and Jersey 15 at 30 for big numbers.
static var SMALL: FontFile = _pixel(preload("res://assets/fonts/silkscreen.ttf"))
static var BODY: FontFile = _pixel(preload("res://assets/fonts/vt323.ttf"))
static var DISPLAY: FontFile = _pixel(preload("res://assets/fonts/jersey10.ttf"))
static var HERO: FontFile = _pixel(preload("res://assets/fonts/jersey15.ttf"))
const SMALL_SIZE := 8
const BODY_SIZE := 16
const TITLE_SIZE := 20
const HERO_SIZE := 30

## Palette.
const NIGHT := Color("#0b0716")
const INK := Color("#160f2a")
const PANEL := Color("#221a3d")
const SURFACE := Color("#2f2552")
const LINE := Color("#4a3d73")
const MUTED := Color("#a493c9")
const PAPER := Color("#fff2e0")
const CORAL := Color("#ff9f89")
const PINK := Color("#fb7da3")
const MINT := Color("#85e6cd")
const GOLD := Color("#ffd59d")
const VIOLET := Color("#b59cf2")
const ALERT := Color("#ff4f6d")
const NEON_PINK := Color("#ff4fd1")
const NEON_CYAN := Color("#42e8ff")
const SUN := Color("#ffc37a")
const SUNSET := Color("#ff8f6b")
const MAGENTA := Color("#e0457b")

## Pixel icons, drawn in tools/pixel_art.py.
const ICONS := {
	"meet": preload("res://assets/pixel/meet.png"), "pickup": preload("res://assets/pixel/pickup.png"),
	"sale": preload("res://assets/pixel/sale.png"), "rival": preload("res://assets/pixel/rival.png"),
	"drop": preload("res://assets/pixel/drop.png"), "den": preload("res://assets/pixel/den.png"),
	"garage": preload("res://assets/pixel/garage.png"), "car": preload("res://assets/pixel/car.png"),
	"bag": preload("res://assets/pixel/bag.png"), "brick": preload("res://assets/pixel/brick.png"),
	"map": preload("res://assets/pixel/map.png"), "inventory": preload("res://assets/pixel/inventory.png"),
	"lock": preload("res://assets/pixel/lock.png"), "check": preload("res://assets/pixel/check.png"),
	"chat": preload("res://assets/pixel/chat.png"), "house": preload("res://assets/pixel/house.png"),
	"gear": preload("res://assets/pixel/gear.png"),
}


static func _pixel(f: FontFile) -> FontFile:
	f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	f.hinting = TextServer.HINTING_NONE
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	f.multichannel_signed_distance_field = false
	f.generate_mipmaps = false
	return f


## The pixel face and size for a requested face and size: small text in
## Silkscreen, body in VT323, titles in Jersey 10 and big numbers in Jersey 15.
static func face(requested: Font, size_px: int) -> Array:
	if requested == DISPLAY or requested == HERO:
		if size_px >= 26:
			return [HERO, HERO_SIZE]
		if size_px >= 17:
			return [DISPLAY, TITLE_SIZE]
		return [SMALL, SMALL_SIZE]
	if requested == SMALL or size_px <= 12:
		return [SMALL, SMALL_SIZE]
	return [BODY, BODY_SIZE]


## A panel with cut corners and a hard 1 px edge.
static func box(fill: Color, radius: int = 0, border: Color = Color.TRANSPARENT, line: int = 0) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = fill
	b.anti_aliasing = false
	b.corner_detail = 1
	b.set_corner_radius_all(0 if radius <= 0 else (1 if radius < 8 else 2))
	b.set_border_width_all(mini(line, 2))
	b.border_color = border
	b.content_margin_left = 0
	b.content_margin_right = 0
	b.content_margin_top = 0
	b.content_margin_bottom = 0
	return b


static func label(value: String, size_px: int, color: Color = PAPER, requested: Font = null) -> Label:
	var l := Label.new()
	l.text = value
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var picked := face(requested if requested else BODY, size_px)
	l.add_theme_font_override("font", picked[0])
	l.add_theme_font_size_override("font_size", picked[1])
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("line_spacing", 0)
	return l


## Gives a label a dark 1 px outline so it reads over busy art.
static func outlined(l: Label) -> Label:
	l.add_theme_color_override("font_outline_color", NIGHT)
	l.add_theme_constant_override("outline_size", 2)
	return l


static func icon(key: String, extent: int, tint: Color = PAPER) -> TextureRect:
	var pic := TextureRect.new()
	pic.texture = ICONS[key]
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	pic.custom_minimum_size = Vector2(extent, extent)
	pic.self_modulate = tint
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return pic


## A raised pixel button: a darker 3 px lip underneath that disappears when
## pressed, so the face drops by three pixels.
static func button(caption: String, fill: Color, fg: Color, size_px := 15) -> Button:
	var b := Button.new()
	b.text = caption
	b.custom_minimum_size.y = 32
	var picked := face(BODY, size_px)
	b.add_theme_font_override("font", picked[0])
	b.add_theme_font_size_override("font_size", picked[1])
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(key, fg)
	b.add_theme_color_override("font_disabled_color", MUTED)
	b.add_theme_stylebox_override("normal", _key(fill, false))
	b.add_theme_stylebox_override("hover", _key(fill.lightened(0.06), false))
	b.add_theme_stylebox_override("pressed", _key(fill.darkened(0.08), true))
	b.add_theme_stylebox_override("hover_pressed", _key(fill.darkened(0.08), true))
	b.add_theme_stylebox_override("disabled", _key(SURFACE, false))
	var f := box(Color.TRANSPARENT, 4, MINT, 1)
	f.draw_center = false
	b.add_theme_stylebox_override("focus", f)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return b


static func _key(fill: Color, down: bool) -> StyleBoxFlat:
	var k := box(fill, 4)
	k.border_color = fill.darkened(0.45)
	k.border_width_bottom = 0 if down else 3
	k.content_margin_top = 3 if down else 0
	k.content_margin_left = 6
	k.content_margin_right = 6
	return k


static func margin(child: Control, left: int, top: int, right: int, bottom: int) -> MarginContainer:
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", left)
	pad.add_theme_constant_override("margin_top", top)
	pad.add_theme_constant_override("margin_right", right)
	pad.add_theme_constant_override("margin_bottom", bottom)
	pad.add_child(child)
	return pad


static func column(sep: int) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v


static func row(sep: int) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h


static func clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()


## A chip button, filled or outlined.
static func pill(caption: String, fill: Color, fg: Color, size_px := 13, outline := false) -> Button:
	var b := button(caption, fill, fg, size_px)
	b.custom_minimum_size = Vector2(0, 32)
	for key in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		var look := box(Color.TRANSPARENT if outline else fill, 4, fill if outline else Color.TRANSPARENT, 1 if outline else 0)
		if key.contains("pressed"):
			look.bg_color = Color(fill, 0.25) if outline else fill.darkened(0.13)
		if key == "focus":
			look.draw_center = false
			look.border_color = MINT
			look.set_border_width_all(1)
		look.content_margin_left = 8
		look.content_margin_right = 8
		b.add_theme_stylebox_override(key, look)
	return b


## Wraps a label at a known width from its first frame, so a new label never
## asks for one word per line and pushes a layout off a small screen.
static func wrap(l: Label, width: float) -> Label:
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size.x = maxf(width, 80.0)
	return l


## "$1,240"
static func money(amount: int) -> String:
	var digits := str(absi(amount))
	var out := ""
	while digits.length() > 3:
		out = "," + digits.right(3) + out
		digits = digits.left(digits.length() - 3)
	return ("-" if amount < 0 else "") + "$" + digits + out


## Small caps heading.
static func kicker(text: String, color: Color = CORAL, _size_px := 13) -> Label:
	return label(text, 8, color, SMALL)
