extends SceneTree
## Renders previews of the map with the real job board, using the same
## MapBoard the Maps app uses: the whole city mid-game, and phone-sized views
## at three zoom levels. Needs a display (not --headless); on a server:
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
	var city: CityData = load("res://data/city/miami.tres")
	jobs = Catalog.load_jobs()
	var started := Time.get_ticks_usec()
	var baked := CityGenerator.bake(city)
	print("Baked %d blocks, %d windows, %d trees, %d boats in %d ms" % [baked.blocks.size(), baked.windows.size(),
		baked.trees.size(), baked.boats.size(), (Time.get_ticks_usec() - started) / 1000])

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
	await _shot(mid, 1500, Vector2(1000, 2000), Vector2(500, 1000), 1.0, "", OUT + "/map-overview.png", 1)

	# Just after the tutorial: Tide Pier selected, at three zooms.
	var fresh := GameState.new()
	var run2 := JobRunner.new(fresh, jobs, GameEvents.new(), func(_s: GameState) -> bool: return true)
	for id in ["tut_meet", "tut_pickup", "tut_sale"]:
		run2.start(id, 10)
		run2.settle(fresh.contracts[0].uid, 10)
	await _shot(fresh, 20, Vector2(390, 780), Vector2(400, 1080), 0.84, "tide_pier", OUT + "/map-phone.png")
	await _shot(fresh, 20, Vector2(390, 780), Vector2(380, 1060), 1.6, "tide_pier", OUT + "/map-phone-close.png")
	await _shot(mid, 1500, Vector2(390, 780), Vector2(700, 1000), 0.45, "club_azul", OUT + "/map-phone-far.png")
	await _shot(mid, 1500, Vector2(390, 780), Vector2(830, 1060), 2.6, "club_azul", OUT + "/map-phone-beach.png")
	quit()


func _shot(state: GameState, now: int, extent: Vector2, center: Vector2, zoom: float, selected: String,
		path: String, scale := 2) -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(extent * scale)
	vp.size_2d_override = Vector2i(extent)
	vp.size_2d_override_stretch = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var board: Control = Board.new()
	board.size = extent
	vp.add_child(board)
	await process_frame
	board.camera.min_zoom = 0.2
	board.camera.zoom_level = zoom
	board.camera.center = center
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
