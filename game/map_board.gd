extends Control
## The main screen's map: the vector city of Marea, moved and zoomed by a
## MapCamera, with a PinButton for every place that has something to show.
## Drag to pan, pinch to zoom, tap a pin to open its jobs.

signal place_pressed(id: String)

const CITY: CityData = preload("res://data/city/marea.tres")
## Downtown, where the first jobs are.
const START := Vector2(400, 1100)
## About this many city units fit across the map at the default zoom.
const ACROSS := 430.0

var city: CityData = CITY
var camera: MapCamera
var view: CityMapView
## Place id -> PinButton.
var markers: Dictionary = {}


func _ready() -> void:
	name = "DistrictMap"
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	camera = MapCamera.new()
	camera.bounds = Rect2(Vector2(-40, -40), city.size + Vector2(80, 80))
	add_child(camera)
	view = CityMapView.new()
	view.city = city
	camera.add_child(view)
	for p in city.places:
		var pin := PinButton.new()
		pin.setup(p)
		pin.visible = false
		pin.pressed.connect(func() -> void: place_pressed.emit(p.id))
		add_child(pin)
		markers[p.id] = pin
	camera.moved.connect(_place_pins)
	resized.connect(_fit)
	camera.center = START
	_fit()


func _gui_input(event: InputEvent) -> void:
	if camera.handle(event):
		accept_event()


## Shows each place's state, the selected place and the player's level.
func show_state(states: Dictionary, progress: Dictionary, selected: String, level: int) -> void:
	if view.level != level:
		view.level = level
	for id: String in markers:
		markers[id].show_state(int(states.get(id, -1)), float(progress.get(id, 0.0)), id == selected)
	_place_pins()


## Glides the map to a place. Instant on first open.
func focus(id: String, instant := false) -> void:
	var p := city.place(id)
	if p == null:
		return
	if instant:
		camera.center = p.position
	else:
		camera.focus(p.position)


func _fit() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	camera.min_zoom = minf(size.x / city.size.x, size.y / city.size.y)
	camera.zoom_level = size.x / ACROSS
	camera.view_size = size


func _place_pins() -> void:
	for id: String in markers:
		var pin: PinButton = markers[id]
		if pin.visible:
			pin.position = (camera.to_screen(pin.place.position) - PinButton.ANCHOR).round()
