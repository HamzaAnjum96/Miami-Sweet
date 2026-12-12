class_name CityGenerator
extends RefCounted
## Turns the hand-drawn city into streets, blocks and set dressing.
## Deterministic: the same CityData and seed always give the same city.

const MIN_BLOCK_AREA := 14.0
## Half-widths of the road bands that blocks keep clear of.
const ROAD_HALF := {RoadDef.Kind.HIGHWAY: 5.5, RoadDef.Kind.MAIN: 3.6}
## Roads lined with palms.
const PALM_ROADS := ["Biscayne Blvd", "Ocean Dr", "Brickell Ave", "Collins Ave", "Lincoln Rd"]


## Returns a Dictionary:
##   land:       land polygons with rivers and canals cut out
##   shallows:   [near band, far band], each an array of polygons
##   areas:      [district index, polygon] per district piece (for unlock overlays)
##   blocks:     [district index, shade -1..1, height, polygon], back to front
##   windows:    [position, lit 0..1] on the south faces of tall blocks
##   avenues:    [district index, polyline] for the lit avenues
##   trees:      [position, radius, shade] in parks
##   palms:      [position, turn] along the boulevards
##   containers: [Rect2, colour index] in the port yards
##   boats:      [position, angle, length] moored or at anchor
static func bake(city: CityData, seed_value := 1) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var land := _cut_waterways(city)
	var barriers: Array = []
	for road in city.roads:
		var half: float = ROAD_HALF[road.kind]
		for k in range(1, road.path.size()):
			for shape in Geometry2D.offset_polyline(PackedVector2Array([road.path[k - 1], road.path[k]]), half):
				barriers.append([_bounds(shape), shape])
	for shape in city.parks + city.beaches:
		barriers.append([_bounds(shape), shape])
	if not city.airfield.is_empty():
		barriers.append([_bounds(city.airfield), city.airfield])
	for yard in city.yards:
		barriers.append([yard, _rect_polygon(yard)])
	var areas := district_areas(city, land)
	var blocks: Array = []
	var avenues: Array = []
	for area in areas:
		var d := city.districts[area[0]]
		if d.block.x > 0.0 and d.block.y > 0.0:
			_fill(d, area[0], area[1], barriers, rng, blocks, avenues)
	# Painter's order: blocks further down the screen are drawn later.
	blocks.sort_custom(func(a: Array, b: Array) -> bool: return _bounds(a[3]).end.y < _bounds(b[3]).end.y)
	var hatch: Array = []
	for area: Array in areas:
		if city.districts[area[0]].unlock_level > 1:
			_hatch(area[0], area[1], hatch)
	return {"land": land, "shallows": [_grow(land, 4.0), _grow(land, 10.0)], "surf": _surf(city, land), "areas": areas,
		"blocks": blocks, "windows": _windows(blocks, rng), "avenues": avenues,
		"trees": _trees(city, rng), "palms": _palms(city), "containers": _containers(city, rng),
		"boats": _boats(city, land, rng), "hatch": hatch}


## The pixel map only needs the clipped land for district names and locks.
## Avoid generating the vector buildings, props and individual street blocks.
static func district_areas(city: CityData, land: Array = []) -> Array:
	if land.is_empty():
		land = _cut_waterways(city)
	var areas: Array = []
	for index in city.districts.size():
		for piece in land:
			for polygon in Geometry2D.intersect_polygons(city.districts[index].outline, piece):
				if not Geometry2D.is_polygon_clockwise(polygon):
					areas.append([index, polygon])
	return areas


## Diagonal lines across a district, for the veil over places not open yet.
static func _hatch(index: int, area: PackedVector2Array, out: Array) -> void:
	var box := _bounds(area)
	var step := 9.0
	var t := -box.size.y
	while t < box.size.x:
		var a := box.position + Vector2(t, box.size.y)
		var b := a + Vector2(box.size.y, -box.size.y)
		for segment in Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([a, b]), area):
			out.append([index, segment])
		t += step


static func _cut_waterways(city: CityData) -> Array[PackedVector2Array]:
	var water: Array[PackedVector2Array] = []
	for k in city.waterways.size():
		var width := city.waterway_widths[k] if k < city.waterway_widths.size() else 8.0
		water.append_array(Geometry2D.offset_polyline(city.waterways[k], width * 0.5))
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


## The sea-facing edges of each beach, where the surf breaks.
static func _surf(city: CityData, land: Array[PackedVector2Array]) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for beach in city.beaches:
		var run := PackedVector2Array()
		for k in beach.size():
			var a := beach[k]
			var b := beach[(k + 1) % beach.size()]
			var outside := (a + b) * 0.5 + Vector2((b - a).y, -(b - a).x).normalized() * 1.5
			var wet := not land.any(func(piece: PackedVector2Array) -> bool:
				return Geometry2D.is_point_in_polygon(outside, piece))
			if wet:
				if run.is_empty():
					run.append(a)
				run.append(b)
			elif not run.is_empty():
				out.append(run)
				run = PackedVector2Array()
		if run.size() > 1:
			out.append(run)
	return out


