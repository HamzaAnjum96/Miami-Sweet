class_name IsoCityView
extends Node2D
## Draws the isometric city in view pixels (the baked picture at 1x), as a
## child of the MapCamera, at any zoom. From about 1/2x in, 256 px chunks
## record what each pixel is (colour, lights, sun, height) and a shader lights
## them by the clock, so the city flickers, glints and drifts under clouds.
## Further out, pictures at a half size that the baker lit at four times of day
## are blended instead, and between the two the chunks fade out, so zooming
## never pops. A picture of the whole map at 1/32 is always loaded underneath,
## so there is never a hole while the sharper ones load. Chunks load in the background as the camera moves, the least
## recently seen are let go over a budget, and open water with no chunk is
## drawn by the same shaders from tiny made-up chunks. Over the top: gates on
## causeways that are closed, gulls and the lighthouse beam. Cars and boats
## (IsoTraffic) are drawn each frame into a picture the size of the view,
## which the chunk shader hides behind anything nearer and lights.

const DIR := "res://assets/iso/"
const CHUNK := 256
const NEAR := preload("res://game/world/iso_city.gdshader")
const FAR := preload("res://game/world/iso_far.gdshader")
const MOVERS := preload("res://assets/iso/movers.png")
const MOVER_SHADER := preload("res://game/world/iso_movers.gdshader")
## Chunks kept in memory close up, at half and at quarter size; each is about a megabyte.
const KEEP := [48, 28, 36]
## The lit chunks fade in between these zooms; further out only the overviews show.
const NEAR_FROM := 0.4
const NEAR_FULL := 0.5
## How high over the ground, at most, pins float at the overview.
const LOW_PIN := 24.0
const GOLD := Color("#ffd59d")
const CORAL := Color("#ff9f89")
const WHITE := Color("#f4efe8")
const POST := Color("#2b2733")
const GULL := Color("#f4efe8")
const GULL_SHADOW := Color(0.08, 0.06, 0.12, 0.22)
## Where gulls wheel by day, in map units: the beaches, the bay front, the port, the keys and the marinas.
const GULL_HAUNTS := [Vector2(1830, 1520), Vector2(1855, 1230), Vector2(1350, 1540), Vector2(1510, 1620),
	Vector2(1480, 1950), Vector2(1810, 870), Vector2(1820, 160), Vector2(990, 2990), Vector2(1520, 2470),
	Vector2(1045, 2570)]

@export var city: CityData
## The player's level, for the causeway gates and the traffic over them.
var level := 1:
	set(value):
		if value != level:
			level = value
			if is_instance_valid(_over):
				_over.queue_redraw()
var has_car := false:
	set(value):
		if value != has_car:
			has_car = value
			if is_instance_valid(_over):
				_over.queue_redraw()
## Local time as hours (fractions allowed); the light follows it.
var local_hour := 12.0:
	set(value):
		if not is_equal_approx(value, local_hour):
			local_hour = value
			_apply_light()
## Stills the flicker, clouds, water and beam (Settings > Reduce motion).
var reduce_motion := false
## The place whose building is outlined, or "".
var focus_place := "":
	set(value):
		if value != focus_place:
			focus_place = value
			if _near_mat:
				_near_mat.set_shader_parameter("focus", place_index(value))
				_near_mat.set_shader_parameter("focus_box", place_box(value))
## Load chunks as they're needed rather than in the background (tests).
var sync_loading := false
## The camera this view is drawn under, for what's on screen.
var camera: MapCamera
## The city's neighbourhood outlines on land, for the area names.
var areas: Array
## 0 while the lit chunks show (fading in from NEAR_FROM), 1 for the overviews alone.
var lod := 0
## How opaque the lit chunks are over the overviews.
var near_alpha := 1.0
var light: IsoLight
var traffic: IsoTraffic
## The animation clock in seconds.
var clock := 0.0

