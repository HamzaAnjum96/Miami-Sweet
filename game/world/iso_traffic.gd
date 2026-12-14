class_name IsoTraffic
extends RefCounted
## Cars on the city's named roads and causeways, people on the pavements of
## its main streets and boats on the water, placed by the clock so nothing
## needs saving. Each lane keeps to the right of its road at a steady speed, so
## cars on a lane never meet; people and boats go out and back. Draws them,
## back to front, from the baked sprite sheet (assets/iso/movers.png), whose
## alpha says which face each pixel is on and how high it stands, for the map
## shader to hide and light them.

## Boats under way: a path in map units, a speed in map units a second and the boat.
const ROUTES := [
	[[Vector2(1420, 1610), Vector2(1570, 1640), Vector2(1710, 1702), Vector2(1830, 1732), Vector2(1940, 1760)], 2.2, "yacht"],
	[[Vector2(1560, 890), Vector2(1580, 1170), Vector2(1562, 1350), Vector2(1610, 1630), Vector2(1510, 1790)], 3.2, "boat"],
	[[Vector2(1710, 1940), Vector2(1720, 2170), Vector2(1670, 2370), Vector2(1560, 2430)], 3.0, "boat"],
	[[Vector2(970, 1480), Vector2(1090, 1528), Vector2(1212, 1570), Vector2(1346, 1620)], 1.5, "boat"],
	[[Vector2(1650, 770), Vector2(1670, 1030), Vector2(1640, 1230)], 2.0, "yacht"],
	# the south bay: out of Matheson Hammock and Black Point, down past Stiltsville to Elliott Key
	[[Vector2(1070, 2576), Vector2(1270, 2530), Vector2(1520, 2490), Vector2(1650, 2370)], 2.4, "boat"],
	[[Vector2(1010, 2990), Vector2(1220, 2870), Vector2(1420, 2770), Vector2(1500, 3120)], 2.6, "yacht"],
	# the Intracoastal from Haulover Inlet north
	[[Vector2(1800, 140), Vector2(1750, 138), Vector2(1720, 90), Vector2(1710, 20), Vector2(1700, -90)], 1.8, "boat"],
]
## Sizes below are in view pixels at 1x, the baked picture's own scale, so traffic keeps to its
## lanes and pace whatever the map's scale; they become map units when the lanes are laid out.
## Cruising speeds a second: unhurried, so the city drifts rather than races.
const HIGHWAY_SPEED := 16.0
const MAIN_SPEED := 10.0
const CAUSEWAY_SPEED := 12.0
## Lane centres either side of a road's middle, and the gap between cars.
const MAIN_LANES := [4.0]
const HIGHWAY_LANES := [3.5, 9.5]
const MAIN_GAP := 140.0
const HIGHWAY_GAP := 92.0
## A boat's wake: white water at this height, just above the sea.
const WAKE := Color(0.93, 0.97, 1.0, 2.0 / 255.0)
## People walk the pavements of main streets this far from the middle, about this far apart,
## each up and down a stretch of about this length.
const PAVEMENT := 10.0
const WALK_GAP := 90.0
const WALK_STRETCH := 360.0
## Lanes are culled a stretch at a time, about this long, so a long road costs only what's on screen.
const STRETCH := 300.0

var lanes: Array[Dictionary] = []
var boats: Array[Dictionary] = []
var pavements: Array[Dictionary] = []
var sheet: Texture2D
## Sprite name -> [x, y, width, height, anchor x, anchor y] in the sheet.
var sprites: Dictionary
var projection: Transform2D
## View pixels at 1x per map unit, to turn the sizes above into map units.
var _px := 2.0


func _init(city: CityData, manifest: Dictionary, p_projection: Transform2D, p_sheet: Texture2D) -> void:
	projection = p_projection
	_px = p_projection.x.x
	sheet = p_sheet
	var movers: Dictionary = manifest.movers
	sprites = movers.sprites
	var rng := RandomNumberGenerator.new()
	rng.seed = 79
	var cars := int(movers.cars)
	var vans := int(movers.vans)
	for road in city.roads:
		var highway := road.kind == RoadDef.Kind.HIGHWAY
		_add_road(road.path, HIGHWAY_LANES if highway else MAIN_LANES, HIGHWAY_GAP if highway else MAIN_GAP,
			(HIGHWAY_SPEED if highway else MAIN_SPEED), rng, cars, vans, null)
		if not highway:
			_add_pavements(road.path, rng, int(movers.shirts), int(movers.skins))
	for bridge in city.causeways:
		if bridge.path.size() > 1 and bridge.title != "Tide Pier":
			_add_road(bridge.path, MAIN_LANES, MAIN_GAP, CAUSEWAY_SPEED, rng, cars, vans, bridge)
	for route: Array in ROUTES:
		var path := PackedVector2Array(route[0])
		boats.append({"path": path, "cum": _cumulative(path), "speed": float(route[1]) * 2.0 / _px, "kind": route[2],
			"phase": rng.randf(), "box": _bounds(path)})


