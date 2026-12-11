class_name CityMapView
extends Node2D
## Draws the city from data in layers: water with its shallows, a shimmer on
## the water, then land, parks, blocks with a fake-3D lift, roads, the port,
## marinas and causeways, and on top the things that move (boats, the
## lighthouse beam). Districts above the player's level are veiled and their
## causeways closed. Names are drawn separately by MapLabels, at a constant
## size on screen.
## Everything is vector, so it stays sharp at any zoom.

const BAY := Color("#0e4756")
const OCEAN := Color("#0a3341")
const SHALLOW_NEAR := Color(0.27, 0.66, 0.66, 0.42)
const SHALLOW_FAR := Color(0.18, 0.5, 0.55, 0.30)
const GROUND := Color("#1d1731")
const SHORE := Color(0.52, 0.9, 0.8, 0.30)
const SHADOW := Color(0.02, 0.01, 0.05, 0.5)
const PARK := Color("#24493f")
const TREE := Color("#367a5b")
const PALM := Color("#4f9a6c")
const AIRFIELD := Color("#262338")
const RUNWAY := Color("#3b3a55")
const SAND := Color("#e3bb8a")
const SURF := Color(1.0, 0.97, 0.92, 0.55)
const DECK := Color("#2e2545")
const LAMP := Color("#ffd59d")
const WINDOW := Color("#ffd59d")
const AVENUE := Color(1.0, 0.62, 0.54, 0.26)
const ROAD_CASING := Color("#110d1d")
const ROAD_FILL := Color("#3a2f51")
const HIGHWAY_FILL := Color("#2d2543")
const HIGHWAY_CORE := Color(1.0, 0.62, 0.54, 0.8)
const HIGHWAY_GLOW := Color(0.98, 0.49, 0.64, 0.15)
const LOCKED_VEIL := Color(0.08, 0.07, 0.14, 0.48)
const HATCH := Color(1.0, 0.96, 0.92, 0.07)
const PAPER := Color("#fff5e9")
const MUTED := Color("#c6bbd1")
const BOAT := Color("#f4eee6")
const CONTAINERS := [Color("#c9705f"), Color("#4f9f8b"), Color("#c8a06b"), Color("#7d64b8"), Color("#4b84a8")]
const SHIMMER := preload("res://game/world/water_shimmer.gdshader")
## Boats under way: a path and a speed in city units per second.
const ROUTES := [
	[[Vector2(470, 1140), Vector2(620, 1170), Vector2(760, 1232), Vector2(880, 1262), Vector2(1020, 1290)], 7.0, 13.0],
	[[Vector2(610, 420), Vector2(630, 700), Vector2(612, 880), Vector2(660, 1160), Vector2(560, 1320)], 10.0, 5.5],
	[[Vector2(760, 1470), Vector2(770, 1700), Vector2(720, 1900), Vector2(610, 1960)], 9.0, 5.0],
	[[Vector2(20, 1010), Vector2(140, 1058), Vector2(262, 1100), Vector2(396, 1150)], 4.0, 3.2],
]

@export var city: CityData
@export var level := 1:
	set(value):
		level = value
		if is_instance_valid(_ground):
			_ground.queue_redraw()
## Freezes the water shimmer and the boats (Settings > Reduce motion).
var reduce_motion := false:
	set(value):
		reduce_motion = value
		if is_instance_valid(_shimmer):
			(_shimmer.material as ShaderMaterial).set_shader_parameter("strength", 0.0 if value else 1.0)

var baked: Dictionary
var _water: Layer
var _shimmer: ColorRect
var _ground: Layer
var _life: Layer
var _time := 0.0

## One bake per city for the whole run.
static var _bakes: Dictionary = {}


## A canvas that hands its drawing to a callable, so one script can paint
## several stacked layers.
class Layer extends Node2D:
	var paint: Callable

	func _draw() -> void:
		paint.call(self)