var _near: Layer
var _far: Layer
var _over: Layer
var _near_mat: ShaderMaterial
var _far_mat: ShaderMaterial
## Per level of detail: the cells that have a picture, the loaded ones, when each was last wanted.
var _have: Array[Dictionary] = [{}, {}, {}]
var _tex: Array[Dictionary] = [{}, {}, {}]
var _seen: Array[Dictionary] = [{}, {}, {}]
var _loading: Dictionary = {}
var _frame := 0
## The cars and boats on screen, drawn into a picture the chunk shader reads.
var _dyn_vp: SubViewport
var _dyn: Layer
var _sea_near: ImageTexture
var _sea_far: ImageTexture
## The whole map at 1/32, under everything.
var _whole: Texture2D
var _whole_scale := 32.0
## How brightly the street lights burn now (the lighthouse turns with them),
## and how strong the sun is (gulls fly by day).
var _lamp := 0.0
var _sun := 0.0

static var _manifest: Dictionary = {}
static var _districts: Dictionary = {}


## A canvas that hands its drawing to a callable.
class Layer extends Node2D:
	var paint: Callable

	func _draw() -> void:
		paint.call(self)


## The baker's description of the city: sizes, places, chunk lists and light.
static func manifest() -> Dictionary:
	if _manifest.is_empty():
		_manifest = JSON.parse_string(FileAccess.get_file_as_string(DIR + "iso.json"))
	return _manifest


## Map units to view pixels at ground level.
static func projection() -> Transform2D:
	var m := manifest()
	var s := float(m.S)
	return Transform2D(Vector2(s, s * 0.5), Vector2(-s, s * 0.5), Vector2(m.OX, m.OY))


## A place's marker point in view pixels: the middle of its roof, or low over
## its middle when zoomed right out, where tall roofs would crowd other places.
static func anchor(p: PlaceDef, zoom := 1.0) -> Vector2:
	var m := manifest()
	var info: Dictionary = m.places.get(p.id, {})
	if info.is_empty():
		return projection() * p.position
	var w: Array = info.world
	var roof := float(info.top)
	var z := lerpf(minf(roof, LOW_PIN), roof, clampf((zoom - 0.35) / 0.2, 0.0, 1.0))
	return Vector2(float(w[0]) - float(w[1]) + float(m.OX), (float(w[0]) + float(w[1])) * 0.5 - z + float(m.OY)).round()


static func place_index(id: String) -> int:
	return int(manifest().places.get(id, {}).get("index", 0))


## The view pixels a place's building can cover, two pixels larger all round,
## as (left, top, right, bottom); zero for none.
static func place_box(id: String) -> Vector4:
	var b: Array = manifest().places.get(id, {}).get("box", [])
	if b.is_empty():
		return Vector4.ZERO
	return Vector4(float(b[0]) - 2.0, float(b[1]) - 2.0, float(b[2]) + 2.0, float(b[3]) + 2.0)


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var m := manifest()
	light = IsoLight.new(m.LK)
	if not _districts.has(city):
		_districts[city] = CityGenerator.district_areas(city)
	areas = _districts[city]
	for k in 3:
		for cell: Array in m["lod%d" % k]:
			_have[k][Vector2i(int(cell[0]), int(cell[1]))] = true
	_sea_near = _sea_chunk(m)
	_sea_far = _sea_overview(m)
	_far_mat = _material(FAR)
	_near_mat = _material(NEAR)
	_near_mat.set_shader_parameter("clouds_tex", _cloud_noise())
	_far = _layer(_paint_far, _far_mat)
	_near = _layer(_paint_near, _near_mat)
	_over = _layer(_paint_over, null)
	traffic = IsoTraffic.new(city, m, projection(), MOVERS)
	_dyn_vp = SubViewport.new()
	_dyn_vp.transparent_bg = true
	_dyn_vp.disable_3d = true
	_dyn_vp.size = Vector2i(8, 8)
	_dyn_vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_dyn_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_dyn_vp)
	_dyn = Layer.new()
	_dyn.paint = func(ci: CanvasItem) -> void: traffic.draw(ci, Rect2(-_dyn.position, Vector2(_dyn_vp.size)), clock, level, has_car)
	var movers := ShaderMaterial.new()
	movers.shader = MOVER_SHADER
	_dyn.material = movers
	_dyn_vp.add_child(_dyn)
	_near_mat.set_shader_parameter("dyn_tex", _dyn_vp.get_texture())
	# The whole map at 1/32 is small enough to keep, and always there to fall back on.
	if m.has("lod3"):
		_whole_scale = float(m.lod3)
		_whole = load(DIR + "l3.png")
	_apply_light()


