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
	"text_size": preload("res://assets/pixel/text_size.png"), "motion": preload("res://assets/pixel/motion.png"),
	"haptic": preload("res://assets/pixel/haptic.png"), "bell": preload("res://assets/pixel/bell.png"),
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


static func emblem(key: String, extent: int, tint: Color) -> Control:
	var tile := PanelContainer.new()
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tile.custom_minimum_size = Vector2(extent, extent)
	tile.add_theme_stylebox_override("panel", box(NIGHT.lerp(tint, 0.16), 8, NIGHT.lerp(tint, 0.68), 1, 3, INK))
	tile.add_child(icon(key, extent - 6, tint))
	return tile


## Pixel art drawn at ART_SCALE, centred and cropped to the control.
static func picture(tex: Texture2D, height := 0) -> Control:
	var drawn := tex.get_size() * ART_SCALE
	var pic := Painted.new(func(ci: Control) -> void:
		var at := Vector2(floorf((ci.size.x - drawn.x) * 0.5), floorf(ci.size.y - drawn.y))
		ci.draw_texture_rect(tex, Rect2(at, drawn), false), Vector2(0, height if height > 0 else drawn.y))
	pic.clip_contents = true
	return pic


## The same stepped, lit face and dark base as the launcher tiles.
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
	var f := box(Color.TRANSPARENT, 14, MINT, 2)
	f.draw_center = false
	b.add_theme_stylebox_override("focus", f)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return b


## Only the middle of the key stretches. The silhouette, lit shoulder and
## lower bevel stay on the artwork's pixel grid at any width.
static func _key(fill: Color, down: bool) -> StyleBoxTexture:
	const SIDE := 31
	const RIM := 9
	const DEPTH := 6
	var drop := 3 if down else 0
	var lip := DEPTH - drop
	var cache_key := "key|%s|%d" % [fill.to_html(), drop]
	var tex: ImageTexture = _boxes.get(cache_key)
	if not tex:
		var img := Image.create_empty(SIDE, SIDE + DEPTH, false, Image.FORMAT_RGBA8)
		img.fill(Color.TRANSPARENT)
		var steps := steps_for(14)
		var base := fill.lerp(INK, 0.6)
		_shape(img, DEPTH, SIDE, steps, 15, base, INK, 1)
		for y in SIDE:
			for x in SIDE:
				if not _cut(x, y, SIDE, steps, 15):
					img.set_pixel(x, y + drop, _key_pixel(fill, x, y, SIDE, steps))
		tex = ImageTexture.create_from_image(img)
		_boxes[cache_key] = tex
	var k := StyleBoxTexture.new()
	k.texture = tex
	k.texture_margin_left = RIM
	k.texture_margin_right = RIM
	k.texture_margin_top = RIM + drop
	k.texture_margin_bottom = RIM + lip
	k.content_margin_left = 10
	k.content_margin_right = 10
	k.content_margin_top = drop
	k.content_margin_bottom = lip
	return k


static func _key_pixel(fill: Color, x: int, y: int, side: int, steps: Array[int]) -> Color:
	if _cut(x, y - 1, side, steps, 15) or _cut(x - 1, y, side, steps, 15) \
			or _cut(x, y + 1, side, steps, 15) or _cut(x + 1, y, side, steps, 15):
		return INK
	if _cut(x, y - 3, side, steps, 15):
		return fill.lerp(PAPER, 0.62 if x < 9 else 0.43)
	if _cut(x - 3, y, side, steps, 15):
		return fill.lerp(PAPER, 0.28)
	if _cut(x, y + 4, side, steps, 15) or _cut(x + 3, y, side, steps, 15):
		return fill.lerp(INK, 0.33)
	if y < 8:
		return fill.lerp(PAPER, 0.18 if y < 5 else 0.08)
	if y > side - 8:
		return fill.lerp(CORAL_LIP if fill == CORAL else INK, 0.16)
	return fill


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


## A secondary key with a quieter face. It still has a rim and travel.
static func pill(caption: String, fill: Color, fg: Color, size_px := 13, outline := false) -> Button:
	var b := button(caption, fill, fg, size_px)
	b.custom_minimum_size = Vector2(0, 40)
	b.add_theme_font_override("font", BODY)
	b.add_theme_font_size_override("font_size", caption_size(size_px, true))
	b.set_meta("caption_pill", true)
	if outline:
		for key in ["normal", "hover", "pressed", "hover_pressed"]:
			var down: bool = key.contains("pressed")
			var face_fill := PANEL.lerp(fill, 0.2 if key == "hover" else 0.11)
			var look := box(face_fill, 8, PANEL.lerp(fill, 0.65), 1, 1 if down else 4, INK, 15, 3 if down else 0)
			look.content_margin_left = 10
			look.content_margin_right = 10
			look.content_margin_top = 3 if down else 0
			look.content_margin_bottom = 1 if down else 4
			b.add_theme_stylebox_override(key, look)
	return b


static func badge(text: String, tint: Color) -> PanelContainer:
	var plate := PanelContainer.new()
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	plate.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	plate.add_theme_stylebox_override("panel", box(NIGHT.lerp(tint, 0.14), 4, NIGHT.lerp(tint, 0.6), 1, 2, INK))
	var caption := kicker(text, tint)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var pad := margin(caption, 7, 3, 7, 5)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_child(pad)
	return plate


static func meter(share: float, tint: Color, reserved := 0.0) -> Control:
	return Painted.new(func(ci: Control) -> void:
		var width := floorf(ci.size.x)
		ci.draw_style_box(box(INK, 3, LINE, 1), Rect2(0, 1, width, 8))
		var room := maxf(0.0, width - 4.0)
		var held := clampf(share, 0.0, 1.0)
		var used := floorf(room * held)
		var incoming := floorf(room * clampf(reserved, 0.0, 1.0 - held))
		if used > 0.0:
			ci.draw_rect(Rect2(2, 3, used, 4), tint.darkened(0.15))
			ci.draw_rect(Rect2(2, 3, used, 1), tint.lightened(0.25))
		for x in range(0, int(incoming), 4):
			ci.draw_rect(Rect2(2 + used + x, 3, mini(2, int(incoming) - x), 4), VIOLET),
		Vector2(36, 10))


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
	var sheet := box(PANEL, 14, FRAME, 2, 4, INK)
	sheet.content_margin_left = 12
	sheet.content_margin_right = 12
	sheet.content_margin_top = 10
	sheet.content_margin_bottom = 10
	theme.set_stylebox("panel", "AcceptDialog", sheet)
	theme.set_stylebox("embedded_border", "Window", box(PANEL, 14, FRAME, 2, 4, INK))
	theme.set_font("title_font", "Window", DISPLAY)
	theme.set_font_size("title_font_size", "Window", 22)
	theme.set_color("title_color", "Window", PAPER)
