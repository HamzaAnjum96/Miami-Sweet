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
const StreetStyle = preload("res://game/skin.gd")

@export var city: CityData
@export var zoom := 1.0
## Place id -> JobBoard.Status (or -1 / missing to hide the pin).
var states: Dictionary = {}
## Place id -> 0..1 progress for running jobs.
var progress: Dictionary = {}
var selected := ""


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _draw() -> void:
	for p in city.places:
		var status := int(states.get(p.id, -1))
		if status >= 0:
			draw_set_transform(p.position, 0.0, Vector2.ONE / zoom)
			paint(self, p, status, float(progress.get(p.id, 0.0)), p.id == selected)
	draw_set_transform(Vector2.ZERO)


## Draws one marker centred on the canvas item's current origin, with its
## optional name tag below or above.
static func paint(ci: CanvasItem, p: PlaceDef, status: int, done: float, chosen: bool, tag_side := 1) -> void:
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
	var key := "lock" if locked else p.icon
	var mask: Texture2D = StreetStyle.ICONS.get(key, StreetStyle.ICONS["meet"])
	ci.draw_texture_rect(mask, StreetStyle.pixel_rect(mask, Vector2.ZERO), false, glyph)
	if status == JobBoard.Status.READY:
		var tick: Texture2D = StreetStyle.ICONS["check"]
		var at := Vector2(11, -11)
		ci.draw_circle(at, 9, PAPER)
		ci.draw_texture_rect(tick, StreetStyle.pixel_rect(tick, at), false, INK)
	if tag_side == 0:
		return
	var tag := tag_rect(p.title, tag_side)
	ci.draw_rect(tag, Color(INK, 0.92))
	ci.draw_rect(tag, Color(PAPER, 0.12), false, 1.0)
	ci.draw_string(FONT, tag.position + Vector2(6, 12), p.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, MUTED if locked else PAPER)


static func tag_rect(title: String, side: int) -> Rect2:
	var width := FONT.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 12.0
	return Rect2(-floorf(width / 2), 19 if side > 0 else -38, width, 17)