func _material(shader: Shader) -> ShaderMaterial:
	var m := manifest()
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("origin", Vector2(m.OX, m.OY))
	return mat


func _layer(paint: Callable, mat: ShaderMaterial) -> Layer:
	var layer := Layer.new()
	layer.paint = paint
	layer.material = mat
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(layer)
	return layer


## A chunk of open water, one pixel per layer: the colour of the sea, no lights,
## the sun on a level surface and the height of the water.
static func _sea_chunk(m: Dictionary) -> ImageTexture:
	var img := Image.create_empty(2, 2, false, Image.FORMAT_RGBA8)
	var water: Array = m.water
	var sun: Array = m.sun_z
	img.set_pixel(0, 0, Color8(water[0], water[1], water[2], 255))
	img.set_pixel(1, 0, Color8(0, 0, 0, 255 - (14 << 4)))
	img.set_pixel(0, 1, Color8(sun[0], sun[1], sun[2], 255))
	img.set_pixel(1, 1, Color8(0, 0, 0, 255))
	return ImageTexture.create_from_image(img)


## Random values on a 32 x 32 grid that tiles, for the drifting cloud shadows.
static func _cloud_noise() -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var data := PackedByteArray()
	for k in 32 * 32:
		data.append(rng.randi_range(0, 255))
	return ImageTexture.create_from_image(Image.create_from_data(32, 32, false, Image.FORMAT_L8, data))


## Open water in the overviews, lit at the four times of day.
static func _sea_overview(m: Dictionary) -> ImageTexture:
	var img := Image.create_empty(2, 2, false, Image.FORMAT_RGBA8)
	var lit: Array = m.water_lit
	for q in 4:
		img.set_pixel(q & 1, q >> 1, Color8(lit[q][0], lit[q][1], lit[q][2], 255))
	return ImageTexture.create_from_image(img)


## Picks the pictures for a zoom: lit chunks from about 1/2x in, the
## overviews further out, and the chunks fading over them in between.
func show_zoom(zoom: float) -> void:
	near_alpha = clampf((zoom - NEAR_FROM) / (NEAR_FULL - NEAR_FROM), 0.0, 1.0)
	lod = 0 if near_alpha > 0.0 else 1
	_near_mat.set_shader_parameter("fade", near_alpha)
	_stream()
	_far.queue_redraw()
	_near.queue_redraw()
	_over.queue_redraw()


## Whether a chunk of this level is loaded (for tests).
func has_chunk(k: int, cell: Vector2i) -> bool:
	return _tex[k].has(cell)


## Which chunk cells of a level cover a rect of view pixels.
static func cells(k: int, rect: Rect2) -> Array[Vector2i]:
	var size := float(CHUNK << k)
	var out: Array[Vector2i] = []
	for y in range(floori(rect.position.y / size), floori((rect.end.y - 0.001) / size) + 1):
		for x in range(floori(rect.position.x / size), floori((rect.end.x - 0.001) / size) + 1):
			out.append(Vector2i(x, y))
	return out


func _visible() -> Rect2:
	if camera == null:
		return Rect2()
	return Rect2(camera.to_view(Vector2.ZERO), camera.view_size / camera.zoom_level)


func _process(delta: float) -> void:
	if not reduce_motion:
		clock = fmod(clock + delta, 3600.0)
		_near_mat.set_shader_parameter("clock", clock)
		if (_lamp > 0.05 and not manifest().beacons.is_empty()) or (_sun > 0.5 and lod == 0):
			_over.queue_redraw()
	_stream()
	_move()


func _exit_tree() -> void:
	# Release this view's outstanding requests if it closes before streaming finishes.
	for path: String in _loading:
		ResourceLoader.load_threaded_get(path)
	_loading.clear()


