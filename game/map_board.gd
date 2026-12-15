extends Control
## The Maps app's map: the isometric city moved and zoomed by a MapCamera,
## names drawn by MapLabels, a PinButton on the roof of every place with
## something to show, and arrows at the edge for jobs that are off screen. Drag
## to pan, pinch to zoom, tap a pin to open its jobs. When the camera crosses
## into another neighbourhood, its name fades in at the top.

signal place_pressed(id: String)
signal ground_pressed

const StreetStyle = preload("res://game/skin.gd")
const CITY: CityData = preload("res://data/city/miami.tres")
## Downtown, where the first jobs are, in map units.
const START := Vector2(1310, 1550)
const PAPER := Color("#fff5e9")
const MUTED := Color("#c6bbd1")
const CORAL := Color("#ff9f89")

var city: CityData = CITY
var camera: MapCamera
var view: IsoCityView
var labels: MapLabels
## Place id -> PinButton.
var markers: Dictionary = {}
## Place id -> EdgeArrow, shown while that place is off screen.
var arrows: Dictionary = {}
## Pixels at the bottom covered by the job sheet. Focus centres places in
## the part of the map that stays visible.
var inset_bottom := 0.0:
	set(value):
		inset_bottom = value
		if is_instance_valid(camera):
			camera.inset_bottom = value
		if is_instance_valid(labels):
			labels.inset_bottom = value
		_place_pins()
## The place the phone suggests next; it gets an edge arrow when off screen.
var suggested := ""
## The single opening stop and the controls its cue must stay clear of.
var guide_place := ""
var guide_controls: Array[Control] = []
## The neighbourhood (or water) under the middle of the visible map.
var area_name := ""

var _states: Dictionary = {}
var _callout: CenterContainer
var _callout_title: Label
var _callout_fade: Tween


func _ready() -> void:
	name = "DistrictMap"
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	camera = MapCamera.new()
	camera.bounds = Rect2(Vector2.ZERO, city.size)
	camera.projection = IsoCityView.projection()
	add_child(camera)
	view = IsoCityView.new()
	view.city = city
	view.camera = camera
	camera.add_child(view)
	labels = MapLabels.new()
	labels.city = city
	labels.camera = camera
	add_child(labels)
	for p in city.places:
		var pin := PinButton.new()
		pin.setup(p)
		pin.pick_at = _pick_pin
		pin.visible = false
		pin.pressed.connect(func() -> void: place_pressed.emit(p.id))
		add_child(pin)
		markers[p.id] = pin
		var arrow := EdgeArrow.new()
		arrow.setup(p)
		arrow.visible = false
		arrow.pressed.connect(func() -> void: place_pressed.emit(p.id))
		add_child(arrow)
		arrows[p.id] = arrow
	_build_callout()
	camera.ground_tapped.connect(func() -> void: ground_pressed.emit())
	camera.moved.connect(_place_pins)
	resized.connect(_fit)
	camera.center = camera.projection * START
	_fit()


func _gui_input(event: InputEvent) -> void:
	if camera.handle(event):
		accept_event()


## Shows each place's state, the selected place, the player's level and the
## neighbourhoods that matter right now.
func show_state(states: Dictionary, progress: Dictionary, selected: String, level: int, related: Dictionary = {},
		boosted: Dictionary = {}) -> void:
	_states = states
	if view.level != level:
		view.level = level
	labels.has_car = view.has_car
	labels.related = related
	view.focus_place = selected
	for id: String in markers:
		var pin: PinButton = markers[id]
		pin.motion = not view.reduce_motion
		pin.boosted = boosted.has(id)
		pin.show_state(int(states.get(id, -1)), float(progress.get(id, 0.0)), id == selected)
	_place_pins()


## Glides the map to a place, centring it in the part not covered by the
## sheet. Instant on first open.
func focus(id: String, instant := false) -> void:
	var p := city.place(id)
	if p == null:
		return
	var target := IsoCityView.anchor(p, camera.zoom_level) + Vector2(0, inset_bottom * 0.5 / camera.zoom_level)
	if instant or view.reduce_motion:
		camera.snap_to(target)
	else:
		camera.focus(target)


