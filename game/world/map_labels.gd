class_name MapLabels
extends Node2D
## Names on the map in the pixel font, a constant size on screen over the
## moving city. What shows depends on the zoom: water and neighbourhoods
## always, then parks and islands as they come into range. Roads have no
## names on the map: the city is read from its shape and streets. Text is only ever level or turned a
## quarter, so its pixels stay square. Labels never overlap each other or a
## pin, and a label that would be cut off at the edge waits until it fits.
## Thresholds are on the flat map's scale, where 1x showed a map unit as a
## pixel; the isometric view shows it as large as the baker's scale.

const StreetStyle = preload("res://game/skin.gd")
const PAPER := Color("#fff2e0")
const MUTED := Color("#a493c9")
const MINT := Color("#85e6cd")
const CORAL := Color("#ff9f89")
const LEAF := Color("#a6e8bc")
const HALO := Color("#0b0716")
const SIZE := 8

var city: CityData
var camera: MapCamera
var level := 1
## Screen rects (pins, arrows) that labels keep clear of.
var obstacles: Array[Rect2] = []
## District ids that matter right now (the selected place, ready jobs). At
## low zoom the other names step back.
var related: Dictionary = {}
## Pixels at the bottom of the map hidden behind the job sheet.
var inset_bottom := 0.0
## What was drawn last frame, for tests: [text, screen rect].
var shown: Array = []

var _display: FontVariation
var _wide: FontVariation
var _body: FontVariation
var _taken: Array[Rect2] = []


func _ready() -> void:
	_display = _font(1)
	_wide = _font(3)
	_body = _font(0)


static func _font(spacing: int) -> FontVariation:
	var v := FontVariation.new()
	v.base_font = StreetStyle.SMALL
	v.spacing_glyph = spacing
	return v


## The zoom from which a landmark shows, from its old zoom threshold.
static func _step_for(min_zoom: float) -> float:
	if min_zoom <= 0.7:
		return 0.5
	if min_zoom <= 1.3:
		return 1.0
	if min_zoom <= 2.1:
		return 2.0
	return 3.0


func _draw() -> void:
	shown.clear()
	_taken.clear()
	for r in obstacles:
		_taken.append(r.grow(3.0))
	var z := camera.zoom_level * camera.projection.x.x
	var view := Rect2(Vector2(4, 4), camera.view_size - Vector2(8, 8 + inset_bottom))
	# Before layout, or under a sheet taller than the map, there's no room for names.
	if view.size.x <= 0.0 or view.size.y <= 0.0:
		return
	var low := z < 0.75
	# Neighbourhoods that matter now, then the water, then the rest.
	for pass_related in [true, false]:
		for d in city.districts:
			if d.label_at == Vector2.ZERO or related.has(d.id) != pass_related:
				continue
			var open := d.unlock_level <= level
			var alpha := 0.95 if (pass_related or not low) else 0.6
			if not open:
				alpha = 0.5 if not low else 0.38
			var sub := "" if open else "LEVEL %d" % d.unlock_level
			_place_text(d.title.to_upper(), d.label_at, 0.0, SIZE, Color(PAPER if open else MUTED, alpha), _display, view, sub)
		if pass_related:
			for m in city.landmarks:
				if m.kind == LandmarkDef.Kind.WATER and z >= _step_for(m.min_zoom):
					_place_text(m.title, m.position, _on_screen(m.angle), SIZE, Color(MINT, 0.75), _wide, view)
	for m in city.landmarks:
		if m.kind != LandmarkDef.Kind.WATER and z >= _step_for(m.min_zoom):
			var tint := LEAF if m.kind == LandmarkDef.Kind.PARK else PAPER
			_place_text(m.title.to_upper(), m.position, _on_screen(m.angle), SIZE, tint, _body, view)


## Places one label centred on a city point, turned by an angle on screen.
## Returns false if it didn't fit.
func _place_text(text: String, at: Vector2, degrees: float, size: int, color: Color, font: Font,
		view: Rect2, sub := "") -> bool:
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var height := size + 2.0 + (10.0 if not sub.is_empty() else 0.0)
	var centre := camera.map_to_screen(at).round()
	var angle := _quarter(deg_to_rad(degrees))
	var box := _box(centre, Vector2(width + 6, height + 4), angle)
	if not _free(box, view):
		return false
	_taken.append(box)
	shown.append([text, box])
	draw_set_transform(centre, angle)
	var origin := Vector2(floorf(-width * 0.5), 4.0 - (5.0 if not sub.is_empty() else 0.0))
	draw_string_outline(font, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 2, HALO)
	draw_string(font, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
	if not sub.is_empty():
		var sub_width := font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var sub_origin := Vector2(floorf(-sub_width * 0.5), origin.y + 10.0)
		draw_string_outline(font, sub_origin, sub, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 2, HALO)
		draw_string(font, sub_origin, sub, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(CORAL, clampf(color.a + 0.15, 0.0, 1.0)))
	draw_set_transform(Vector2.ZERO)
	return true


## An angle on the flat map (degrees) as an upright angle on screen (degrees).
func _on_screen(degrees: float) -> float:
	var d := camera.projection.basis_xform(Vector2.from_angle(deg_to_rad(degrees)))
	return rad_to_deg(_upright(d.angle()))


## Pixel text is only drawn level or turned a quarter.
static func _quarter(angle: float) -> float:
	var a := wrapf(angle, -PI, PI)
	if absf(absf(a) - PI / 2) < deg_to_rad(25.0):
		return -PI / 2 if a < 0.0 else PI / 2
	return 0.0


func _free(box: Rect2, view: Rect2) -> bool:
	if not view.encloses(box):
		return false
	for other in _taken:
		if other.intersects(box):
			return false
	return true


static func _box(centre: Vector2, extent: Vector2, angle: float) -> Rect2:
	var half := extent * 0.5
	var r := Rect2(centre, Vector2.ZERO)
	for corner in [Vector2(-half.x, -half.y), Vector2(half.x, -half.y), Vector2(half.x, half.y), Vector2(-half.x, half.y)]:
		r = r.expand(centre + corner.rotated(angle))
	return r


## Keeps text reading left to right.
static func _upright(angle: float) -> float:
	var a := wrapf(angle, -PI, PI)
	if a > PI / 2:
		a -= PI
	elif a < -PI / 2:
		a += PI
	return a