## Draws the cars and boats over the part of the city on screen.
func _move() -> void:
	var on := lod == 0 and camera != null
	_near_mat.set_shader_parameter("dyn_on", on)
	_dyn_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	if not on:
		return
	var rect := _visible().grow(4.0)
	var origin := Vector2i(rect.position.floor())
	var size := Vector2i(rect.size.ceil()) + Vector2i(2, 2)
	if _dyn_vp.size != size:
		_dyn_vp.size = size
	_dyn.position = -Vector2(origin)
	_near_mat.set_shader_parameter("dyn_origin", origin)
	_near_mat.set_shader_parameter("dyn_size", size)
	_dyn.queue_redraw()


## Asks for the chunks on screen (and a margin around it), collects the ones
## that have loaded and lets go of the least recently wanted over the budget.
func _stream() -> void:
	if camera == null:
		return
	_frame += 1
	var rect := _visible()
	for cell in cells(2, rect.grow(1024.0)):
		_want(2, cell)
	if camera.zoom_level < 1.0:
		for cell in cells(1, rect):
			_want(1, cell)
	if lod == 0:
		for cell in cells(0, rect.grow(96.0)):
			_want(0, cell)
	for path: String in _loading.keys():
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		var entry: Array = _loading[path]
		_loading.erase(path)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			_store(entry[0], entry[1], ResourceLoader.load_threaded_get(path))
		else:
			_have[entry[0]].erase(entry[1])
	for k in 3:
		var held: Dictionary = _tex[k]
		if held.size() <= KEEP[k]:
			continue
		var seen: Dictionary = _seen[k]
		var order := held.keys()
		order.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return seen.get(a, 0) < seen.get(b, 0))
		for i in held.size() - KEEP[k]:
			if seen.get(order[i], 0) >= _frame:
				break
			held.erase(order[i])


func _want(k: int, cell: Vector2i) -> void:
	if not _have[k].has(cell):
		return
	_seen[k][cell] = _frame
	if _tex[k].has(cell):
		return
	var path := _path(k, cell)
	if _loading.has(path):
		if sync_loading:
			_loading.erase(path)
			_store(k, cell, ResourceLoader.load_threaded_get(path))
		return
	if sync_loading:
		_store(k, cell, load(path))
	elif ResourceLoader.load_threaded_request(path, "Texture2D") == OK:
		_loading[path] = [k, cell]


func _store(k: int, cell: Vector2i, tex: Texture2D) -> void:
	if tex == null:
		_have[k].erase(cell)
		return
	_tex[k][cell] = tex
	_far.queue_redraw()
	if k == 0:
		_near.queue_redraw()


static func _path(k: int, cell: Vector2i) -> String:
	return "%sl%d/%d_%d.png" % [DIR, k, cell.x, cell.y]


## The overviews, only where they show: under every chunk while the chunks
## fade, under chunks still loading, and everywhere zoomed right out. Each
## region takes the sharpest picture loaded (half size, then quarter size) or
## open water, so nothing is drawn twice.
func _paint_far(ci: CanvasItem) -> void:
	var rect := _visible()
	if lod == 0 and near_alpha >= 1.0:
		for cell in cells(0, rect):
			if _have[0].has(cell) and not _tex[0].has(cell):
				_far_region(ci, Rect2(Vector2(cell * CHUNK), Vector2(CHUNK, CHUNK)))
		return
	var half := float(CHUNK << 1)
	for cell in cells(1, rect):
		_far_region(ci, Rect2(Vector2(cell) * half, Vector2(half, half)))


## One region, whole chunks of a level, from the sharpest overview loaded,
## else the whole map at 1/32, or open water where nothing was baked.
func _far_region(ci: CanvasItem, at: Rect2) -> void:
	for k in [1, 2]:
		var size := float(CHUNK << k)
		var cell := Vector2i((at.position / size).floor())
		var tex: Texture2D = _tex[k].get(cell)
		if tex:
			var texel := float(1 << k)
			ci.draw_texture_rect_region(tex, at, Rect2((at.position - Vector2(cell) * size) / texel, at.size / texel))
			return
		if k == 2 and not _have[2].has(cell):
			ci.draw_texture_rect_region(_sea_far, at, Rect2(0, 0, 1, 1))
			return
	if _whole:
		ci.draw_texture_rect_region(_whole, at, Rect2(at.position / _whole_scale, at.size / _whole_scale))