## True when the place's marker and its name tag are fully on the visible map.
func is_visible_on_map(id: String) -> bool:
	var pin: PinButton = markers.get(id)
	if pin == null:
		return false
	var anchor := camera.to_screen(IsoCityView.anchor(pin.place, camera.zoom_level)).round()
	var rect := Rect2(anchor - PinButton.ANCHOR, pin.size)
	var visible_area := (size - Vector2(0, inset_bottom)).max(Vector2.ZERO)
	return Rect2(Vector2.ZERO, visible_area).encloses(rect)


func _fit() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	camera.view_size = size
	_callout.position = Vector2(62, 12)
	_callout.size.x = maxf(size.x - 124.0, 0.0)


func _place_pins() -> void:
	if not is_instance_valid(labels):
		return
	var obstacles: Array[Rect2] = []
	var named: Array[PinButton] = []
	var visible_rect := Rect2(Vector2.ZERO, (size - Vector2(0, inset_bottom)).max(Vector2.ZERO))
	var inner := visible_rect.grow(-6.0) if visible_rect.size.x > 80.0 and visible_rect.size.y > 80.0 else Rect2()
	var middle := visible_rect.get_center()
	var guide_obstacles: Array[Rect2] = []
	if not guide_place.is_empty():
		for control in guide_controls:
			if control.visible:
				var rect := control.get_global_rect()
				rect.position -= global_position
				guide_obstacles.append(rect)
	for id: String in markers:
		var pin: PinButton = markers[id]
		var arrow: EdgeArrow = arrows[id]
		var status := int(_states.get(id, -1))
		var anchor := camera.to_screen(IsoCityView.anchor(pin.place, camera.zoom_level)).round()
		var guided := pin.visible and id == guide_place
		var wants_arrow := pin.visible and (guided or status == JobBoard.Status.READY or id == suggested)
		var on_screen := inner.has_area() and inner.has_point(anchor)
		if guided:
			var bounds := Rect2(anchor + PinButton.GUIDE_BOUNDS.position, PinButton.GUIDE_BOUNDS.size)
			on_screen = inner.encloses(bounds) and not _overlaps(bounds, guide_obstacles)
		pin.guided = guided and on_screen
		if pin.visible:
			pin.position = (anchor - PinButton.ANCHOR).round()
			if on_screen:
				obstacles.append(_mark(anchor))
				if guided:
					obstacles.append(Rect2(anchor + PinButton.GUIDE_ARROW.position, PinButton.GUIDE_ARROW.size))
			if on_screen and (camera.zoom_level >= 0.5 or pin.chosen or wants_arrow):
				if pin.chosen:
					named.push_front(pin)
				else:
					named.append(pin)
			else:
				pin.tag_side = 0
		arrow.visible = wants_arrow and not on_screen and visible_rect.size.y > 120.0 and visible_rect.size.x > 120.0
		if arrow.visible:
			var track := visible_rect.grow(-30.0)
			var edge := _edge_point(middle, anchor, track)
			if guided:
				for covered in guide_obstacles:
					if Rect2(edge - EdgeArrow.SIZE * 0.5, EdgeArrow.SIZE).intersects(covered):
						edge.y = minf(covered.end.y + EdgeArrow.SIZE.y * 0.5 + 2.0, track.end.y)
			var heading := anchor - edge if guided else anchor - middle
			arrow.point(edge, heading.angle(), status == JobBoard.Status.READY, guided)
			obstacles.append(Rect2(arrow.position, arrow.size))
	# Reserve every glyph before placing labels, selected place first.
	for pin in named:
		var side := 0
		var ready := pin.chosen and pin.status == JobBoard.Status.READY
		var fallback := Rect2()
		var fallback_side := 0
		for direction in [-1, 1] if ready else [1, -1]:
			var tag := PinLayer.tag_rect(pin.place.title, direction, ready, pin.chosen)
			tag.position += pin.position + PinButton.ANCHOR
			if not visible_rect.encloses(tag):
				continue
			if not _overlaps(tag, obstacles, _mark(pin.position + PinButton.ANCHOR)):
				side = direction
				obstacles.append(tag)
				break
			if fallback_side == 0:
				fallback = tag
				fallback_side = direction
		# The selected place always shows its name, over its neighbours' markers if it must.
		if side == 0 and pin.chosen and fallback_side != 0:
			side = fallback_side
			obstacles.append(fallback)
		pin.tag_side = side
	labels.obstacles = obstacles
	labels.queue_redraw()
	view.show_zoom(camera.zoom_level)
	_update_area()


