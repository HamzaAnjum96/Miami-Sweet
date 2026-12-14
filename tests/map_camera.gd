extends SceneTree
## godot --headless --script res://tests/map_camera.gd

const Board = preload("res://game/map_board.gd")
## Zooms to try the map at, between the furthest and the closest.
const ZOOMS := [0.25, 0.33, 0.45, 0.5, 0.71, 1.0, 1.4, 2.0]
var camera := MapCamera.new()
var tapped := ""
var checks := 0
var failed := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		printerr("FAIL: " + message)


func touch(index: int, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.pressed = down
	camera.handle(event)


func _run() -> void:
	root.add_child(camera)
	camera.view_size = Vector2(359, 589)
	camera.zoom_level = 1.0
	camera.center = Vector2(10140.25, 4500.8)
	var point := Vector2(10090, 4450)
	var screen := camera.to_screen(point)
	check(camera.zoom_level == 1.0 and screen == screen.round(), "base zoom and whole pixel offset")
	check(screen == camera.transform * point and camera.to_view(screen) == point, "pins align with the city")
	var ground := Vector2(1400, 1370)
	check(camera.screen_to_map(camera.map_to_screen(ground)).distance_to(ground) < 0.001, "map units round trip")
	var east := camera.map_to_screen(ground + Vector2(1, 0)) - camera.map_to_screen(ground)
	var south := camera.map_to_screen(ground + Vector2(0, 1)) - camera.map_to_screen(ground)
	check(east.distance_to(camera.projection.x) < 0.001 and south.distance_to(camera.projection.y) < 0.001
		and east.x > 0 and east.y > 0 and south.x < 0 and south.y > 0 and is_equal_approx(east.x, east.y * 2.0),
		"east runs right and down the screen, south runs left and down, at the map's 2:1")

	var drag := InputEventScreenDrag.new()
	drag.relative = Vector2(15, 20)
	drag.velocity = Vector2(300, 400)
	touch(0, true)
	var start := camera.center
	camera.handle(drag)
	check(camera.center == start - drag.relative, "one finger drags")
	touch(0, false)
	camera._process(0.04)
	check(camera.center.x < start.x - 15, "inertia on release")

	camera.zoom_level = 0.5
	touch(0, true)
	touch(1, true)
	start = camera.center
	camera.handle(drag)
	check(camera.center == start, "second finger suppresses drag")
	var pinch := InputEventMagnifyGesture.new()
	pinch.position = Vector2(103, 232)
	pinch.factor = 1.1
	var anchor := camera.to_view(pinch.position)
	for i in 4:
		camera.handle(pinch)
	check(is_equal_approx(camera.zoom_level, 0.5 * pow(1.1, 4)), "pinch samples zoom smoothly, not in steps")
	check(camera.to_screen(anchor).distance_to(pinch.position) < 0.8, "pinch anchored")
	pinch.position += Vector2(12, -7)
	camera.handle(pinch)
	check(camera.to_screen(anchor).distance_to(pinch.position) < 0.8, "the map follows the fingers while pinching")
	pinch.factor = 1.4
	for i in 5:
		camera.handle(pinch)
	check(camera.zoom_level == 2.0, "pinching stops at the closest zoom")
	pinch.factor = 0.7
	camera.handle(pinch)
	check(is_equal_approx(camera.zoom_level, 1.4), "pinching in reverse zooms out")
	touch(1, false)
	touch(0, false)

	var wheel := InputEventMouseButton.new()
	wheel.position = Vector2(164, 190)
	wheel.pressed = true
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	camera.focus(camera.projection * Vector2(1550, 1770))
	anchor = camera.to_view(wheel.position)
	var before := camera.zoom_level
	camera.handle(wheel)
	await process_frame
	await process_frame
	check(camera.to_screen(anchor).distance_to(wheel.position) < 0.8, "wheel interrupts glide and holds anchor")
	check(camera.zoom_level < before and camera.zoom_level > before / MapCamera.NOTCH, "a wheel notch eases out")
	await create_timer(MapCamera.NOTCH_SECONDS + 0.1).timeout
	check(is_equal_approx(camera.zoom_level, before / MapCamera.NOTCH), "and settles one notch out")
	for i in 8:
		camera.handle(wheel)
	await create_timer(MapCamera.NOTCH_SECONDS + 0.1).timeout
	check(camera.zoom_level == 0.25, "wheel stops at overview")

	# Florida City, down in the south-west, still clear of a tall or short sheet.
	for inset in [260, 70]:
		camera.inset_bottom = inset
		var pin := camera.projection * Vector2(720, 3370)
		camera.snap_to(pin + Vector2(0, inset * 0.5 / camera.zoom_level))
		var at := camera.to_screen(pin)
		check(at.x >= 44 and at.y + 38 <= camera.view_size.y - inset, "edge pin clears sheet %d" % inset)
		check(camera.to_view(at) == pin, "overview round trip %d" % inset)
	camera.inset_bottom = 0
	camera.snap_to(camera.projection * Vector2(-900, -900))
	var middle := camera.screen_to_map(camera.view_size * 0.5)
	check(middle.x > -MapCamera.MARGIN - 1 and middle.y > -MapCamera.MARGIN - 1, "the middle of the view stays over the city")
	# Land carries on past the west and north edges, so the view never shows where the map ends
	# there, at any zoom; over the sea to the east the middle of the view keeps to the margin.
	for zoom in ZOOMS:
		camera.zoom_level = zoom
		for at in [Vector2(-900, 1800), Vector2(1000, -900), Vector2(-900, -900)]:
			camera.snap_to(camera.projection * at)
			var top_left := camera.screen_to_map(Vector2.ZERO)
			var top_right := camera.screen_to_map(Vector2(camera.view_size.x, 0))
			check(top_left.x > -0.5 and top_right.y > -0.5, "the map's west and north edges stay off screen at %s from %s" % [zoom, at])
		camera.snap_to(camera.projection * Vector2(5000, 1800))
		var sea := camera.screen_to_map(camera.view_size * 0.5)
		check(sea.x <= camera.bounds.end.x + MapCamera.MARGIN + 0.5, "over the sea the middle of the view keeps near the city at %s" % zoom)

	camera.zoom_level = 1.0
	camera.focus(point)
	camera.reduce_motion = true
	check(camera.center == point, "enabling reduced motion finishes focus")
	camera.focus(start)
	check(camera.center == start, "subsequent focus is instant")
	touch(0, true)
	camera.handle(drag)
	touch(0, false)
	var release := camera.center
	camera._process(0.1)
	check(release != start and camera.center == release, "reduced motion allows drag without inertia")
	check_light()
	await check_map()
	print("map_camera: %d checks, %d failures" % [checks, failed])
	quit(1 if failed else 0)


## The light follows the baker's keyframes, and the overviews blend by the hour.
## Every value the city's shaders are given, to compare two states of the map.
func _uniforms(view: IsoCityView) -> Dictionary:
	var out := {}
	for mat: ShaderMaterial in [view._near_mat, view._far_mat]:
		for u: Dictionary in mat.shader.get_shader_uniform_list():
			out["%d:%s" % [mat.get_instance_id(), u.name]] = mat.get_shader_parameter(u.name)
	return out


func check_light() -> void:
	var light := IsoLight.new(IsoCityView.manifest().LK)
	var noon := light.params(12.5)
	var night := light.params(23.0)
	check(noon.sun_i > 0.9 and noon.lamp == 0.0 and noon.sun_w == Vector3(1, 0, 0) and noon.clouds == 1.0,
		"noon: high sun, clouds, no street lights")
	check(night.sun_i == 0.0 and night.lamp == 1.0 and night.clouds == 0.0, "night: no sun, street lights on")
	check(IsoLight.key_weights(12.5) == Vector4(1, 0, 0, 0) and IsoLight.key_weights(2.0) == Vector4(0, 0, 0, 1),
		"the overview shows the day picture at noon and the night one at two")
	var dusk := IsoLight.key_weights(18.6)
	check(is_equal_approx(dusk.x + dusk.y + dusk.z + dusk.w, 1.0) and dusk.y > 0.0 and dusk.z > 0.0,
		"between golden hour and dusk the overview blends both")


## Exercise actual button hit testing. Zoomed out some 56 × 48 targets
## overlap, so a direct press on a glyph must always reach that exact pin.
func check_map() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(320, 568)
	var board := Board.new()
	board.size = Vector2(320, 518)
	root.add_child(board)
	board.view.sync_loading = true
	board.inset_bottom = 251
	board.view.reduce_motion = true
	board.place_pressed.connect(func(id: String) -> void: tapped = id)
	var states := {}
	for p in board.city.places:
		states[p.id] = JobBoard.Status.AVAILABLE
	board.show_state(states, {}, "", 10)
	await process_frame
	check(board.camera.zoom_level == 0.5, "the map opens at half zoom")
	check(board.view.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "the map keeps native pixel edges")
	var clock := board.view.clock
	await process_frame
	await process_frame
	check(board.view.clock == clock, "reduced motion stills the flicker, clouds and water")
	var places: Dictionary = IsoCityView.manifest().places
	check(places.size() == board.city.places.size(), "every place has a building in the baked city")
	# data/city/LOCATIONS.md is the list other work agrees IDs against: it names exactly the city's places.
	var listed := {}
	for line in FileAccess.get_file_as_string("res://data/city/LOCATIONS.md").split("\n"):
		if line.begins_with("| `"):
			listed[line.get_slice("`", 1)] = true
	var in_city := {}
	for p in board.city.places:
		in_city[p.id] = true
	var networks := ["stack_shack", "scouts", "hotel_group"]
	for id: String in listed:
		check(in_city.has(id) or networks.has(id), "LOCATIONS.md lists %s, which the city has" % id)
	for id: String in in_city:
		check(listed.has(id), "LOCATIONS.md lists %s" % id)
	for zoom in ZOOMS:
		board.camera.zoom_level = zoom
		check(board.view.lod == (0 if zoom > IsoCityView.NEAR_FROM else 1), "the right pictures are drawn at %s" % zoom)
		for id: String in board.markers:
			board.show_state(states, {}, id, 10)
			board.focus(id, true)
			var pin: PinButton = board.markers[id]
			var anchor := pin.position + PinButton.ANCHOR
			var roof := IsoCityView.anchor(pin.place, zoom)
			check(board.is_visible_on_map(id) and anchor.distance_to(board.camera.to_screen(roof)) < 0.8,
				"%s is on its roof and clear of the sheet at %s" % [id, zoom])
			check(pin.tag_side != 0, "%s keeps its selected label at %s" % [id, zoom])
			if zoom >= 0.5:
				check(board.view.has_chunk(0, Vector2i((roof / IsoCityView.CHUNK).floor())),
					"the chunk under %s is loaded at %s" % [id, zoom])
				check(board.view._near_mat.get_shader_parameter("focus") == IsoCityView.place_index(id),
					"%s's building is outlined" % id)
			tapped = ""
			for down in [true, false]:
				var event := InputEventMouseButton.new()
				event.button_index = MOUSE_BUTTON_LEFT
				event.position = anchor
				event.pressed = down
				root.push_input(event, true)
			check(tapped == id, "tapping %s at %s opened %s" % [id, zoom, tapped])
	check(board.view._tex[0].size() <= IsoCityView.KEEP[0], "close-up chunks stay within their budget")
	board.camera.zoom_level = 0.45
	check(is_equal_approx(board.view.near_alpha, 0.5) and board.view._near_mat.get_shader_parameter("fade") == board.view.near_alpha,
		"between the overviews and the lit chunks, the chunks are half faded")
	# Cars and boats are drawn from 1/2x in, into a picture that follows the view.
	check(board.view.traffic.lanes.size() > 40 and board.view.traffic.boats.size() >= 4, "the roads have traffic and the bay has boats")
	board.camera.zoom_level = 1.0
	board.view._process(0.0)
	check(board.view._dyn_vp.render_target_update_mode == SubViewport.UPDATE_ALWAYS
		and board.view._near_mat.get_shader_parameter("dyn_on")
		and Vector2(board.view._dyn_vp.size) >= board.camera.view_size, "cars and boats are drawn close up")
	board.camera.zoom_level = 0.25
	board.view._process(0.0)
	check(board.view._dyn_vp.render_target_update_mode == SubViewport.UPDATE_DISABLED
		and not board.view._near_mat.get_shader_parameter("dyn_on"), "and not at the overview")
	# No fog of war: the city is drawn the same whatever the player's level.
	board.show_state(states, {}, "", 1)
	var at_one := _uniforms(board.view)
	board.show_state(states, {}, "", 10)
	check(at_one == _uniforms(board.view) and not board.view._near_mat.shader.code.contains("veil"),
		"every neighbourhood is drawn the same at level 1 and level 10")
	board.view.local_hour = 22.5
	check(board.view._near_mat.get_shader_parameter("lamp") == 1.0 and board.view._lamp == 1.0, "street lights come on at night")
	board.queue_free()
	await process_frame
