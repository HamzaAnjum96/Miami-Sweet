class_name PinLayer
extends Node2D
## Map markers that stay the same size on screen at any zoom. Colour always
## comes with a shape or label: coral = take a job, mint = ready to collect,
## ring = running, padlock = locked teaser. (In the game each pin is also a
## Button with an accessibility name; this layer is the drawing.)

const CORAL := Color("#ff9f89")
const MINT := Color("#85e6cd")
const INK := Color("#171425")
const PANEL := Color("#241c35")
const SURFACE := Color("#362a47")
const PAPER := Color("#fff5e9")
const MUTED := Color("#c6bbd1")
const ICONS := {"meet": preload("res://assets/meet.svg"), "pickup": preload("res://assets/pickup.svg"),
	"sale": preload("res://assets/sale.svg"), "drop": preload("res://assets/drop.svg"),
	"rival": preload("res://assets/rival.svg")}

@export var city: CityData
@export var zoom := 1.0
## Place id -> JobBoard.Status (or -1 / missing to hide the pin).
var states: Dictionary = {}
## Place id -> 0..1 progress for running jobs.
var progress: Dictionary = {}
var selected := ""
var font: Font = preload("res://assets/fonts/body.ttf")


func _draw() -> void:
	for p in city.places:
		var status := int(states.get(p.id, -1))
		if status >= 0:
			draw_set_transform(p.position, 0.0, Vector2.ONE / zoom)
			_pin(p, status)
	draw_set_transform(Vector2.ZERO)


func _pin(p: PlaceDef, status: int) -> void:
	var locked := status == JobBoard.Status.LOCKED
	var fill := MINT if status == JobBoard.Status.READY else (CORAL if status == JobBoard.Status.AVAILABLE else SURFACE)
	if p.id == selected:
		draw_circle(Vector2.ZERO, 24.0, Color(CORAL, 0.22), true, -1.0, true)
	draw_circle(Vector2(1, 2), 15.5, Color(0, 0, 0, 0.45), true, -1.0, true)
	draw_circle(Vector2.ZERO, 15.0, fill, true, -1.0, true)
	draw_circle(Vector2.ZERO, 15.0, PAPER if p.id == selected else Color(PAPER, 0.25 if locked else 0.6), false, 1.5, true)
	if status == JobBoard.Status.RUNNING:
		var t := float(progress.get(p.id, 0.0))
		draw_arc(Vector2.ZERO, 19.0, -PI / 2, -PI / 2 + TAU * t, 32, MINT, 3.0, true)
	var glyph := INK if fill != SURFACE else (MUTED if locked else PAPER)
	if locked:
		_padlock(glyph)
	elif ICONS.has(p.icon):
		draw_texture_rect(ICONS[p.icon], Rect2(-9, -9, 18, 18), false, glyph)
	else:
		_shape(p.icon, glyph)
	var text := p.title
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 12.0
	var tag := Rect2(-width / 2, 19, width, 17)
	draw_rect(tag, Color(INK, 0.92))
	draw_rect(tag, Color(PAPER, 0.12), false, 1.0)
	draw_string(font, Vector2(-width / 2 + 6, 31), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, MUTED if locked else PAPER)


func _padlock(color: Color) -> void:
	draw_rect(Rect2(-6, -2, 12, 9), color)
	draw_arc(Vector2(0, -2), 4.0, PI, TAU, 12, color, 2.0, true)


## Simple glyphs for places without an icon file yet.
func _shape(icon: String, color: Color) -> void:
	match icon:
		"den":
			draw_colored_polygon(PackedVector2Array([Vector2(-8, -1), Vector2(0, -8), Vector2(8, -1), Vector2(8, 8), Vector2(-8, 8)]), color)
			draw_rect(Rect2(-2.5, 2, 5, 6), SURFACE if color == INK else INK)
		"garage":
			draw_colored_polygon(PackedVector2Array([Vector2(-9, -2), Vector2(0, -8), Vector2(9, -2), Vector2(9, 8), Vector2(-9, 8)]), color)
			for k in 3:
				draw_line(Vector2(-6, 1 + k * 2.5), Vector2(6, 1 + k * 2.5), CORAL if color == INK else INK, 1.2)
		"car":
			draw_rect(Rect2(-9, -2, 18, 7), color)
			draw_colored_polygon(PackedVector2Array([Vector2(-5, -2), Vector2(-3, -7), Vector2(4, -7), Vector2(6, -2)]), color)
			draw_circle(Vector2(-5, 6), 2.4, color)
			draw_circle(Vector2(5, 6), 2.4, color)
