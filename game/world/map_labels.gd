class_name MapLabels
extends Node2D
## Names on the map in the pixel font, a constant size on screen over the
## moving city. What shows depends on the zoom: water and neighbourhoods
## always, then causeways, shields and street names from 1/2x, then parks and
## islands as they come into range. Text is only ever level or turned a
## quarter, so its pixels stay square. Labels never overlap each other or a
## pin, and a label that would be cut off at the edge waits until it fits.
## Thresholds are on the flat map's scale, where 1x showed a map unit as a
## pixel; the isometric view shows it about twice as large.

const StreetStyle = preload("res://game/skin.gd")
const PAPER := Color("#fff2e0")
const MUTED := Color("#a493c9")
const MINT := Color("#85e6cd")
const CORAL := Color("#ff9f89")
const LEAF := Color("#a6e8bc")
const HALO := Color("#0b0716")
const SHIELD := Color("#2f2552")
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
	var z := camera.zoom_level * 2.0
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
	if z >= 0.95:
		for bridge in city.causeways:
			if bridge.path.size() > 1 and bridge.title != "Tide Pier":
				var seg := _longest(bridge.path)
				var a := camera.map_to_screen(seg[0])
				var b := camera.map_to_screen(seg[1])
				var angle := _upright((b - a).angle())
				var normal := Vector2.from_angle(_quarter(angle) - PI / 2) * 9.0
				_place_text(bridge.title.to_upper(), camera.screen_to_map((a + b) * 0.5 + normal), rad_to_deg(angle), SIZE,
					Color(MUTED, 0.9 if bridge.unlock_level <= level else 0.55), _body, view)
	for m in city.landmarks:
		if m.kind != LandmarkDef.Kind.WATER and z >= _step_for(m.min_zoom):
			var tint := LEAF if m.kind == LandmarkDef.Kind.PARK else PAPER
			_place_text(m.title.to_upper(), m.position, _on_screen(m.angle), SIZE, tint, _body, view)
	if z >= 0.95:
		for road in city.roads:
			if not road.shield.is_empty():
				_shields(road, view)
	if z >= 0.95:
		for road in city.roads:
			if road.kind == RoadDef.Kind.MAIN and not road.title.is_empty():
				_street(road, view)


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


## Number badges along a highway, about every 260 pixels on screen.
func _shields(road: RoadDef, view: Rect2) -> void:
	var gap := 260.0
	var carry := 90.0
	for k in range(1, road.path.size()):
		var a := camera.map_to_screen(road.path[k - 1])
		var b := camera.map_to_screen(road.path[k])
		var length := a.distance_to(b)
		var t := carry
		while t < length:
			var at := a.lerp(b, t / length)
			var width := ceilf(_body.get_string_size(road.shield, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE).x) + 6.0
			var box := Rect2((at - Vector2(width, 11) * 0.5).round(), Vector2(width, 11))
			if _free(box, view):
				_taken.append(box.grow(2.0))
				shown.append([road.shield, box])
				draw_rect(box, CORAL)
				draw_rect(box.grow(-1), SHIELD)
				draw_string(_body, Vector2(box.position.x + 3, box.position.y + 9), road.shield,
					HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, PAPER)
			t += gap
		carry = t - length


## A street's name along the longest stretch of it that's on screen.
func _street(road: RoadDef, view: Rect2) -> void:
	var best_a := Vector2.ZERO
	var best_b := Vector2.ZERO
	for k in range(1, road.path.size()):
		var cut := _clip_segment(camera.map_to_screen(road.path[k - 1]), camera.map_to_screen(road.path[k]), view)
		if cut.size() == 2 and cut[0].distance_to(cut[1]) > best_a.distance_to(best_b):
			best_a = cut[0]
			best_b = cut[1]
	var width := _body.get_string_size(road.title.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE).x
	if best_a.distance_to(best_b) < width + 24.0:
		return
	var angle := _upright((best_b - best_a).angle())
	_place_text(road.title.to_upper(), camera.screen_to_map((best_a + best_b) * 0.5), rad_to_deg(angle), SIZE, Color(PAPER, 0.85), _body, view)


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


static func _longest(path: PackedVector2Array) -> Array:
	var best := [path[0], path[1]]
	for k in range(1, path.size()):
		if path[k].distance_to(path[k - 1]) > best[0].distance_to(best[1]):
			best = [path[k - 1], path[k]]
	return best


## The part of a segment inside a rectangle, or [] if none.
static func _clip_segment(a: Vector2, b: Vector2, r: Rect2) -> Array:
	var t0 := 0.0
	var t1 := 1.0
	var d := b - a
	for edge in [[-d.x, a.x - r.position.x], [d.x, r.end.x - a.x], [-d.y, a.y - r.position.y], [d.y, r.end.y - a.y]]:
		var p: float = edge[0]
		var q: float = edge[1]
		if is_zero_approx(p):
			if q < 0.0:
				return []
		else:
			var t := q / p
			if p < 0.0:
				t0 = maxf(t0, t)
			else:
				t1 = minf(t1, t)
	if t0 > t1:
		return []
	return [a + d * t0, a + d * t1]
