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
const ICONS := {
	"meet":preload("res://assets/meet.svg"),"pickup":preload("res://assets/pickup.svg"),
	"sale":preload("res://assets/sale.svg"),"rival":preload("res://assets/rival.svg"),"drop":preload("res://assets/drop.svg"),
	"bag":preload("res://assets/bag.svg"),"brick":preload("res://assets/brick.svg"),"map":preload("res://assets/map.svg"),
	"inventory":preload("res://assets/inventory.svg")
}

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
