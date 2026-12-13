extends RefCounted
## The phone's kit: pixel pictures with sharp text. Titles and body text are
## smooth (Barlow Condensed and DM Sans); numbers and small labels use our
## 5 x 7 pixel font at whole multiples. Panels and buttons have stepped
## pixel corners, built as tiny nine-slice textures so the steps stay square
## at any scale.

## Fonts. PIXEL is crisp at 8, 16, 24 and 32; SMALL and HERO are the same
## face kept under the names the screens already use.
static var BODY: FontFile = _smooth(preload("res://assets/fonts/dmsans_regular.ttf"))
static var BODY_MEDIUM: FontFile = _smooth(preload("res://assets/fonts/dmsans_medium.ttf"))
static var DISPLAY: FontFile = _smooth(preload("res://assets/fonts/barlow_condensed_bold.ttf"))
static var PIXEL: FontFile = _pixel(preload("res://assets/fonts/miami_pixel.ttf"))
static var SMALL: FontFile = PIXEL
static var HERO: FontFile = PIXEL
const SMALL_SIZE := 8
const BODY_SIZE := 14
const TITLE_SIZE := 24
const HERO_SIZE := 32
## How much larger smooth text is with Settings > Large text. Titles grow half
## as much; the pixel face keeps its whole sizes.
const LARGE_TEXT := 1.2
static var text_scale := 1.0

## Palette.
const NIGHT := Color("#171425")
const INK := Color("#0e0c17")
const PANEL := Color("#241c35")
const SURFACE := Color("#332844")
const LINE := Color("#57465f")
const FRAME := Color("#846fb9")
const WIDGET := Color("#181429")
const MUTED := Color("#c0b5cb")
const DIM := Color("#a89eb4")
const PAPER := Color("#fff5e9")
const CORAL := Color("#ff9f89")
const CORAL_LIP := Color("#9e6255")
const PINK := Color("#fb7da3")
const MINT := Color("#85e6cd")
const GOLD := Color("#ffd59d")
const VIOLET := Color("#b59cf2")
const ALERT := Color("#ff5a64")
const TAN := Color("#d2ab94")
const TAN_INK := Color("#2f2833")
const SCROLL := Color("#757478")
const HOME_BAR := Color("#c3bbb9")
const NEON_PINK := Color("#ff4fd1")
const NEON_CYAN := Color("#42e8ff")
const SUN := Color("#ffc37a")
const SUNSET := Color("#ff8f6b")
const MAGENTA := Color("#e0457b")

## Small pixel icons, drawn in tools/pixel_art.py, shown at 1x on the map and
## 2x in lists.
const ICONS := {
	"meet": preload("res://assets/pixel/meet.png"), "pickup": preload("res://assets/pixel/pickup.png"),
	"sale": preload("res://assets/pixel/sale.png"), "rival": preload("res://assets/pixel/rival.png"),
	"banknote": preload("res://assets/pixel/banknote.png"), "clock": preload("res://assets/pixel/clock.png"),
	"drop": preload("res://assets/pixel/drop.png"), "den": preload("res://assets/pixel/den.png"),
	"garage": preload("res://assets/pixel/garage.png"), "car": preload("res://assets/pixel/car.png"),
	"bag": preload("res://assets/pixel/bag.png"), "brick": preload("res://assets/pixel/brick.png"),
	"map": preload("res://assets/pixel/map.png"), "inventory": preload("res://assets/pixel/inventory.png"),
	"lock": preload("res://assets/pixel/lock.png"), "check": preload("res://assets/pixel/check.png"),
	"chat": preload("res://assets/pixel/chat.png"), "house": preload("res://assets/pixel/house.png"),
	"gear": preload("res://assets/pixel/gear.png"), "taffy": preload("res://assets/pixel/taffy.png"),
}
## App tiles and property pictures, drawn in tools/pixel_scenes.py.
const APP_TILES := {
	"maps": preload("res://assets/pixel/app_maps.png"), "messages": preload("res://assets/pixel/app_messages.png"),
	"estate": preload("res://assets/pixel/app_estate.png"), "stash": preload("res://assets/pixel/app_stash.png"),
	"calendar": preload("res://assets/pixel/app_calendar.png"), "settings": preload("res://assets/pixel/app_settings.png"),
}
## Art pixels are drawn this many screen units wide.
const ART_SCALE := 2