func _ready() -> void:
	if baked.is_empty():
		if not _bakes.has(city):
			_bakes[city] = CityGenerator.bake(city)
		baked = _bakes[city]
	_water = _layer(_paint_water)
	_shimmer = ColorRect.new()
	_shimmer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shimmer.position = Vector2(-600, -600)
	_shimmer.size = city.size + Vector2(1200, 1200)
	var mat := ShaderMaterial.new()
	mat.shader = SHIMMER
	mat.set_shader_parameter("strength", 0.0 if reduce_motion else 1.0)
	_shimmer.material = mat
	add_child(_shimmer)
	_ground = _layer(_paint_ground)
	_life = _layer(_paint_life)


func _layer(paint: Callable) -> Layer:
	var l := Layer.new()
	l.paint = paint
	add_child(l)
	return l


func _process(delta: float) -> void:
	if reduce_motion:
		return
	_time += delta
	_life.queue_redraw()


func is_open(district_index: int) -> bool:
	return city.districts[district_index].unlock_level <= level


func _paint_water(ci: CanvasItem) -> void:
	ci.draw_rect(Rect2(-Vector2(600, 600), city.size + Vector2(1200, 1200)), BAY)
	if not city.ocean.is_empty():
		ci.draw_colored_polygon(city.ocean, OCEAN)
	for shape: PackedVector2Array in baked.shallows[1]:
		ci.draw_colored_polygon(shape, SHALLOW_FAR)
	for shape: PackedVector2Array in baked.shallows[0]:
		ci.draw_colored_polygon(shape, SHALLOW_NEAR)


func _paint_ground(ci: CanvasItem) -> void:
	for piece: PackedVector2Array in baked.land:
		ci.draw_colored_polygon(piece, GROUND)
		var shore := piece.duplicate()
		shore.append(piece[0])
		ci.draw_polyline(shore, SHORE, 1.6, true)
	for beach in city.beaches:
		ci.draw_colored_polygon(beach, SAND)
	for surf: PackedVector2Array in baked.get("surf", []):
		ci.draw_polyline(surf, SURF, 1.2, true)
	for park in city.parks:
		ci.draw_colored_polygon(park, PARK)
	if not city.airfield.is_empty():
		ci.draw_colored_polygon(city.airfield, AIRFIELD)
		for runway in city.runways:
			ci.draw_polyline(runway, RUNWAY, 7.0, true)
			ci.draw_dashed_line(runway[0], runway[-1], Color(PAPER, 0.4), 0.8, 5.0)
	_paint_roads(ci)
	_paint_blocks(ci)
	_paint_port(ci)
	for tree: Array in baked.trees:
		ci.draw_circle(tree[0] + Vector2(0.6, 0.5), tree[1], SHADOW, true, -1.0, true)
		ci.draw_circle(tree[0], tree[1], TREE.lightened(0.12 * tree[2]) if tree[2] > 0 else TREE.darkened(-0.18 * tree[2]), true, -1.0, true)
	for palm: Array in baked.palms:
		_palm(ci, palm[0], palm[1])
	for pier in city.piers:
		ci.draw_polyline(pier, Color(MUTED, 0.75), 1.5, true)
	for boat: Array in baked.boats:
		_boat(ci, boat[0], boat[1], boat[2], BOAT)
	for area: Array in baked.areas:
		if not is_open(area[0]):
			ci.draw_colored_polygon(area[1], LOCKED_VEIL)
	for line: Array in baked.get("hatch", []):
		if not is_open(line[0]):
			ci.draw_polyline(line[1], HATCH, 1.0, true)
	for bridge in city.causeways:
		_paint_causeway(ci, bridge)
	for light in city.lighthouses:
		ci.draw_circle(light, 9.0, Color(LAMP, 0.10), true, -1.0, true)
		ci.draw_circle(light, 5.0, Color(LAMP, 0.22), true, -1.0, true)
		ci.draw_circle(light, 1.8, PAPER, true, -1.0, true)


