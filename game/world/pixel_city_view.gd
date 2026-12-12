class_name PixelCityView
extends Node2D
## Draws the hand-tiled pixel map: the map image at 1x and up, an overview
## drawn for 1/2x, glinting water, a hatched veil over neighbourhoods not open
## yet with gates on their causeways, and the things that move (boats, the
## lighthouse beam). One map pixel is one city unit.

const MAP := preload("res://assets/map/miami.png")
const OVERVIEW := preload("res://assets/map/miami_overview.png")
const RIPPLES := preload("res://assets/map/miami_ripples.png")
const RIPPLE := preload("res://game/world/water_ripple.gdshader")
const VEIL := Color(0.05, 0.03, 0.1, 0.5)
const HATCH := Color(1.0, 0.95, 0.88, 0.16)
const WHITE := Color("#f4efe8")
const GOLD := Color("#ffd59d")
const CORAL := Color("#ff9f89")
const WATER := Color("#0f3a58")
const TRAFFIC_ROADS := ["I-95", "Biscayne Blvd", "Ocean Dr"]
## Boats under way: a path, a speed in map pixels per second and a length.
const ROUTES := [
	[[Vector2(470, 1140), Vector2(620, 1170), Vector2(760, 1232), Vector2(880, 1262), Vector2(990, 1290)], 7.0, 9],
	[[Vector2(610, 420), Vector2(630, 700), Vector2(612, 880), Vector2(660, 1160), Vector2(560, 1320)], 10.0, 5],
	[[Vector2(760, 1470), Vector2(770, 1700), Vector2(720, 1900), Vector2(610, 1960)], 9.0, 5],
	[[Vector2(20, 1010), Vector2(140, 1058), Vector2(262, 1100), Vector2(396, 1150)], 4.0, 4],
]

@export var city: CityData
@export var level := 1:
	set(value):
		level = value
		if is_instance_valid(_veil):
			_veil.queue_redraw()
var has_car := false:
	set(value):
		if value != has_car:
			has_car = value
			if is_instance_valid(_veil):
				_veil.queue_redraw()
var local_hour := 12:
	set(value):
		if value != local_hour:
			local_hour = value
			_apply_light()
## Stills the water and the boats (Settings > Reduce motion).
var reduce_motion := false:
	set(value):
		reduce_motion = value
		set_process(not value)
		if is_instance_valid(_full):
			(_full.material as ShaderMaterial).set_shader_parameter("strength", 0.0 if value else 1.0)
			_life.queue_redraw()

## The city's neighbourhood outlines on land, for the veil and area names.
var areas: Array
var _full: Sprite2D
var _overview: Sprite2D
var _veil: Layer
var _life: Layer
var _hatch: ImageTexture
var _time := 0.0
var _traffic: Array[Dictionary] = []

static var _districts: Dictionary = {}


## A canvas that hands its drawing to a callable.
class Layer extends Node2D:
	var paint: Callable

	func _draw() -> void:
		paint.call(self)


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not _districts.has(city):
		_districts[city] = CityGenerator.district_areas(city)
	areas = _districts[city]
	for road in city.roads:
		if road.title in TRAFFIC_ROADS and road.path.size() > 1:
			var length := 0.0
			for k in range(1, road.path.size()):
				length += road.path[k - 1].distance_to(road.path[k])
			_traffic.append({"path": Array(road.path), "length": length})
	var sea := Layer.new()
	sea.paint = func(ci: CanvasItem) -> void: ci.draw_rect(Rect2(-400, -400, city.size.x + 800, city.size.y + 800), WATER)
	add_child(sea)
	_overview = Sprite2D.new()
	_overview.texture = OVERVIEW
	_overview.centered = false
	_overview.scale = Vector2(2, 2)
	add_child(_overview)
	_full = Sprite2D.new()
	_full.texture = MAP
	_full.centered = false
	var mat := ShaderMaterial.new()
	mat.shader = RIPPLE
	mat.set_shader_parameter("ripples", RIPPLES)
	mat.set_shader_parameter("strength", 0.0 if reduce_motion else 1.0)
	_full.material = mat
	add_child(_full)
	_apply_light()
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	for k in 4:
		img.set_pixel(k, 3 - k, Color.WHITE)
	_hatch = ImageTexture.create_from_image(img)
	_veil = Layer.new()
	_veil.paint = _paint_veil
	_veil.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	add_child(_veil)
	_life = Layer.new()
	_life.paint = _paint_life
	add_child(_life)
	show_zoom(1.0)


