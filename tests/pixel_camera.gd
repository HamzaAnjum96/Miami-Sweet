extends SceneTree
## godot --headless --script res://tests/pixel_camera.gd

const Board = preload("res://game/map_board.gd")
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
	camera.center = Vector2(500.25, 1000.8)
	var point := Vector2(450, 900)
	var screen := camera.to_screen(point)
	check(camera.zoom_level == 1.0 and screen == screen.round(), "base zoom and whole pixel offset")
	check(screen == camera.transform * point and camera.to_world(screen) == point, "pins align with city")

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

	touch(0, true)
	touch(1, true)
	start = camera.center
	camera.handle(drag)
	check(camera.center == start, "second finger suppresses drag")
	var pinch := InputEventMagnifyGesture.new()
	pinch.position = Vector2(103, 232)
	pinch.factor = 1.1
	var anchor := camera.to_world(pinch.position)
	for i in 4:
		camera.handle(pinch)
	check(camera.zoom_level == 2.0, "rapid incremental samples complete one step")
	check(camera.to_screen(anchor).distance_to(pinch.position) < 0.8, "pinch anchored")
	pinch.factor = 1.4
	camera.handle(pinch)
	check(camera.zoom_level == 3.0, "second pinch reaches maximum")
	pinch.factor = 0.7
	camera.handle(pinch)
	check(camera.zoom_level == 2.0, "reversing pinch steps out")
	touch(1, false)
	touch(0, false)

	var wheel := InputEventMouseButton.new()
	wheel.position = Vector2(164, 190)
	wheel.pressed = true
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	camera.focus(Vector2(600, 1300))
	anchor = camera.to_world(wheel.position)
	camera.handle(wheel)
	await process_frame
	await process_frame
	check(camera.to_screen(anchor).distance_to(wheel.position) < 0.8, "wheel interrupts glide and holds anchor")
	camera.handle(wheel)
	camera.handle(wheel)
	check(camera.zoom_level == 0.5, "wheel stops at overview")

	for inset in [260, 70]:
		camera.inset_bottom = inset
		var pin := Vector2(60, 1826)
		camera.snap_to(pin + Vector2(0, inset * 0.5 / camera.zoom_level))
		var at := camera.to_screen(pin)
		check(at.x >= 44 and at.y + 38 <= camera.view_size.y - inset, "edge pin clears sheet %d" % inset)
		check(camera.to_world(at) == pin, "overview round trip %d" % inset)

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
	await check_map()
	print("pixel_camera: %d checks, %d failures" % [checks, failed])
	quit(1 if failed else 0)


## Exercise actual button hit testing. At half zoom some 88 × 56 targets
## overlap, so a direct press on a glyph must always reach that exact pin.
func check_map() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(320, 568)
	var board := Board.new()
	board.size = Vector2(320, 518)
	root.add_child(board)
	board.inset_bottom = 251
	board.view.reduce_motion = true
	board.place_pressed.connect(func(id: String) -> void: tapped = id)
	var states := {}
	for p in board.city.places:
		states[p.id] = JobBoard.Status.AVAILABLE
	board.show_state(states, {}, "", 10)
	await process_frame
	check(board.view.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "the map keeps native pixel edges")
	check(not board.view.is_processing(), "reduced motion stops the animated layer")
	for zoom in MapCamera.STEPS:
		board.camera.zoom_level = zoom
		check(board.view._overview.visible == (zoom == 0.5) and board.view._full.visible == (zoom >= 1.0),
			"the right map is drawn at %s" % zoom)
		for id: String in board.markers:
			board.show_state(states, {}, id, 10)
			board.focus(id, true)
			var pin: PinButton = board.markers[id]
			var anchor := pin.position + PinButton.ANCHOR
			check(board.is_visible_on_map(id) and anchor.distance_to(board.camera.to_screen(pin.place.position)) < 0.8,
				"%s is aligned and clear of the sheet at %s" % [id, zoom])
			check(pin.tag_side != 0, "%s keeps its selected label at %s" % [id, zoom])
			tapped = ""
			for down in [true, false]:
				var event := InputEventMouseButton.new()
				event.button_index = MOUSE_BUTTON_LEFT
				event.position = anchor
				event.pressed = down
				root.push_input(event, true)
			check(tapped == id, "tapping %s at %s opened %s" % [id, zoom, tapped])
	board.queue_free()
	await process_frame
