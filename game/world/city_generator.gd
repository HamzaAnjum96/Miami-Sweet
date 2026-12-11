class_name CityGenerator
extends RefCounted
## Turns the hand-drawn outline of the city into streets and blocks.
## Deterministic: the same CityData and seed always give the same city.
## Bake it in the editor and ship the result; the phone only draws it.

const MIN_BLOCK_AREA := 14.0


## Returns {land, areas, blocks, avenues}:
##   land:    land polygons with the river cut out
##   areas:   [district index, polygon] per district piece (for unlock overlays)
##   blocks:  [district index, shade -1..1, height, polygon]
##   avenues: [district index, polyline] for the lit avenues
static func bake(city: CityData, seed_value := 1) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var land := _cut_river(city)
	var barriers: Array = []
	for road in city.highways:
		for shape in Geometry2D.offset_polyline(road, city.highway_width * 0.5 + 1.5):
			barriers.append([_bounds(shape), shape])
	for shape in city.parks + city.beaches:
		barriers.append([_bounds(shape), shape])
	if not city.airfield.is_empty():
		barriers.append([_bounds(city.airfield), city.airfield])
	var areas: Array = []
	var blocks: Array = []
	var avenues: Array = []
	for index in city.districts.size():
		var d := city.districts[index]
		for piece in land:
			for area in Geometry2D.intersect_polygons(d.outline, piece):
				if Geometry2D.is_polygon_clockwise(area):
					continue
				areas.append([index, area])
				if d.block.x > 0.0 and d.block.y > 0.0:
					_fill(d, index, area, barriers, rng, blocks, avenues)
	return {"land": land, "areas": areas, "blocks": blocks, "avenues": avenues}


static func _cut_river(city: CityData) -> Array[PackedVector2Array]:
	var water: Array[PackedVector2Array] = []
	if not city.river.is_empty():
		water.assign(Geometry2D.offset_polyline(city.river, city.river_width * 0.5))
	var out: Array[PackedVector2Array] = []
	for piece in city.land:
		var parts: Array[PackedVector2Array] = [piece]
		for channel in water:
			var next: Array[PackedVector2Array] = []
			for part in parts:
				for cut in Geometry2D.clip_polygons(part, channel):
					if not Geometry2D.is_polygon_clockwise(cut):
						next.append(cut)
			parts = next
		out.append_array(parts)
	return out


## Lays the district's street grid over one area and keeps the plots that fit.
static func _fill(d: DistrictDef, index: int, area: PackedVector2Array, barriers: Array,
		rng: RandomNumberGenerator, blocks: Array, avenues: Array) -> void:
	var angle := deg_to_rad(d.grid_angle)
	var u := Vector2(cos(angle), sin(angle))
	var v := Vector2(-sin(angle), cos(angle))
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p in area:
		var local := Vector2(p.dot(u), p.dot(v))
		lo = lo.min(local)
		hi = hi.max(local)
	var box := _bounds(area)
	var near := barriers.filter(func(b: Array) -> bool: return (b[0] as Rect2).intersects(box))
	var i0 := floori(lo.x / d.block.x)
	var i1 := ceili(hi.x / d.block.x)
	var j0 := floori(lo.y / d.block.y)
	var j1 := ceili(hi.y / d.block.y)
	for i in range(i0, i1):
		for j in range(j0, j1):
			if rng.randf() < d.empty_lots:
				continue
			var x0 := i * d.block.x + _gap(d, i)
			var x1 := (i + 1) * d.block.x - _gap(d, i + 1)
			var y0 := j * d.block.y + _gap(d, j)
			var y1 := (j + 1) * d.block.y - _gap(d, j + 1)
			var cell := PackedVector2Array([u * x0 + v * y0, u * x1 + v * y0, u * x1 + v * y1, u * x0 + v * y1])
			var shade := rng.randf_range(-1.0, 1.0)
			var height := d.height * rng.randf_range(0.55, 1.45)
			for piece in _clip(cell, area, near):
				blocks.append([index, shade, height, piece])
	for i in range(i0, i1 + 1):
		if posmod(i, d.avenue_every) == 0:
			_avenue(u * (i * d.block.x) + v * lo.y, u * (i * d.block.x) + v * hi.y, area, index, avenues)
	for j in range(j0, j1 + 1):
		if posmod(j, d.avenue_every) == 0:
			_avenue(u * lo.x + v * (j * d.block.y), u * hi.x + v * (j * d.block.y), area, index, avenues)


## Half the street width on this grid line: avenues are wider.
static func _gap(d: DistrictDef, line: int) -> float:
	return (d.avenue if posmod(line, d.avenue_every) == 0 else d.street) * 0.5


static func _avenue(a: Vector2, b: Vector2, area: PackedVector2Array, index: int, avenues: Array) -> void:
	for segment in Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([a, b]), area):
		avenues.append([index, segment])


static func _clip(cell: PackedVector2Array, area: PackedVector2Array, near: Array) -> Array[PackedVector2Array]:
	var pieces: Array[PackedVector2Array] = []
	if Array(cell).all(func(p: Vector2) -> bool: return Geometry2D.is_point_in_polygon(p, area)):
		pieces.append(cell)
	else:
		for piece in Geometry2D.intersect_polygons(cell, area):
			if not Geometry2D.is_polygon_clockwise(piece):
				pieces.append(piece)
	var box := _bounds(cell)
	for barrier in near:
		if not (barrier[0] as Rect2).intersects(box):
			continue
		var next: Array[PackedVector2Array] = []
		for piece in pieces:
			for cut in Geometry2D.clip_polygons(piece, barrier[1]):
				if not Geometry2D.is_polygon_clockwise(cut):
					next.append(cut)
		pieces = next
	var kept: Array[PackedVector2Array] = []
	for piece in pieces:
		var clean := _clean(piece)
		if clean.size() >= 3 and _area(clean) >= MIN_BLOCK_AREA \
				and not Geometry2D.triangulate_polygon(clean).is_empty():
			kept.append(clean)
	return kept


## Drops repeated corners that clipping can leave behind.
static func _clean(points: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in points:
		if out.is_empty() or not p.is_equal_approx(out[-1]):
			out.append(p)
	if out.size() > 1 and out[0].is_equal_approx(out[-1]):
		out.remove_at(out.size() - 1)
	return out


static func _bounds(points: PackedVector2Array) -> Rect2:
	var r := Rect2(points[0], Vector2.ZERO)
	for p in points:
		r = r.expand(p)
	return r


static func _area(points: PackedVector2Array) -> float:
	var sum := 0.0
	for k in points.size():
		var a := points[k]
		var b := points[(k + 1) % points.size()]
		sum += a.x * b.y - b.x * a.y
	return absf(sum) * 0.5
