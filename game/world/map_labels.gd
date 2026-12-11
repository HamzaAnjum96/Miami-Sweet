class_name MapLabels
extends Node2D
## Names on the map, drawn at a constant size on screen over the moving city.
## What shows depends on the zoom: water and neighbourhoods always, then
## causeways, islands and parks, then highway shields and street names along
## their streets. Labels never overlap each other or a pin, and a label that
## would be cut off at the edge of the map waits until it fits.

const PAPER := Color("#fff5e9")
const MUTED := Color("#c6bbd1")
const MINT := Color("#85e6cd")
const CORAL := Color("#ff9f89")
const LEAF := Color("#a6dcbc")
const HALO := Color(0.05, 0.04, 0.1, 0.8)
const SHIELD := Color("#3a2950")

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
	_display = _font(preload("res://assets/fonts/display.ttf"), 3)
	_wide = _font(preload("res://assets/fonts/display.ttf"), 7)
	_body = _font(preload("res://assets/fonts/body.ttf"), 0)


static func _font(file: FontFile, spacing: int) -> FontVariation:
	var face: FontFile = file.duplicate()
	face.multichannel_signed_distance_field = true
	var v := FontVariation.new()
	v.base_font = face
	v.spacing_glyph = spacing
	return v


func _draw() -> void:
	shown.clear()
	_taken.clear()
	for r in obstacles:
		_taken.append(r.grow(3.0))
	var z := camera.zoom_level
	var view := Rect2(Vector2(4, 4), camera.view_size - Vector2(8, 8 + inset_bottom))
	var low := z < 1.0
	# Neighbourhoods that matter now, then the water, then the rest.
	for pass_related in [true, false]:
		for d in city.districts:
			if d.label_at == Vector2.ZERO or related.has(d.id) != pass_related:
				continue
			var open := d.unlock_level <= level
			var alpha := 0.95 if (pass_related or not low) else 0.6
			if not open:
				alpha = 0.5 if not low else 0.38
			var size := 15 if z >= 1.4 else 13
			var sub := "" if open else "LEVEL %d" % d.unlock_level
			_place_text(d.title.to_upper(), d.label_at, 0.0, size, Color(PAPER if open else MUTED, alpha), _display, view, sub)
		if pass_related:
			for m in city.landmarks:
				if m.kind == LandmarkDef.Kind.WATER and z >= m.min_zoom:
					_place_text(m.title, m.position, m.angle, 17 if z < 1.2 else 19, Color(MINT, 0.5), _wide, view)
	if z >= 0.95:
		for bridge in city.causeways:
			if bridge.path.size() > 1 and bridge.title != "Tide Pier":
				var seg := _longest(bridge.path)
				var angle := _upright((seg[1] - seg[0]).angle())
				var normal := Vector2.from_angle(angle - PI / 2) * (9.0 / z)
				_place_text(bridge.title, (seg[0] + seg[1]) * 0.5 + normal, rad_to_deg(angle), 10,
					Color(MUTED, 0.9 if bridge.unlock_level <= level else 0.55), _body, view)
	for m in city.landmarks:
		if m.kind != LandmarkDef.Kind.WATER and z >= m.min_zoom:
			var tint := Color(LEAF, 0.92) if m.kind == LandmarkDef.Kind.PARK else Color(PAPER, 0.78)
			_place_text(m.title, m.position, m.angle, 10, tint, _body, view)
	if z >= 0.55:
		for road in city.roads:
			if not road.shield.is_empty():
				_shields(road, view)
	if z >= 1.35:
		for road in city.roads:
			if road.kind == RoadDef.Kind.MAIN and not road.title.is_empty():
				_street(road, view)


## Places one label centred on a city point. Returns false if it didn't fit.
func _place_text(text: String, at: Vector2, degrees: float, size: int, color: Color, font: Font,
		view: Rect2, sub := "") -> bool:
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var height := size * 1.05 + (11.0 if not sub.is_empty() else 0.0)
	var centre := camera.to_screen(at)
	var angle := deg_to_rad(degrees)
	var box := _box(centre, Vector2(width + 6, height + 4), angle)
	if not _free(box, view):
		return false
	_taken.append(box)
	shown.append([text, box])
	draw_set_transform(centre, angle)
	var origin := Vector2(-width * 0.5, size * 0.36 - (5.5 if not sub.is_empty() else 0.0))
	draw_string_outline(font, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, HALO)
	draw_string(font, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
	if not sub.is_empty():
		var sub_width := font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
		var sub_origin := Vector2(-sub_width * 0.5, origin.y + 12.0)
		draw_string_outline(font, sub_origin, sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, 3, HALO)
		draw_string(font, sub_origin, sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(CORAL, color.a + 0.1))
	draw_set_transform(Vector2.ZERO)
	return true


## Number badges along a highway, about every 260 pixels on screen.
func _shields(road: RoadDef, view: Rect2) -> void:
	var gap := 260.0
	var carry := 90.0
	for k in range(1, road.path.size()):
		var a := camera.to_screen(road.path[k - 1])
		var b := camera.to_screen(road.path[k])
		var length := a.distance_to(b)
		var t := carry
		while t < length:
			var at := a.lerp(b, t / length)
			var width := _body.get_string_size(road.shield, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 12.0
			var box := Rect2(at - Vector2(width, 17) * 0.5, Vector2(width, 17))
			if _free(box, view):
				_taken.append(box.grow(2.0))
				shown.append([road.shield, box])
				draw_rect(box, SHIELD)
				draw_rect(box, CORAL, false, 1.2)
				draw_string(_body, Vector2(box.position.x + 6, box.position.y + 12.5), road.shield,
					HORIZONTAL_ALIGNMENT_LEFT, -1, 10, PAPER)
			t += gap
		carry = t - length


## A street's name along the longest stretch of it that's on screen.
func _street(road: RoadDef, view: Rect2) -> void:
	var best_a := Vector2.ZERO
	var best_b := Vector2.ZERO
	for k in range(1, road.path.size()):
		var cut := _clip_segment(camera.to_screen(road.path[k - 1]), camera.to_screen(road.path[k]), view)
		if cut.size() == 2 and cut[0].distance_to(cut[1]) > best_a.distance_to(best_b):
			best_a = cut[0]
			best_b = cut[1]
	var width := _body.get_string_size(road.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
	if best_a.distance_to(best_b) < width + 24.0:
		return
	var angle := _upright((best_b - best_a).angle())
	_place_text(road.title, camera.to_world((best_a + best_b) * 0.5), rad_to_deg(angle), 10, Color(PAPER, 0.72), _body, view)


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