func _add_road(path: PackedVector2Array, offsets: Array, gap: float, speed: float, rng: RandomNumberGenerator,
		cars: int, vans: int, gate: CausewayDef) -> void:
	if path.size() < 2:
		return
	var cum := _cumulative(path)
	var length: float = cum[-1]
	var segs := _stretches(path, cum)
	gap /= _px
	for offset: float in offsets:
		for dir in [1, -1]:
			var lane_speed := speed / _px * rng.randf_range(0.85, 1.15) * (1.15 if offset > 6.0 else 1.0)
			var count := maxi(1, floori(length / gap))
			var cars_at: Array[Array] = []
			for k in count:
				var sprite := "van%d" % rng.randi_range(0, vans - 1) if rng.randf() < 0.15 else "car%d" % rng.randi_range(0, cars - 1)
				cars_at.append([(k + rng.randf_range(0.0, 0.6)) / count * length, sprite])
			cars_at.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
			var phases := PackedFloat32Array()
			var names: Array[String] = []
			for c in cars_at:
				phases.append(c[0])
				names.append(c[1])
			lanes.append({"path": path, "cum": cum, "length": length, "offset": offset / _px, "dir": dir,
				"speed": lane_speed, "phases": phases, "names": names, "segs": segs, "box": _bounds(path), "gate": gate})


## A road cut into stretches for culling: [from, to, view rect] along it.
func _stretches(path: PackedVector2Array, cum: PackedFloat32Array) -> Array:
	var out: Array = []
	var length: float = cum[-1]
	var step := STRETCH / _px
	var s0 := 0.0
	while s0 < length:
		var s1 := minf(length, s0 + step)
		var r := Rect2(projection * _at(path, cum, s0)[0], Vector2.ZERO)
		for k in range(1, path.size()):
			if cum[k] > s0 and cum[k] < s1:
				r = r.expand(projection * path[k])
		r = r.expand(projection * _at(path, cum, s1)[0])
		out.append([s0, s1, r.grow(16.0)])
		s0 = s1
	return out


## People walk up and down stretches of the pavement, each stretch culled on its own.
func _add_pavements(path: PackedVector2Array, rng: RandomNumberGenerator, shirts: int, skins: int) -> void:
	if path.size() < 2:
		return
	var cum := _cumulative(path)
	var whole: float = cum[-1]
	var step := WALK_STRETCH / _px
	var s0 := 0.0
	while s0 < whole - 1.0:
		var s1 := minf(whole, s0 + step)
		var piece := PackedVector2Array([_at(path, cum, s0)[0]])
		for k in range(1, path.size()):
			if cum[k] > s0 and cum[k] < s1:
				piece.append(path[k])
		piece.append(_at(path, cum, s1)[0])
		var pc := _cumulative(piece)
		var length: float = pc[-1]
		for side in [-1.0, 1.0]:
			var people: Array[Array] = []
			for k in maxi(1, floori(length / (WALK_GAP / _px))):
				people.append([rng.randf() * length * 2.0, rng.randf_range(0.9, 1.6) / _px,
					"walker%d_%d" % [rng.randi_range(0, shirts - 1), rng.randi_range(0, skins - 1)]])
			pavements.append({"path": piece, "cum": pc, "length": length, "offset": PAVEMENT / _px * side,
				"people": people, "box": _bounds(piece)})
		s0 = s1