static func _grow(land: Array[PackedVector2Array], by: float) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for piece in land:
		for shape in Geometry2D.offset_polygon(piece, by):
			if not Geometry2D.is_polygon_clockwise(shape):
				out.append(shape)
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


## Lit windows on the south-facing walls of blocks three storeys and up.
static func _windows(blocks: Array, rng: RandomNumberGenerator) -> Array:
	var out: Array = []
	for block: Array in blocks:
		var height: float = block[2]
		if height < 3.0:
			continue
		var poly: PackedVector2Array = block[3]
		for k in poly.size():
			var a := poly[k]
			var b := poly[(k + 1) % poly.size()]
			var edge := b - a
			# Outward normal of a counter-clockwise ring (screen y points down).
			if edge.length() < 3.0 or Vector2(edge.y, -edge.x).normalized().y < 0.35:
				continue
			var floors := floori(height / 2.2)
			var across := floori(edge.length() / 2.6)
			for f in floors:
				for c in across:
					if rng.randf() < 0.36:
						var at := a.lerp(b, (c + 0.5) / across) - Vector2(0, (f + 0.6) * 2.2)
						out.append([at, rng.randf_range(0.45, 1.0)])
	return out


static func _trees(city: CityData, rng: RandomNumberGenerator) -> Array:
	var out: Array = []
	for park in city.parks:
		var box := _bounds(park)
		var count := clampi(roundi(_area(park) / 34.0), 3, 160)
		var tries := count * 4
		while count > 0 and tries > 0:
			tries -= 1
			var p := Vector2(rng.randf_range(box.position.x, box.end.x), rng.randf_range(box.position.y, box.end.y))
			if Geometry2D.is_point_in_polygon(p, park):
				out.append([p, rng.randf_range(1.5, 2.7), rng.randf_range(-1.0, 1.0)])
				count -= 1
	return out


static func _palms(city: CityData) -> Array:
	var out: Array = []
	for road in city.roads:
		if not road.title in PALM_ROADS:
			continue
		var carry := 0.0
		for k in range(1, road.path.size()):
			var a := road.path[k - 1]
			var b := road.path[k]
			var side := (b - a).orthogonal().normalized() * 3.1
			var length := a.distance_to(b)
			var t := carry
			while t < length:
				var p := a.lerp(b, t / length)
				out.append([p + side, t * 0.37])
				out.append([p - side, t * 0.53])
				t += 13.0
			carry = t - length
	return out


static func _containers(city: CityData, rng: RandomNumberGenerator) -> Array:
	var out: Array = []
	for yard in city.yards:
		var y := yard.position.y + 1.5
		while y + 2.6 <= yard.end.y - 1.0:
			var x := yard.position.x + 1.5
			while x + 7.0 <= yard.end.x - 1.0:
				if rng.randf() > 0.16:
					out.append([Rect2(x, y, 7.0, 2.6), rng.randi_range(0, 4)])
				x += 7.8
			y += 3.5
	return out


static func _boats(city: CityData, land: Array[PackedVector2Array], rng: RandomNumberGenerator) -> Array:
	var out: Array = []
	for pier in city.piers:
		var a := pier[0]
		var b := pier[-1]
		var along := (b - a).normalized()
		var side := along.orthogonal() * 3.0
		var t := 3.0
		while t < a.distance_to(b) - 1.0:
			for s in [side, -side]:
				if rng.randf() < 0.72:
					out.append([a + along * t + s, along.angle(), rng.randf_range(3.6, 5.6)])
			t += 4.6
	# A few boats at anchor in the bay.
	var placed := 0
	var tries := 400
	while placed < 26 and tries > 0:
		tries -= 1
		var p := Vector2(rng.randf_range(440, 760), rng.randf_range(380, 1360))
		if land.any(func(piece: PackedVector2Array) -> bool: return Geometry2D.is_point_in_polygon(p, piece)):
			continue
		if city.causeways.any(func(c: CausewayDef) -> bool: return _near_path(p, c.path, 10.0)):
			continue
		out.append([p, rng.randf_range(-PI, PI), rng.randf_range(3.5, 7.0)])
		placed += 1
	return out


static func _near_path(p: Vector2, path: PackedVector2Array, distance: float) -> bool:
	for k in range(1, path.size()):
		if p.distance_to(Geometry2D.get_closest_point_to_segment(p, path[k - 1], path[k])) < distance:
			return true
	return false


## Drops repeated corners that clipping can leave behind.
static func _clean(points: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in points:
		if out.is_empty() or not p.is_equal_approx(out[-1]):
			out.append(p)
	if out.size() > 1 and out[0].is_equal_approx(out[-1]):
		out.remove_at(out.size() - 1)
	return out


static func _rect_polygon(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])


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
