extends SceneTree
## Renders previews of the map with the real job board, using the same
## MapBoard the Maps app uses: the whole city mid-game, phone-sized views at
## zooms from the overview to 2x by day and by night, and every place's building close
## up. Needs a display (not --headless); on a server:
##   xvfb-run godot --rendering-driver opengl3 --script res://tools/map_preview.gd
## Writes build/previews/map-*.png.

const OUT := "res://build/previews"
const Board = preload("res://game/map_board.gd")

var jobs := {}


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	EventCalendar.shared().enabled = false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	jobs = Catalog.load_jobs()

	# Mid-game, level 5: a car runs club supply, the den's split is running.
	var mid := GameState.new()
	mid.rep = 420
	mid.cash = 2380
	for flag in ["done:tut_meet", "done:tut_pickup", "done:tut_sale", "met_lio", "met_marco"]:
		mid.flags[flag] = true
	for id in ["stash_flat", "lockup", "car"]:
		var place: String = {"stash_flat": "stash_flat", "lockup": "lockup", "car": "sunset_motors"}[id]
		mid.add_asset(load("res://data/assets/%s.tres" % id), place)
	mid.stock = {"baggie": 14, "brick": 1}
	var run := JobRunner.new(mid, jobs, GameEvents.new(), func(_s: GameState) -> bool: return true)
	run.start("split_flat", 1000)
	run.start("club_supply", 1200)
	await _shot(mid, 1500, Vector2(1500, 805), Vector2(500, 1000), 0.25, "", OUT + "/map-overview.png", 1, 12.5)
	await _shot(mid, 1500, Vector2(1500, 805), Vector2(500, 1000), 0.25, "", OUT + "/map-overview-night.png", 1, 22.5)

	# Tide Pier after the tutorial, and Club Azul in the progressed game.
	var fresh := GameState.new()
	var run2 := JobRunner.new(fresh, jobs, GameEvents.new(), func(_s: GameState) -> bool: return true)
	for id in ["tut_meet", "tut_pickup", "tut_sale"]:
		run2.start(id, 10)
		run2.settle(fresh.contracts[0].uid, 10)
	await _shot(fresh, 20, Vector2(360, 800), Vector2(400, 1080), 0.5, "tide_pier", OUT + "/map-phone.png", 2, 12.5)
	await _shot(fresh, 20, Vector2(360, 800), Vector2(400, 1080), 0.5, "tide_pier", OUT + "/map-phone-golden.png", 2, 17.8)
	await _shot(fresh, 20, Vector2(360, 800), Vector2(400, 1080), 0.5, "tide_pier", OUT + "/map-phone-dusk.png", 2, 19.4)
	await _shot(fresh, 20, Vector2(360, 800), Vector2(400, 1080), 0.5, "tide_pier", OUT + "/map-phone-night.png", 2, 22.5)
	await _shot(fresh, 20, Vector2(360, 800), Vector2(400, 1080), 1.0, "tide_pier", OUT + "/map-phone-near.png", 2, 21.0)
	await _shot(fresh, 20, Vector2(360, 800), Vector2(380, 1060), 2.0, "tide_pier", OUT + "/map-phone-close.png", 2, 21.0)
	await _shot(mid, 1500, Vector2(360, 800), Vector2(700, 1000), 0.5, "club_azul", OUT + "/map-phone-far.png", 2, 18.0)
	await _shot(mid, 1500, Vector2(360, 800), Vector2(400, 1100), 0.25, "club_azul", OUT + "/map-phone-overview.png", 2, 22.5)
	await _shot(mid, 1500, Vector2(360, 800), Vector2(845, 1060), 2.0, "club_azul", OUT + "/map-phone-beach.png", 2, 22.5)
	await _places(12.5, OUT + "/map-places-day.png")
	await _places(22.5, OUT + "/map-places-night.png")
	run.events.free()
	run2.events.free()
	await process_frame
	quit()


## Every place's building close up (2x), four to a row, outlined as when selected.
func _places(hour: float, path: String) -> void:
	var city: CityData = load("res://data/city/miami.tres")
	var tile := 240
	var sheet := Image.create_empty(tile * 4, tile * ceili(city.places.size() / 4.0), false, Image.FORMAT_RGBA8)
	for i in city.places.size():
		var p: PlaceDef = city.places[i]
		var vp := SubViewport.new()
		vp.size = Vector2i(tile, tile)
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(vp)
		var camera := MapCamera.new()
		camera.view_size = Vector2(tile, tile)
		camera.projection = IsoCityView.projection()
		vp.add_child(camera)
		var view := IsoCityView.new()
		view.city = city
		view.camera = camera
		view.sync_loading = true
		view.reduce_motion = true
		camera.add_child(view)
		view.level = 10
		view.local_hour = hour
		view.focus_place = p.id
		camera.zoom_level = 2.0
		camera.center = IsoCityView.anchor(p) + Vector2(0, 15)
		view.show_zoom(2.0)
		for k in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		var shot := vp.get_texture().get_image()
		shot.convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(shot, Rect2i(0, 0, tile, tile), Vector2i((i % 4) * tile, (i / 4) * tile))
		vp.queue_free()
	sheet.save_png(ProjectSettings.globalize_path(path))
	print("Saved ", path)


## A picture of the map centred on a point in map units, at an hour of the day.
func _shot(state: GameState, now: int, extent: Vector2, center: Vector2, zoom: float, selected: String,
		path: String, scale := 2, hour := 12.0) -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(extent * scale)
	vp.size_2d_override = Vector2i(extent)
	vp.size_2d_override_stretch = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var board: Control = Board.new()
	board.size = extent
	vp.add_child(board)
	board.view.sync_loading = true
	board.view.local_hour = hour
	await process_frame
	board.camera.zoom_level = zoom
	board.camera.center = board.camera.projection * center
	var states := {}
	var progress := {}
	var related := {}
	for p in board.city.places:
		states[p.id] = JobBoard.pin(p.id, state, jobs, now)
		for c in state.contracts:
			if c.place == p.id:
				progress[p.id] = clampf(float(now - int(c.started)) / maxf(1.0, float(c.seconds)), 0.0, 1.0)
	if not selected.is_empty():
		related[board.city.place(selected).district] = true
	board.show_state(states, progress, selected, state.level(), related)
	for k in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(ProjectSettings.globalize_path(path))
	print("Saved ", path, "  labels: ", board.labels.shown.size())
	vp.queue_free()