## Draws everything that moves within a rect of view pixels at a time in
## seconds. Causeways the player can't use yet have no traffic past the gate.
func draw(ci: CanvasItem, rect: Rect2, t: float, level := 99, has_car := true) -> void:
	var shown: Array[Array] = []
	var near := rect.grow(24.0)
	for lane in lanes:
		if not near.intersects(lane.box):
			continue
		var gate: CausewayDef = lane.gate
		if gate != null and not gate.is_open(level, has_car):
			continue
		var length: float = lane.length
		var moved := float(lane.speed) * t
		var forward := int(lane.dir) > 0
		var phases: PackedFloat32Array = lane.phases
		for seg: Array in lane.segs:
			if not near.intersects(seg[2]):
				continue
			# The cars on this stretch now: those whose starting point, moved on by now, falls in it.
			var u0: float = seg[0] if forward else length - float(seg[1])
			var a := fposmod(u0 - moved, length)
			var span: float = float(seg[1]) - float(seg[0])
			for part in [[a, minf(a + span, length)], [0.0, maxf(0.0, a + span - length)]]:
				var i := phases.bsearch(part[0])
				while i < phases.size() and phases[i] < part[1]:
					var u := fposmod(phases[i] + moved, length)
					var s := u if forward else length - u
					var at := _at(lane.path, lane.cum, s)
					var d: Vector2 = at[1] * float(lane.dir)
					var p: Vector2 = at[0] + Vector2(-d.y, d.x) * float(lane.offset)
					var view := projection * p
					if near.has_point(view):
						shown.append([p.x + p.y, view, "%s_%s" % [lane.names[i], _heading(d)]])
					i += 1
	for walk in pavements:
		if not near.intersects(walk.box):
			continue
		var length: float = walk.length
		for person: Array in walk.people:
			var travelled := fposmod(float(person[0]) + float(person[1]) * t, length * 2.0)
			var s := travelled if travelled <= length else length * 2.0 - travelled
			var at := _at(walk.path, walk.cum, s)
			var d: Vector2 = at[1]
			var p: Vector2 = at[0] + Vector2(-d.y, d.x) * float(walk.offset)
			var view := projection * p
			if near.has_point(view):
				shown.append([p.x + p.y, view, "%s_%d" % [person[2], int(t * 2.5 + float(person[0])) & 1]])
	var wakes: Array[Vector2] = []
	for boat in boats:
		if not near.intersects(boat.box):
			continue
		var length: float = boat.cum[-1]
		var travelled := fposmod(float(boat.phase) * length * 2.0 + float(boat.speed) * t, length * 2.0)
		var forward := travelled <= length
		var s := travelled if forward else length * 2.0 - travelled
		var at := _at(boat.path, boat.cum, s)
		var d: Vector2 = at[1] if forward else -at[1]
		var p: Vector2 = at[0]
		var view := projection * p
		if near.has_point(view):
			shown.append([p.x + p.y, view, "%s_%s" % [boat.kind, _heading(d)]])
			for k in range(1, 5):
				wakes.append(projection * (p - d * (6.0 + k * 2.5)) + Vector2(k % 2, 0))
	for w in wakes:
		ci.draw_rect(Rect2(w.round(), Vector2(2, 1)), WAKE)
	shown.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for item in shown:
		var src: Array = sprites.get(item[2], [])
		if src.is_empty():
			continue
		var at_view: Vector2 = item[1]
		var size := Vector2(src[2], src[3])
		ci.draw_texture_rect_region(sheet, Rect2((at_view - Vector2(src[4], src[5])).round(), size),
			Rect2(Vector2(src[0], src[1]), size))


## The heading of a direction on the map, as the sprite sheet names it.
static func _heading(d: Vector2) -> String:
	if absf(d.x) >= absf(d.y):
		return "E" if d.x >= 0.0 else "W"
	return "S" if d.y >= 0.0 else "N"


## The point a distance along a path, and the path's direction there.
static func _at(path: PackedVector2Array, cum: PackedFloat32Array, s: float) -> Array:
	var lo := 1
	var hi := path.size() - 1
	while lo < hi:
		var mid := (lo + hi) >> 1
		if cum[mid] < s:
			lo = mid + 1
		else:
			hi = mid
	var a := path[lo - 1]
	var b := path[lo]
	var span := maxf(cum[lo] - cum[lo - 1], 0.001)
	return [a.lerp(b, clampf((s - cum[lo - 1]) / span, 0.0, 1.0)), (b - a).normalized()]


static func _cumulative(path: PackedVector2Array) -> PackedFloat32Array:
	var cum := PackedFloat32Array([0.0])
	for k in range(1, path.size()):
		cum.append(cum[-1] + path[k - 1].distance_to(path[k]))
	return cum


func _bounds(path: PackedVector2Array) -> Rect2:
	var r := Rect2(projection * path[0], Vector2.ZERO)
	for p in path:
		r = r.expand(projection * p)
	return r.grow(16.0)