## The space a marker covers: its disc, ring and shadow.
static func _mark(anchor: Vector2) -> Rect2:
	return Rect2(anchor - Vector2(10, 10), Vector2(20, 20))


## Whether a name would cover anything but its own marker.
static func _overlaps(tag: Rect2, obstacles: Array[Rect2], own := Rect2()) -> bool:
	for obstacle in obstacles:
		if obstacle != own and tag.intersects(obstacle):
			return true
	return false


func _pick_pin(point: Vector2) -> PinButton:
	var best: PinButton
	var nearest := INF
	for pin: PinButton in markers.values():
		if not pin.visible or not pin.get_rect().has_point(point):
			continue
		var anchor := pin.position + PinButton.ANCHOR
		if pin.guided and PinButton.GUIDE_ARROW.has_point(point - anchor):
			return pin
		var distance := point.distance_squared_to(anchor)
		if distance < nearest:
			nearest = distance
			best = pin
	return best


## Where the line from the middle of the map to a point leaves the rectangle.
static func _edge_point(from: Vector2, to: Vector2, r: Rect2) -> Vector2:
	var d := to - from
	var t := 1.0
	if d.x > 0.0:
		t = minf(t, (r.end.x - from.x) / d.x)
	elif d.x < 0.0:
		t = minf(t, (r.position.x - from.x) / d.x)
	if d.y > 0.0:
		t = minf(t, (r.end.y - from.y) / d.y)
	elif d.y < 0.0:
		t = minf(t, (r.position.y - from.y) / d.y)
	return from + d * clampf(t, 0.0, 1.0)


func _build_callout() -> void:
	_callout = CenterContainer.new()
	_callout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_callout.modulate.a = 0.0
	add_child(_callout)
	var plate := PanelContainer.new()
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_theme_stylebox_override("panel", StreetStyle.box(StreetStyle.NIGHT, 4, StreetStyle.FRAME, 1, 2, StreetStyle.INK))
	_callout.add_child(plate)
	var text := StreetStyle.column(0)
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pad := StreetStyle.margin(text, 8, 4, 8, 6)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_child(pad)
	_callout_title = StreetStyle.label("", 8, StreetStyle.PAPER, StreetStyle.SMALL)
	_callout_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.add_child(_callout_title)


## Names the neighbourhood or water under the middle of the visible map,
## and fades the name in when it changes.
func _update_area() -> void:
	if size.y <= 0.0:
		return
	var point := camera.screen_to_map(Vector2(size.x * 0.5, (size.y - inset_bottom) * 0.5))
	var found := ""
	for area: Array in view.areas:
		if Geometry2D.is_point_in_polygon(point, area[1]):
			var d := city.districts[area[0]]
			found = d.title
			break
	if found.is_empty():
		found = "Atlantic Ocean" if Geometry2D.is_point_in_polygon(point, city.ocean) else _water_at(point)
	if found == area_name:
		return
	area_name = found
	_callout_title.text = found.to_upper()
	if _callout_fade and _callout_fade.is_valid():
		_callout_fade.kill()
	if view.reduce_motion:
		_callout.modulate.a = 1.0
		_callout_fade = create_tween()
		_callout_fade.tween_interval(1.6)
		_callout_fade.tween_property(_callout, "modulate:a", 0.0, 0.01)
		return
	_callout_fade = create_tween()
	_callout_fade.tween_property(_callout, "modulate:a", 1.0, 0.25)
	_callout_fade.tween_interval(1.5)
	_callout_fade.tween_property(_callout, "modulate:a", 0.0, 0.6)


## The water under a point off the land: the nearest bay, or a river, inlet or
## channel when it's right there.
func _water_at(point: Vector2) -> String:
	var best := "Biscayne Bay"
	var near := INF
	for m in city.landmarks:
		if m.kind != LandmarkDef.Kind.WATER:
			continue
		var d := point.distance_to(m.position)
		var wide := m.title.ends_with("BAY") or m.title.ends_with("OCEAN")
		if (wide or d < 50.0) and d < near:
			near = d
			best = m.title.capitalize()
	return best