static var _boxes := {}


## A small icon drawn at 2x, centred on a point.
static func pixel_rect(texture: Texture2D, center: Vector2) -> Rect2:
	var half := texture.get_size()
	return Rect2(center.round() - half, half * 2.0)


static func _pixel(f: FontFile) -> FontFile:
	f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	f.hinting = TextServer.HINTING_NONE
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	f.multichannel_signed_distance_field = false
	f.generate_mipmaps = false
	return f


static func _smooth(f: FontFile) -> FontFile:
	f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	f.hinting = TextServer.HINTING_LIGHT
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	f.multichannel_signed_distance_field = false
	f.generate_mipmaps = false
	return f


## The face and size for a requested face and size. The pixel face snaps to
## 8, 16 or 32; titles grow a little in Barlow Condensed; body text settles
## on DM Sans at 11 to 16. Large text scales the smooth faces.
static func face(requested: Font, size_px: int) -> Array:
	if requested == PIXEL:
		if size_px >= 26:
			return [PIXEL, 32]
		if size_px >= 14:
			return [PIXEL, 16]
		return [PIXEL, 8]
	if requested == DISPLAY:
		var title := mini(size_px + 4, 30) if size_px >= 17 else 18
		return [DISPLAY, roundi(title * lerpf(1.0, text_scale, 0.5))]
	var body: Font = BODY_MEDIUM if requested == BODY_MEDIUM else BODY
	var picked := 11
	if size_px <= 11:
		picked = 11
	elif size_px <= 13:
		picked = size_px
	elif size_px <= 16:
		picked = 14
	else:
		picked = 16
	return [body, roundi(picked * text_scale)]


## A button caption's size: 15 or 13, or 14 or 13 for a pill, larger with Large text.
static func caption_size(size_px: int, pill_sizes := false) -> int:
	var base := (14 if size_px >= 14 else 13) if pill_sizes else (15 if size_px >= 15 else 13)
	return roundi(base * text_scale)


## Sets Large text on or off and resizes every label and button already built
## under a node, and the theme's default size. New text picks it up by itself.
static func set_text_scale(scale: float, root: Node, theme: Theme = null) -> void:
	text_scale = scale
	if theme:
		theme.default_font_size = roundi(BODY_SIZE * scale)
	_resize_text(root)


static func _resize_text(node: Node) -> void:
	if node is Control:
		var c := node as Control
		if c.has_meta("text_size"):
			c.add_theme_font_size_override("font_size", face(c.get_meta("text_face"), int(c.get_meta("text_size")))[1])
		elif c.has_meta("caption_size"):
			c.add_theme_font_size_override("font_size", caption_size(int(c.get_meta("caption_size")), bool(c.get_meta("caption_pill"))))
	for child in node.get_children():
		_resize_text(child)


## How many pixels each corner row is cut by, for a corner radius.
static func steps_for(radius: int) -> Array[int]:
	if radius <= 0:
		return []
	if radius <= 3:
		return [1]
	if radius <= 6:
		return [2, 1]
	if radius <= 10:
		return [3, 2, 1]
	if radius >= 18:
		return [12, 10, 9, 8, 6, 5, 4, 3, 1]
	if radius >= 14:
		return [7, 6, 4, 3, 2, 1]
	return [4, 2, 1, 1]


