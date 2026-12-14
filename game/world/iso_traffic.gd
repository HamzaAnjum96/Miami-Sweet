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
	[[Vector2(1600, 1740), Vector2(1750, 1770), Vector2(1890, 1832), Vector2(2010, 1862), Vector2(2120, 1890)], 2.2, "yacht"],
	[[Vector2(1740, 1020), Vector2(1760, 1300), Vector2(1742, 1480), Vector2(1790, 1760), Vector2(1690, 1920)], 3.2, "boat"],
	[[Vector2(1890, 2070), Vector2(1900, 2300), Vector2(1850, 2500), Vector2(1740, 2560)], 3.0, "boat"],
	[[Vector2(1150, 1610), Vector2(1270, 1658), Vector2(1392, 1700), Vector2(1526, 1750)], 1.5, "boat"],
	[[Vector2(1830, 900), Vector2(1850, 1160), Vector2(1820, 1360)], 2.0, "yacht"],
	# the south bay: out of Matheson Hammock and Black Point, down past Stiltsville to Elliott Key
	[[Vector2(1250, 2706), Vector2(1450, 2660), Vector2(1700, 2620), Vector2(1830, 2500)], 2.4, "boat"],
	[[Vector2(1190, 3120), Vector2(1400, 3000), Vector2(1600, 2900), Vector2(1680, 3250)], 2.6, "yacht"],
	# the Intracoastal from Haulover Inlet north
	[[Vector2(1980, 270), Vector2(1930, 268), Vector2(1900, 220), Vector2(1890, 150), Vector2(1880, 40)], 1.8, "boat"],
]
## Cruising speeds in map units a second: unhurried, so the city drifts rather than races.
const HIGHWAY_SPEED := 8.0
const MAIN_SPEED := 5.0
const CAUSEWAY_SPEED := 6.0
## Lane centres either side of a road's middle, in map units, and the gap between cars.
const MAIN_LANES := [2.0]
const HIGHWAY_LANES := [1.75, 4.75]
const MAIN_GAP := 70.0
const HIGHWAY_GAP := 46.0
## A boat's wake: white water at this height, just above the sea.
const WAKE := Color(0.93, 0.97, 1.0, 2.0 / 255.0)
## People walk the pavements of main streets this far from the middle, about this far apart.
const PAVEMENT := 5.0
const WALK_GAP := 45.0

var lanes: Array[Dictionary] = []
var boats: Array[Dictionary] = []
var pavements: Array[Dictionary] = []
var sheet: Texture2D
## Sprite name -> [x, y, width, height, anchor x, anchor y] in the sheet.
var sprites: Dictionary
var projection: Transform2D


func _init(city: CityData, manifest: Dictionary, p_projection: Transform2D, p_sheet: Texture2D) -> void:
	projection = p_projection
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
		boats.append({"path": path, "cum": _cumulative(path), "speed": route[1], "kind": route[2],
			"phase": rng.randf(), "box": _bounds(path)})


func _add_road(path: PackedVector2Array, offsets: Array, gap: float, speed: float, rng: RandomNumberGenerator,
		cars: int, vans: int, gate: CausewayDef) -> void:
	if path.size() < 2:
		return
	var cum := _cumulative(path)
	var length: float = cum[-1]
	for offset: float in offsets:
		for dir in [1, -1]:
			var lane_speed := speed * rng.randf_range(0.85, 1.15) * (1.15 if offset > 3.0 else 1.0)
			var count := maxi(1, floori(length / gap))
			var phases: Array[Array] = []
			for k in count:
				var sprite := "van%d" % rng.randi_range(0, vans - 1) if rng.randf() < 0.15 else "car%d" % rng.randi_range(0, cars - 1)
				phases.append([(k + rng.randf_range(0.0, 0.6)) / count * length, sprite])
			lanes.append({"path": path, "cum": cum, "length": length, "offset": offset, "dir": dir,
				"speed": lane_speed, "cars": phases, "box": _bounds(path), "gate": gate})


func _add_pavements(path: PackedVector2Array, rng: RandomNumberGenerator, shirts: int, skins: int) -> void:
	if path.size() < 2:
		return
	var cum := _cumulative(path)
	var length: float = cum[-1]
	for side in [-1.0, 1.0]:
		var people: Array[Array] = []
		for k in maxi(1, floori(length / WALK_GAP)):
			people.append([rng.randf() * length * 2.0, rng.randf_range(0.45, 0.8),
				"walker%d_%d" % [rng.randi_range(0, shirts - 1), rng.randi_range(0, skins - 1)]])
		pavements.append({"path": path, "cum": cum, "length": length, "offset": PAVEMENT * side,
			"people": people, "box": _bounds(path)})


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
		for car: Array in lane.cars:
			var s := fposmod(float(car[0]) + float(lane.speed) * t, length)
			if int(lane.dir) < 0:
				s = length - s
			var at := _at(lane.path, lane.cum, s)
			var d: Vector2 = at[1] * float(lane.dir)
			var p: Vector2 = at[0] + Vector2(-d.y, d.x) * float(lane.offset)
			var view := projection * p
			if near.has_point(view):
				shown.append([p.x + p.y, view, "%s_%s" % [car[1], _heading(d)]])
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
