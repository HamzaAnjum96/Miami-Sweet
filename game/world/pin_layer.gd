class_name PinLayer
extends Node2D
## Draws map markers that stay the same size on screen at any zoom. Used by
## the preview tool; on the main screen each marker is a PinButton, which
## draws itself with the same paint() so both always match.
## Colour always comes with a shape or label: coral = take a job, mint =
## ready to collect, ring = running, padlock = locked teaser.

const CORAL := Color("#ff9f89")
const MINT := Color("#85e6cd")
const GOLD := Color("#ffd59d")
const INK := Color("#171425")
const SURFACE := Color("#362a47")
const PAPER := Color("#fff5e9")
const MUTED := Color("#c6bbd1")
const FONT := preload("res://assets/fonts/body.ttf")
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


func _draw() -> void:
	for p in city.places:
		var status := int(states.get(p.id, -1))
		if status >= 0:
			draw_set_transform(p.position, 0.0, Vector2.ONE / zoom)
			paint(self, p, status, float(progress.get(p.id, 0.0)), p.id == selected)
	draw_set_transform(Vector2.ZERO)


## Draws one marker centred on the canvas item's current origin, with its
## name tag underneath.
static func paint(ci: CanvasItem, p: PlaceDef, status: int, done: float, chosen: bool, with_tag := true) -> void:
	var locked := status == JobBoard.Status.LOCKED
	var fill := MINT if status == JobBoard.Status.READY else (CORAL if status == JobBoard.Status.AVAILABLE else SURFACE)
	if chosen:
		ci.draw_circle(Vector2.ZERO, 24.0, Color(CORAL, 0.22), true, -1.0, true)
	ci.draw_circle(Vector2(1, 2), 15.5, Color(0, 0, 0, 0.45), true, -1.0, true)
	ci.draw_circle(Vector2.ZERO, 15.0, fill, true, -1.0, true)
	ci.draw_circle(Vector2.ZERO, 15.0, PAPER if chosen else Color(PAPER, 0.25 if locked else 0.6), false, 1.5, true)
	if status == JobBoard.Status.RUNNING:
		ci.draw_arc(Vector2.ZERO, 19.0, -PI / 2, -PI / 2 + TAU * done, 32, MINT, 3.0, true)
	var glyph := INK if fill != SURFACE else (MUTED if locked else PAPER)
	if locked:
		ci.draw_rect(Rect2(-6, -2, 12, 9), glyph)
		ci.draw_arc(Vector2(0, -2), 4.0, PI, TAU, 12, glyph, 2.0, true)
	elif ICONS.has(p.icon):
		ci.draw_texture_rect(ICONS[p.icon], Rect2(-9, -9, 18, 18), false, glyph)
	else:
		_shape(ci, p.icon, glyph)
	if status == JobBoard.Status.READY:
		# A tick as well as the mint colour, so "ready" reads without colour.
		ci.draw_circle(Vector2(11, -11), 6.5, PAPER, true, -1.0, true)
		ci.draw_polyline(PackedVector2Array([Vector2(8, -11), Vector2(10.5, -8.5), Vector2(14.5, -13.5)]), INK, 1.8, true)
	if not with_tag:
		return
	var width := FONT.get_string_size(p.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 12.0
	var tag := Rect2(-width / 2, 19, width, 17)
	ci.draw_rect(tag, Color(INK, 0.92))
	ci.draw_rect(tag, Color(PAPER, 0.12), false, 1.0)
	ci.draw_string(FONT, Vector2(-width / 2 + 6, 31), p.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, MUTED if locked else PAPER)


## Simple glyphs for places without an icon file yet.
static func _shape(ci: CanvasItem, icon: String, color: Color) -> void:
	var cut := SURFACE if color == INK else INK
	match icon:
		"den":
			ci.draw_colored_polygon(PackedVector2Array([Vector2(-8, -1), Vector2(0, -8), Vector2(8, -1), Vector2(8, 8), Vector2(-8, 8)]), color)
			ci.draw_rect(Rect2(-2.5, 2, 5, 6), cut)
		"garage":
			ci.draw_colored_polygon(PackedVector2Array([Vector2(-9, -2), Vector2(0, -8), Vector2(9, -2), Vector2(9, 8), Vector2(-9, 8)]), color)
			for k in 3:
				ci.draw_line(Vector2(-6, 1 + k * 2.5), Vector2(6, 1 + k * 2.5), cut, 1.2)
		"car":
			ci.draw_rect(Rect2(-9, -2, 18, 7), color)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(-5, -2), Vector2(-3, -7), Vector2(4, -7), Vector2(6, -2)]), color)
			ci.draw_circle(Vector2(-5, 6), 2.4, color)
			ci.draw_circle(Vector2(5, 6), 2.4, color)