func _paint_near(ci: CanvasItem) -> void:
	if lod != 0:
		return
	for cell in cells(0, _visible()):
		var at := Rect2(Vector2(cell * CHUNK), Vector2(CHUNK, CHUNK))
		var tex: Texture2D = _tex[0].get(cell)
		if tex:
			ci.draw_texture_rect_region(tex, at, Rect2(0, 0, CHUNK, CHUNK))
		elif not _have[0].has(cell):
			ci.draw_texture_rect_region(_sea_near, at, Rect2(0, 0, 1, 1))


func _paint_over(ci: CanvasItem) -> void:
	var p := projection()
	for bridge in city.causeways:
		if not bridge.is_open(level, has_car) and bridge.path.size() > 1:
			_gate(ci, p, bridge.path[0], bridge.path[1])
	if reduce_motion:
		return
	if _sun > 0.5 and lod == 0:
		_paint_gulls(ci, p)
	if _lamp < 0.05:
		return
	for b: Array in manifest().beacons:
		var at := Vector2(b[0], b[1])
		var turn := clock * 0.35
		var beam := PackedVector2Array([at])
		for side: float in [-0.12, 0.12]:
			var d := Vector2.from_angle(turn + side) * 150.0
			beam.append(at + Vector2(d.x - d.y, (d.x + d.y) * 0.5))
		ci.draw_colored_polygon(beam, Color(GOLD, 0.18 * _lamp))


## Gulls wheeling over the water and beaches by day, high enough that their
## shadows fall well below them; each flaps on its own beat.
func _paint_gulls(ci: CanvasItem, p: Transform2D) -> void:
	var view := _visible().grow(40.0)
	for h in GULL_HAUNTS.size():
		for k in 3:
			var seed := h * 3 + k
			var turn := clock * (0.07 + 0.012 * k) * (1.0 if seed % 2 == 0 else -1.0) + seed * 2.1
			var ground: Vector2 = GULL_HAUNTS[h] + Vector2(cos(turn), sin(turn)) * (40.0 + 18.0 * k)
			var at := (p * ground).round()
			if not view.has_point(at):
				continue
			var lift := Vector2(0, -60.0 - 8.0 * k)
			ci.draw_rect(Rect2(at + Vector2(-1, 0), Vector2(3, 1)), GULL_SHADOW)
			var up := int(clock * 1.6 + seed * 0.37) % 2 == 0
			var body := at + lift
			for dx in [-2, -1, 0, 1, 2]:
				var dy := -1 if up and absi(dx) == 2 else 0
				ci.draw_rect(Rect2(body + Vector2(dx, dy), Vector2.ONE), GULL)


## A striped barrier across the near end of a closed causeway, on posts.
func _gate(ci: CanvasItem, p: Transform2D, a: Vector2, toward: Vector2) -> void:
	var along := (toward - a).normalized()
	var across := along.orthogonal()
	var at := a + along * 4.0
	var lift := Vector2(0, -4)
	for k in range(-4, 4):
		var from := (p * (at + across * k)).round() + lift
		var to := (p * (at + across * (k + 1))).round() + lift
		ci.draw_line(from, to, CORAL if posmod(k, 2) == 0 else WHITE, 2.0)
	for k: int in [-4, 4]:
		var foot := (p * (at + across * k)).round()
		ci.draw_rect(Rect2(foot + Vector2(-1, -5), Vector2(2, 6)), POST)


func _apply_light() -> void:
	if light == null:
		return
	var params := light.params(local_hour)
	for k: String in params:
		_near_mat.set_shader_parameter(k, params[k])
	_lamp = params.lamp
	_sun = params.sun_i
	_far_mat.set_shader_parameter("key_w", IsoLight.key_weights(local_hour))
	_over.queue_redraw()