func _apply_light() -> void:
	if not is_instance_valid(_full):
		return
	var tint := Color.WHITE
	if local_hour < 6 or local_hour >= 21:
		tint = Color("#b9c1e2")
	elif local_hour < 8 or local_hour >= 18:
		tint = Color("#f4ddc4")
	(_full.material as ShaderMaterial).set_shader_parameter("light", Vector3(tint.r, tint.g, tint.b))
	_overview.self_modulate = tint


## Picks the art drawn for this zoom: the overview below 1x.
func show_zoom(zoom: float) -> void:
	var far := zoom < 1.0
	_overview.visible = far
	_full.visible = not far
	_life.queue_redraw()


func is_open(district_index: int) -> bool:
	return city.districts[district_index].unlock_level <= level


func _process(delta: float) -> void:
	if reduce_motion:
		return
	_time += delta
	_life.queue_redraw()


func _paint_veil(ci: CanvasItem) -> void:
	for area: Array in areas:
		if is_open(area[0]):
			continue
		var poly: PackedVector2Array = area[1]
		ci.draw_colored_polygon(poly, VEIL)
		var uvs := PackedVector2Array()
		for p in poly:
			uvs.append(p / 4.0)
		ci.draw_colored_polygon(poly, HATCH, uvs, _hatch)
	for bridge in city.causeways:
		if not bridge.is_open(level, has_car) and bridge.path.size() > 1:
			_gate(ci, bridge.path[0], bridge.path[1])


## A striped barrier across the near end of a closed causeway.
func _gate(ci: CanvasItem, a: Vector2, toward: Vector2) -> void:
	var along := (toward - a).normalized()
	var across := along.orthogonal()
	var at := (a + along * 4.0).round()
	for k in range(-4, 5):
		var p := (at + across * k).round()
		ci.draw_rect(Rect2(p, Vector2.ONE), CORAL if posmod(k, 2) == 0 else WHITE)


func _paint_life(ci: CanvasItem) -> void:
	for index in ROUTES.size():
		var route: Array = ROUTES[index]
		var path: Array = route[0]
		var length := 0.0
		for k in range(1, path.size()):
			length += (path[k] as Vector2).distance_to(path[k - 1])
		var travelled := fmod(_time * float(route[1]) + length * 0.37 * index, length * 2.0)
		var forward := travelled <= length
		var s := travelled if forward else length * 2.0 - travelled
		var at := _along(path, s).round()
		var ahead := _along(path, clampf(s + (2.0 if forward else -2.0), 0.0, length))
		var dir := (ahead - at)
		var horizontal := absf(dir.x) >= absf(dir.y)
		var size: int = route[2]
		var hull := Vector2(size, 2) if horizontal else Vector2(2, size)
		var back := Vector2(-signf(dir.x), 0) if horizontal else Vector2(0, -signf(dir.y))
		for k in range(1, 4):
			var wake := at + back * (size * 0.5 + k * 2.0)
			ci.draw_rect(Rect2(wake.round(), Vector2.ONE), Color(WHITE, 0.6 - k * 0.15))
		ci.draw_rect(Rect2(at - hull * 0.5 + Vector2(1, 1), hull), Color(0, 0, 0, 0.35))
		ci.draw_rect(Rect2((at - hull * 0.5).round(), hull), WHITE)
	if not _overview.visible:
		_paint_traffic(ci)
	if reduce_motion:
		return
	for light in city.lighthouses:
		var turn := _time * 0.9
		var beam := PackedVector2Array([light + Vector2(0, -9), light + Vector2(0, -9) + Vector2.from_angle(turn - 0.12) * 40.0,
			light + Vector2(0, -9) + Vector2.from_angle(turn + 0.12) * 40.0])
		ci.draw_colored_polygon(beam, Color(GOLD, 0.16))


func _paint_traffic(ci: CanvasItem) -> void:
	for k in _traffic.size():
		var route := _traffic[k]
		var distance := fposmod(_time * (22.0 + k * 4.0) + 80.0 * (k + 1), float(route.length))
		var at := _along(route.path, distance)
		var ahead := _along(route.path, minf(distance + 3.0, route.length))
		var vertical := absf(ahead.y - at.y) > absf(ahead.x - at.x)
		var body := Vector2(2, 4) if vertical else Vector2(4, 2)
		ci.draw_rect(Rect2((at - body * 0.5 + (ahead - at).normalized().orthogonal() * 2.0).round(), body),
			GOLD if k % 2 == 0 else CORAL)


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