func _paint_roads(ci: CanvasItem) -> void:
	for avenue: Array in baked.avenues:
		if is_open(avenue[0]):
			ci.draw_polyline(avenue[1], AVENUE, 1.4, true)
	for road in city.roads:
		if road.kind == RoadDef.Kind.HIGHWAY:
			ci.draw_polyline(road.path, HIGHWAY_GLOW, 17.0, true)
	for road in city.roads:
		if road.kind == RoadDef.Kind.MAIN:
			ci.draw_polyline(road.path, ROAD_CASING, 6.2, true)
		else:
			ci.draw_polyline(road.path, ROAD_CASING, 11.0, true)
	for road in city.roads:
		if road.kind == RoadDef.Kind.MAIN:
			ci.draw_polyline(road.path, ROAD_FILL, 4.4, true)
		else:
			ci.draw_polyline(road.path, HIGHWAY_FILL, 9.0, true)
			ci.draw_polyline(road.path, HIGHWAY_CORE, 1.3, true)


## Blocks rise towards the viewer: a soft shadow to the south-east, the
## walls, then the roof, back to front so nearer blocks overlap.
func _paint_blocks(ci: CanvasItem) -> void:
	for block: Array in baked.blocks:
		var h: float = block[2]
		ci.draw_colored_polygon(Transform2D(0.0, Vector2(0.5, 0.3) * h) * (block[3] as PackedVector2Array), SHADOW)
	var windows: Array = baked.windows
	for block: Array in baked.blocks:
		var d := city.districts[block[0]]
		var shade: float = block[1]
		var roof_tint := d.tint.lightened(0.09 * shade) if shade > 0.0 else d.tint.darkened(-0.09 * shade)
		if not is_open(block[0]):
			roof_tint = roof_tint.darkened(0.25)
		var poly: PackedVector2Array = block[3]
		var lift := Vector2(0, -float(block[2]) * 0.8)
		var roof := Transform2D(0.0, lift) * poly
		var walls := Geometry2D.convex_hull(poly + roof)
		if walls.size() >= 3:
			ci.draw_colored_polygon(walls, roof_tint.darkened(0.42))
		ci.draw_colored_polygon(roof, roof_tint)
	# Windows go on after all walls; they were baked in the same back-to-front order.
	for w: Array in windows:
		ci.draw_rect(Rect2(w[0] - Vector2(0.55, 0.45), Vector2(1.1, 0.9)), Color(WINDOW, 0.85 * float(w[1])))


func _paint_port(ci: CanvasItem) -> void:
	for yard in city.yards:
		ci.draw_rect(yard, Color("#2a2540"))
		# Ship-to-shore cranes on the quay, booms out over the channel.
		var x := yard.position.x + 20.0
		while x < yard.end.x - 8.0:
			var quay := Vector2(x, yard.end.y)
			ci.draw_rect(Rect2(quay + Vector2(-3.5, -5.5), Vector2(7, 4)), Color("#7a3f4a"))
			ci.draw_line(quay + Vector2(0, -4), quay + Vector2(0, 11), Color(HIGHWAY_CORE, 0.85), 1.3, true)
			x += 46.0
	for box: Array in baked.containers:
		var r: Rect2 = box[0]
		ci.draw_rect(Rect2(r.position + Vector2(0.4, 0.4), r.size), SHADOW)
		ci.draw_rect(r, CONTAINERS[box[1]])


func _paint_causeway(ci: CanvasItem, bridge: CausewayDef) -> void:
	var open := bridge.unlock_level <= level
	ci.draw_polyline(bridge.path, Color(0, 0, 0, 0.35), 8.0, true)
	ci.draw_polyline(bridge.path, DECK if open else GROUND, 5.2, true)
	ci.draw_polyline(bridge.path, Color(PAPER, 0.10 if open else 0.05), 0.6, true)
	if open:
		var total := 0.0
		for k in range(1, bridge.path.size()):
			var a := bridge.path[k - 1]
			var b := bridge.path[k]
			var length := a.distance_to(b)
			var side := (b - a).orthogonal().normalized() * 2.3
			var t := fmod(12.0 - fmod(total, 12.0), 12.0)
			var flip := 1.0
			while t < length:
				var at := a.lerp(b, t / length) + side * flip
				ci.draw_circle(at, 2.2, Color(LAMP, 0.16), true, -1.0, true)
				ci.draw_circle(at, 0.9, LAMP, true, -1.0, true)
				t += 12.0
				flip = -flip
			total += length
	else:
		# A gate across the near end; the far end stays dark until it opens.
		var a := bridge.path[0]
		var across := (bridge.path[1] - a).orthogonal().normalized() * 4.2
		var gate := a + (bridge.path[1] - a).normalized() * 3.0
		ci.draw_line(gate - across, gate + across, PAPER, 1.6, true)
		ci.draw_line(gate - across * 0.35, gate + across * 0.35, HIGHWAY_CORE, 1.7, true)


