class_name CityMapView
extends Node2D
## Draws the city from data: water, land, blocks with a fake-3D lift, lit
## avenues, highways, causeways and labels. Districts above the player's
## level are dimmed and their causeways are closed.
## Everything is vector, so it stays sharp at any zoom and can be animated.

const BAY := Color("#0d4552")
const OCEAN := Color("#0a3340")
const ASPHALT := Color("#1c1630")
const SHADOW := Color(0.03, 0.02, 0.07, 0.6)
const PARK := Color("#244a40")
const AIRFIELD := Color("#262338")
const RUNWAY := Color("#3b3a55")
const SAND := Color("#e8c08f")
const DECK := Color("#2c2342")
const LAMP := Color("#ffd59d")
const AVENUE := Color(1.0, 0.62, 0.54, 0.30)
const HIGHWAY_CORE := Color(1.0, 0.62, 0.54, 0.85)
const HIGHWAY_GLOW := Color(0.98, 0.49, 0.64, 0.20)
const LOCKED_VEIL := Color(0.09, 0.08, 0.15, 0.55)
const PAPER := Color("#fff5e9")
const MUTED := Color("#c6bbd1")
const MINT := Color("#85e6cd")

@export var city: CityData
@export var level := 1:
	set(value):
		level = value
		queue_redraw()

var baked: Dictionary
var label_font: FontVariation

## One bake per city outline for the whole run.
static var _bakes: Dictionary = {}


func _ready() -> void:
	if baked.is_empty():
		if not _bakes.has(city):
			_bakes[city] = CityGenerator.bake(city)
		baked = _bakes[city]
	# Signed-distance glyphs keep district names sharp at any zoom.
	var face: FontFile = preload("res://assets/fonts/display.ttf").duplicate()
	face.multichannel_signed_distance_field = true
	label_font = FontVariation.new()
	label_font.base_font = face
	label_font.spacing_glyph = 3


func is_open(district_index: int) -> bool:
	return city.districts[district_index].unlock_level <= level


func _draw() -> void:
	draw_rect(Rect2(-Vector2(600, 600), city.size + Vector2(1200, 1200)), BAY)
	if not city.ocean.is_empty():
		draw_colored_polygon(city.ocean, OCEAN)
	for piece: PackedVector2Array in baked.land:
		draw_colored_polygon(piece, ASPHALT)
		var shore := piece.duplicate()
		shore.append(piece[0])
		draw_polyline(shore, Color(MINT, 0.22), 2.0, true)
	for beach in city.beaches:
		draw_colored_polygon(beach, Color(SAND, 0.55))
	for park in city.parks:
		draw_colored_polygon(park, PARK)
	if not city.airfield.is_empty():
		draw_colored_polygon(city.airfield, AIRFIELD)
		for runway in city.runways:
			draw_polyline(runway, RUNWAY, 7.0, true)
			draw_dashed_line(runway[0], runway[-1], Color(PAPER, 0.35), 0.8, 5.0)
	_draw_blocks()
	for avenue: Array in baked.avenues:
		if is_open(avenue[0]):
			draw_polyline(avenue[1], AVENUE, 1.6, true)
	for road in city.highways:
		draw_polyline(road, HIGHWAY_GLOW, city.highway_width + 6.0, true)
		draw_polyline(road, ASPHALT, city.highway_width, true)
		draw_polyline(road, HIGHWAY_CORE, 1.4, true)
	for area: Array in baked.areas:
		if not is_open(area[0]):
			draw_colored_polygon(area[1], LOCKED_VEIL)
	for bridge in city.causeways:
		_draw_causeway(bridge)
	_draw_labels()


func _draw_blocks() -> void:
	var lift := Vector2(0.55, 1.0)
	for block: Array in baked.blocks:
		var shift: Vector2 = lift * float(block[2])
		draw_colored_polygon(Transform2D(0.0, shift) * (block[3] as PackedVector2Array), SHADOW)
	for block: Array in baked.blocks:
		var d := city.districts[block[0]]
		var tint := d.tint.lightened(0.08 * block[1]) if block[1] > 0.0 else d.tint.darkened(-0.08 * block[1])
		if not is_open(block[0]):
			tint = tint.darkened(0.25)
		draw_colored_polygon(block[3], tint)


func _draw_causeway(bridge: CausewayDef) -> void:
	var open := bridge.unlock_level <= level
	draw_polyline(bridge.path, Color(0, 0, 0, 0.35), 7.0, true)
	draw_polyline(bridge.path, DECK if open else ASPHALT, 4.5, true)
	if open:
		var total := 0.0
		for k in range(1, bridge.path.size()):
			var a := bridge.path[k - 1]
			var b := bridge.path[k]
			var length := a.distance_to(b)
			var t := fmod(12.0 - fmod(total, 12.0), 12.0)
			while t < length:
				draw_circle(a.lerp(b, t / length), 1.0, LAMP, true, -1.0, true)
				t += 12.0
			total += length
	else:
		for end in [bridge.path[0], bridge.path[-1]]:
			draw_line(end + Vector2(-4, -4), end + Vector2(4, 4), MUTED, 1.4, true)
			draw_line(end + Vector2(-4, 4), end + Vector2(4, -4), MUTED, 1.4, true)


func _draw_labels() -> void:
	for text: String in city.water_labels:
		_label(text, city.water_labels[text], 26, Color(MINT, 0.38))
	for d in city.districts:
		if d.label_at == Vector2.ZERO:
			continue
		if d.unlock_level <= level:
			_label(d.title.to_upper(), d.label_at, 15, Color(PAPER, 0.82))
		else:
			_label(d.title.to_upper(), d.label_at, 13, Color(MUTED, 0.55))
			_label("LEVEL %d" % d.unlock_level, d.label_at + Vector2(0, 13), 10, Color(MUTED, 0.5))


func _label(text: String, at: Vector2, size_px: int, color: Color) -> void:
	var width := label_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	var origin := at - Vector2(width * 0.5, -size_px * 0.35)
	draw_string_outline(label_font, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 4, Color(0.05, 0.04, 0.1, 0.75))
	draw_string(label_font, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)
