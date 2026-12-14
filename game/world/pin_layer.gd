class_name PinLayer
extends RefCounted
## Draws a place's marker in pixels: a disc in the status colour with the
## place's glyph, plus a shape for each status so colour is never the only
## signal: a tick when ready, a padlock when locked, a progress ring while
## running, a ring when selected and a gold dotted ring during an event.

const StreetStyle = preload("res://game/skin.gd")
const CORAL := Color("#ff9f89")
const MINT := Color("#85e6cd")
const GOLD := Color("#ffd59d")
const GUIDE := Color("#ffe66d")
const INK := Color("#160f2a")
const NIGHT := Color("#0b0716")
const SURFACE := Color("#2f2552")
const PAPER := Color("#fff2e0")
const MUTED := Color("#a493c9")
const RADIUS := 7
const READY_TEXT := "READY TO COLLECT"


## Fills a pixel disc of radius r centred on a pixel.
static func disc(ci: CanvasItem, c: Vector2, r: int, color: Color) -> void:
	for dy in range(-r, r + 1):
		var half := floori(sqrt(float(r * r - dy * dy)) + 0.35)
		ci.draw_rect(Rect2(c.x - half, c.y + dy, half * 2 + 1, 1), color)


## A one-pixel ring; with share < 1 only that part of it, clockwise from the top.
static func ring(ci: CanvasItem, c: Vector2, r: int, color: Color, share := 1.0, dotted := false) -> void:
	var steps := maxi(16, r * 8)
	var seen := {}
	for k in steps:
		var t := float(k) / steps
		if t > share or (dotted and posmod(k * 6 / steps, 2) == 1):
			continue
		var p := (c + Vector2.from_angle(-PI / 2 + t * TAU) * r).round()
		if not seen.has(p):
			seen[p] = true
			ci.draw_rect(Rect2(p, Vector2.ONE), color)


static func paint(ci: CanvasItem, p: PlaceDef, status: int, done: float, chosen: bool, tag_side := 1) -> void:
	if status < 0:
		return
	var fill := SURFACE
	var glyph := PAPER
	match status:
		JobBoard.Status.READY:
			fill = MINT
			glyph = INK
		JobBoard.Status.AVAILABLE:
			fill = CORAL
			glyph = INK
		JobBoard.Status.RUNNING:
			fill = SURFACE
			glyph = GOLD
		JobBoard.Status.LOCKED:
			fill = NIGHT
			glyph = MUTED
		JobBoard.Status.IDLE:
			fill = SURFACE.darkened(0.25)
			glyph = MUTED
	var c := Vector2.ZERO
	disc(ci, c + Vector2(1, 1), RADIUS + 1, Color(0, 0, 0, 0.45))
	disc(ci, c, RADIUS + 1, NIGHT)
	disc(ci, c, RADIUS, fill)
	if chosen:
		ring(ci, c, RADIUS + 2, PAPER)
	if status == JobBoard.Status.RUNNING:
		ring(ci, c, RADIUS + 2, Color(GOLD, 0.35))
		ring(ci, c, RADIUS + 2, GOLD, done)
	var key := "lock" if status == JobBoard.Status.LOCKED else p.icon
	var tex: Texture2D = StreetStyle.ICONS.get(key, StreetStyle.ICONS["meet"])
	var size := tex.get_size()
	# Odd-sized glyphs sit with their middle pixel on the disc's middle pixel.
	ci.draw_texture(tex, c - ((size - Vector2.ONE) * 0.5).floor(), glyph)
	if status == JobBoard.Status.READY:
		disc(ci, c + Vector2(7, -7), 4, NIGHT)
		disc(ci, c + Vector2(7, -7), 3, PAPER)
		ci.draw_texture(StreetStyle.ICONS["check"], c + Vector2(4, -10), INK)
	if tag_side == 0:
		return
	var font: Font = StreetStyle.SMALL
	var text := p.title.to_upper()
	var ready := chosen and status == JobBoard.Status.READY
	var tag := tag_rect(p.title, tag_side, ready, chosen)
	var accent := MINT if ready else (CORAL if chosen else Color(PAPER, 0.25))
	var padding := 5 if chosen else 3
	var baseline := 11 if chosen else 9
	if chosen:
		ci.draw_style_box(StreetStyle.box(INK, 4, accent, 1, 2, NIGHT), tag)
	else:
		ci.draw_rect(tag, NIGHT)
		ci.draw_rect(Rect2(tag.position, Vector2(tag.size.x, 1)), accent)
	ci.draw_string(font, tag.position + Vector2(padding, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1,
		StreetStyle.SMALL_SIZE, PAPER if status != JobBoard.Status.LOCKED else MUTED)
	if ready:
		ci.draw_string(font, tag.position + Vector2(padding, baseline + 10), READY_TEXT,
			HORIZONTAL_ALIGNMENT_LEFT, -1, StreetStyle.SMALL_SIZE, MINT)


## Where a place's name sits, relative to the marker: under it, or over it
## when side is -1. The map reserves these boxes so names never overlap.
static func tag_rect(title: String, side: int, ready := false, chosen := false) -> Rect2:
	var font: Font = StreetStyle.SMALL
	var width := font.get_string_size(title.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, StreetStyle.SMALL_SIZE).x
	if ready:
		width = maxf(width, font.get_string_size(READY_TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, StreetStyle.SMALL_SIZE).x)
	var padding := 5.0 if chosen else 3.0
	var height := (26.0 if ready else 16.0) if chosen else 11.0
	var top := RADIUS + 3.0 if side > 0 else -(RADIUS + 3.0) - height
	return Rect2(Vector2(floorf(-width * 0.5) - padding, top), Vector2(ceilf(width) + padding * 2.0, height))
