extends RefCounted

const BODY = preload("res://assets/fonts/body.ttf")
const DISPLAY = preload("res://assets/fonts/display.ttf")
const INK := Color("#171425")
const PANEL := Color("#241c35")
const SURFACE := Color("#362a47")
const PAPER := Color("#fff5e9")
const MUTED := Color("#c6bbd1")
const CORAL := Color("#ff9f89")
const PINK := Color("#fb7da3")
const MINT := Color("#85e6cd")
const LINE := Color("#57465f")
const GOLD := Color("#ffd59d")
const VIOLET := Color("#b59cf2")
const ALERT := Color("#ff5a64")
const ICONS := {
	"map": preload("res://assets/pixel/map.png"),
	"chat": preload("res://assets/pixel/chat.png"),
	"house": preload("res://assets/pixel/house.png"),
	"gear": preload("res://assets/pixel/gear.png"),
	"inventory": preload("res://assets/pixel/inventory.png"),
	"bag": preload("res://assets/pixel/bag.png"),
	"brick": preload("res://assets/pixel/brick.png"),
	"taffy": preload("res://assets/pixel/taffy.png"),
	"meet": preload("res://assets/pixel/meet.png"),
	"pickup": preload("res://assets/pixel/pickup.png"),
	"sale": preload("res://assets/pixel/sale.png"),
	"rival": preload("res://assets/pixel/rival.png"),
	"drop": preload("res://assets/pixel/drop.png"),
	"den": preload("res://assets/pixel/den.png"),
	"garage": preload("res://assets/pixel/garage.png"),
	"car": preload("res://assets/pixel/car.png"),
	"check": preload("res://assets/pixel/check.png"),
	"lock": preload("res://assets/pixel/lock.png"),
}


## Draw masks at two logical pixels per texel, aligned to the grid.
static func pixel_rect(texture: Texture2D, center: Vector2) -> Rect2:
	var half := texture.get_size()
	return Rect2(center.round() - half, half * 2.0)

static func box(fill: Color, radius: int=0, border: Color=Color.TRANSPARENT, line: int=0) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = fill
	b.set_corner_radius_all(radius)
	b.set_border_width_all(line)
	b.border_color = border
	b.content_margin_left=0
	b.content_margin_right=0
	b.content_margin_top=0
	b.content_margin_bottom=0
	return b

static func label(value: String, size_px: int, color: Color=PAPER, face: Font=BODY) -> Label:
	var l := Label.new()
	l.text=value
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font",face)
	l.add_theme_font_size_override("font_size",size_px)
	l.add_theme_color_override("font_color",color)
	return l

static func icon(key: String, extent: int, tint: Color=PAPER) -> TextureRect:
	var pic := TextureRect.new()
	pic.texture=ICONS[key]
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pic.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.custom_minimum_size=Vector2(extent,extent)
	pic.self_modulate=tint
	pic.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return pic

static func button(caption: String, fill: Color, fg: Color, size_px:=15) -> Button:
	var b:=Button.new()
	b.text=caption
	b.custom_minimum_size.y=48
	b.add_theme_font_override("font",BODY)
	b.add_theme_font_size_override("font_size",size_px)
	for key in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		b.add_theme_color_override(key,fg)
	b.add_theme_color_override("font_disabled_color",MUTED)
	b.add_theme_stylebox_override("normal",box(fill,10))
	b.add_theme_stylebox_override("hover",box(fill.lightened(.045),10))
	b.add_theme_stylebox_override("pressed",box(fill.darkened(.13),10))
	b.add_theme_stylebox_override("disabled",box(SURFACE,10))
	var f:=box(Color.TRANSPARENT,10,MINT,2)
	f.draw_center=false
	b.add_theme_stylebox_override("focus",f)
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	return b

static func margin(child: Control, left: int, top: int, right: int, bottom: int) -> MarginContainer:
	var pad:=MarginContainer.new()
	pad.add_theme_constant_override("margin_left",left)
	pad.add_theme_constant_override("margin_top",top)
	pad.add_theme_constant_override("margin_right",right)
	pad.add_theme_constant_override("margin_bottom",bottom)
	pad.add_child(child)
	return pad

static func column(sep: int) -> VBoxContainer:
	var v:=VBoxContainer.new()
	v.add_theme_constant_override("separation",sep)
	return v

static func row(sep: int) -> HBoxContainer:
	var h:=HBoxContainer.new()
	h.add_theme_constant_override("separation",sep)
	return h

static func clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()


## A rounded chip button, filled or outlined.
static func pill(caption: String, fill: Color, fg: Color, size_px := 13, outline := false) -> Button:
	var b := button(caption, fill, fg, size_px)
	b.custom_minimum_size = Vector2(0, 40)
	for key in ["normal", "hover", "pressed", "focus"]:
		var look := box(Color.TRANSPARENT if outline else fill, 20, fill if outline else Color.TRANSPARENT, 1 if outline else 0)
		if key == "pressed":
			look.bg_color = Color(fill, 0.25) if outline else fill.darkened(0.13)
		if key == "focus":
			look.draw_center = false
			look.border_color = MINT
			look.set_border_width_all(2)
		look.content_margin_left = 14
		look.content_margin_right = 14
		b.add_theme_stylebox_override(key, look)
	return b


## Wraps a label at a known width from its first frame, so a new label never
## asks for one word per line and pushes a layout off a small screen.
static func wrap(l: Label, width: float) -> Label:
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size.x = maxf(width, 120.0)
	return l


## "$1,240"
static func money(amount: int) -> String:
	var digits := str(absi(amount))
	var out := ""
	while digits.length() > 3:
		out = "," + digits.right(3) + out
		digits = digits.left(digits.length() - 3)
	return ("-" if amount < 0 else "") + "$" + digits + out


## Small caps heading in the display face.
static func kicker(text: String, color: Color = CORAL, size_px := 13) -> Label:
	return label(text, size_px, color, DISPLAY)