## A panel with stepped pixel corners and an optional 1 or 2 px edge. A lip
## adds darker rows underneath (a raised key); drop leaves clear rows on top
## (the same key pressed down). Corners is a mask: 1 top left, 2 top right,
## 4 bottom right, 8 bottom left.
static func box(fill: Color, radius: int = 0, border: Color = Color.TRANSPARENT, line: int = 0,
		lip: int = 0, lip_color: Color = Color.TRANSPARENT, corners: int = 15, drop: int = 0) -> StyleBoxTexture:
	var steps := steps_for(radius)
	line = mini(line, 2)
	var m := maxi(steps.size(), line) + 1
	var key := "%s|%d|%s|%d|%d|%s|%d|%d" % [fill.to_html(), radius, border.to_html(), line, lip, lip_color.to_html(), corners, drop]
	var tex: ImageTexture = _boxes.get(key)
	if tex == null:
		var side := m * 2 + 1
		var img := Image.create_empty(side, side + lip + drop, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		if lip > 0:
			_shape(img, drop + lip, side, steps, corners, lip_color, lip_color, 0)
		_shape(img, drop, side, steps, corners, fill, border, line)
		tex = ImageTexture.create_from_image(img)
		_boxes[key] = tex
	var b := StyleBoxTexture.new()
	b.texture = tex
	b.texture_margin_left = m
	b.texture_margin_right = m
	b.texture_margin_top = m + drop
	b.texture_margin_bottom = m + lip
	b.content_margin_left = 0
	b.content_margin_right = 0
	b.content_margin_top = 0
	b.content_margin_bottom = 0
	return b


static func _shape(img: Image, top: int, side: int, steps: Array[int], corners: int, fill: Color, border: Color, line: int) -> void:
	for y in side:
		for x in side:
			if _cut(x, y, side, steps, corners):
				continue
			var edge := false
			for d in range(1, line + 1):
				if _cut(x - d, y, side, steps, corners) or _cut(x + d, y, side, steps, corners) \
						or _cut(x, y - d, side, steps, corners) or _cut(x, y + d, side, steps, corners):
					edge = true
					break
			img.set_pixel(x, top + y, border if edge else fill)


static func _cut(x: int, y: int, side: int, steps: Array[int], corners: int) -> bool:
	if x < 0 or y < 0 or x >= side or y >= side:
		return true
	var n := steps.size()
	var up := y
	var down := side - 1 - y
	if up < n:
		if corners & 1 and x < steps[up]:
			return true
		if corners & 2 and x >= side - steps[up]:
			return true
	if down < n:
		if corners & 8 and x < steps[down]:
			return true
		if corners & 4 and x >= side - steps[down]:
			return true
	return false


static func label(value: String, size_px: int, color: Color = PAPER, requested: Font = null) -> Label:
	var l := Label.new()
	l.text = value
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var picked := face(requested if requested else BODY, size_px)
	l.add_theme_font_override("font", picked[0])
	l.add_theme_font_size_override("font_size", picked[1])
	l.set_meta("text_size", size_px)
	l.set_meta("text_face", requested if requested else BODY)
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("line_spacing", 0 if picked[0] == PIXEL else 2)
	return l


## Gives a label a dark outline so it reads over busy art.
static func outlined(l: Label) -> Label:
	l.add_theme_color_override("font_outline_color", INK)
	l.add_theme_constant_override("outline_size", 4)
	return l


## A small pixel icon at a whole-number scale, centred in a square.
static func icon(key: String, extent: int, tint: Color = PAPER, scale := 0) -> Control:
	var tex: Texture2D = ICONS[key]
	var times := scale if scale > 0 else maxi(1, floori(extent / tex.get_size().x))
	var pic := Painted.new(func(ci: Control) -> void:
		var drawn := tex.get_size() * times
		ci.draw_texture_rect(tex, Rect2(((ci.size - drawn) * 0.5).floor(), drawn), false, tint), Vector2(extent, extent))
	return pic


## Pixel art drawn at ART_SCALE, centred and cropped to the control.
static func picture(tex: Texture2D, height := 0) -> Control:
	var drawn := tex.get_size() * ART_SCALE
	var pic := Painted.new(func(ci: Control) -> void:
		var at := Vector2(floorf((ci.size.x - drawn.x) * 0.5), floorf(ci.size.y - drawn.y))
		ci.draw_texture_rect(tex, Rect2(at, drawn), false), Vector2(0, height if height > 0 else drawn.y))
	pic.clip_contents = true
	return pic


## A raised button: a darker lip underneath that disappears when pressed, so
## the face drops into its place.
static func button(caption: String, fill: Color, fg: Color, size_px := 15) -> Button:
	var b := Button.new()
	b.text = caption
	b.custom_minimum_size.y = 40
	b.add_theme_font_override("font", BODY_MEDIUM)
	b.add_theme_font_size_override("font_size", caption_size(size_px))
	b.set_meta("caption_size", size_px)
	b.set_meta("caption_pill", false)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(key, fg)
	b.add_theme_color_override("font_disabled_color", DIM)
	b.add_theme_stylebox_override("normal", _key(fill, false))
	b.add_theme_stylebox_override("hover", _key(fill.lightened(0.05), false))
	b.add_theme_stylebox_override("pressed", _key(fill.darkened(0.06), true))
	b.add_theme_stylebox_override("hover_pressed", _key(fill.darkened(0.06), true))
	b.add_theme_stylebox_override("disabled", _key(SURFACE, false))
	var f := box(Color.TRANSPARENT, 4, MINT, 1)
	f.draw_center = false
	b.add_theme_stylebox_override("focus", f)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return b


const LIP := 4


static func _key(fill: Color, down: bool) -> StyleBoxTexture:
	var lip_color := CORAL_LIP if fill == CORAL else fill.darkened(0.4)
	var k := box(fill, 4, Color.TRANSPARENT, 0, 0 if down else LIP, lip_color, 15, LIP if down else 0)
	k.content_margin_left = 10
	k.content_margin_right = 10
	k.content_margin_top = LIP if down else 0
	k.content_margin_bottom = 0 if down else LIP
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


## A chip button, filled or outlined, with stepped corners.
static func pill(caption: String, fill: Color, fg: Color, size_px := 13, outline := false) -> Button:
	var b := button(caption, fill, fg, size_px)
	b.custom_minimum_size = Vector2(0, 40)
	b.add_theme_font_override("font", BODY)
	b.add_theme_font_size_override("font_size", caption_size(size_px, true))
	b.set_meta("caption_pill", true)
	for key in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		var face_fill := Color.TRANSPARENT if outline else fill
		if key.contains("pressed"):
			face_fill = Color(fill, 0.22) if outline else fill.darkened(0.12)
		var look := box(face_fill, 4, fill if outline else Color.TRANSPARENT, 1 if outline else 0)
		if key == "focus":
			look = box(Color.TRANSPARENT, 4, MINT, 1)
			look.draw_center = false
		look.content_margin_left = 12
		look.content_margin_right = 12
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


## Small caps heading in the pixel face.
static func kicker(text: String, color: Color = CORAL, _size_px := 13) -> Label:
	return label(text.to_upper(), 8, color, PIXEL)


## Shared look for things every screen uses: the default font, scroll bars
## and pop-up dialogs.
static func dress(theme: Theme) -> void:
	theme.default_font = BODY
	theme.default_font_size = roundi(BODY_SIZE * text_scale)
	var grab := box(SCROLL, 4)
	grab.content_margin_left = 2
	grab.content_margin_right = 2
	for key in ["grabber", "grabber_highlight", "grabber_pressed"]:
		theme.set_stylebox(key, "VScrollBar", grab)
	var track := StyleBoxEmpty.new()
	track.content_margin_left = 2
	track.content_margin_right = 2
	theme.set_stylebox("scroll", "VScrollBar", track)
	theme.set_stylebox("scroll_focus", "VScrollBar", track)
	var sheet := box(PANEL, 8, LINE, 1)
	sheet.content_margin_left = 12
	sheet.content_margin_right = 12
	sheet.content_margin_top = 10
	sheet.content_margin_bottom = 10
	theme.set_stylebox("panel", "AcceptDialog", sheet)
	theme.set_stylebox("embedded_border", "Window", box(PANEL, 8, LINE, 1))
	theme.set_font("title_font", "Window", DISPLAY)
	theme.set_font_size("title_font_size", "Window", 22)
	theme.set_color("title_color", "Window", PAPER)