## Boats under way and the lighthouse beam. Redrawn every frame.
func _paint_life(ci: CanvasItem) -> void:
	for route: Array in ROUTES:
		var path: Array = route[0]
		var length := 0.0
		for k in range(1, path.size()):
			length += (path[k] as Vector2).distance_to(path[k - 1])
		var travelled := fmod(_time * float(route[1]) + length * 0.37 * ROUTES.find(route), length * 2.0)
		var forward := travelled <= length
		var at := _along(path, travelled if forward else length * 2.0 - travelled)
		var ahead := _along(path, minf(length, (travelled if forward else length * 2.0 - travelled) + (1.0 if forward else -1.0)))
		var heading := (ahead - at).angle() if not ahead.is_equal_approx(at) else 0.0
		var size: float = route[2]
		var back := Vector2.from_angle(heading + PI)
		for k in 3:
			var spread := Vector2.from_angle(heading + PI + 0.35) * (size * 0.7 + k * 3.0)
			var spread2 := Vector2.from_angle(heading + PI - 0.35) * (size * 0.7 + k * 3.0)
			var alpha := 0.28 - k * 0.08
			ci.draw_line(at + back * size * 0.4, at + spread, Color(PAPER, alpha), 0.8, true)
			ci.draw_line(at + back * size * 0.4, at + spread2, Color(PAPER, alpha), 0.8, true)
		_boat(ci, at, heading, size, BOAT if size < 10.0 else PAPER)
	for light in city.lighthouses:
		var turn := _time * 0.9
		var beam := PackedVector2Array([light, light + Vector2.from_angle(turn - 0.12) * 46.0,
			light + Vector2.from_angle(turn + 0.12) * 46.0])
		ci.draw_colored_polygon(beam, Color(LAMP, 0.12))


func _along(path: Array, distance: float) -> Vector2:
	var left := distance
	for k in range(1, path.size()):
		var a: Vector2 = path[k - 1]
		var b: Vector2 = path[k]
		var step := a.distance_to(b)
		if left <= step:
			return a.lerp(b, left / maxf(step, 0.001))
		left -= step
	return path[-1]


static func _boat(ci: CanvasItem, at: Vector2, angle: float, length: float, color: Color) -> void:
	var h := length * 0.2
	var half := length * 0.5
	var hull := PackedVector2Array([Vector2(-half, -h), Vector2(half - h * 1.6, -h), Vector2(half, 0),
		Vector2(half - h * 1.6, h), Vector2(-half, h)])
	var xf := Transform2D(angle, at)
	ci.draw_colored_polygon(Transform2D(angle, at + Vector2(0.5, 0.5)) * hull, SHADOW)
	ci.draw_colored_polygon(xf * hull, color)
	ci.draw_colored_polygon(xf * PackedVector2Array([Vector2(-half * 0.55, -h * 0.55), Vector2(half * 0.1, -h * 0.55),
		Vector2(half * 0.1, h * 0.55), Vector2(-half * 0.55, h * 0.55)]), Color("#9fb4c4"))


static func _palm(ci: CanvasItem, at: Vector2, turn: float) -> void:
	ci.draw_circle(at + Vector2(0.7, 0.6), 1.6, SHADOW, true, -1.0, true)
	for k in 5:
		var tip := at + Vector2.from_angle(turn + k * TAU / 5.0) * 2.4
		ci.draw_line(at, tip, PALM, 0.8, true)
	ci.draw_circle(at, 0.7, PALM.darkened(0.3), true, -1.0, true)
