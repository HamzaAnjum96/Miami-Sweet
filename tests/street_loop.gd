extends SceneTree
## Plays the main screen headless with its real buttons, and checks the save
## store: restarts, an interrupted write, a first-playable save and layouts.
##   godot --headless --script res://tests/street_loop.gd

const Scene = preload("res://game/main.tscn")
var failed := 0
var checks := 0


func _initialize() -> void:
	call_deferred("_run")


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failed += 1
		printerr("FAIL: " + message)


func _run() -> void:
	var directory := "user://test-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var folders: Array[String] = [directory, directory.path_join("v1"), directory.path_join("bad"), directory.path_join("ui")]
	for folder in folders:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))

	# Save store: progress survives a restart, and an interrupted write falls back.
	var catalog := Catalog.load_jobs()
	var events := GameEvents.new()
	var store := SaveStore.new(directory)
	var state := store.load_state()
	check(state.cash == 0 and not store.locked, "fresh save")
	var run := JobRunner.new(state, catalog, events, store.save)
	for id in ["tut_meet", "tut_pickup"]:
		run.start(id, 100)
		run.settle(state.contracts[0].uid, 100)
	check(SaveStore.new(directory).load_state().count("baggie") == 1, "progress survives a restart")
	var file := FileAccess.open(directory.path_join("street-%d.save" % store.slot), FileAccess.WRITE)
	file.store_string("interrupted")
	file.close()
	var reopened := SaveStore.new(directory)
	var recovered := reopened.load_state()
	check(not reopened.locked and recovered.flags.get("done:tut_meet", false) and recovered.count("baggie") == 0,
		"an interrupted write falls back to the previous save")

	# A save from the first playable, mid-pickup, opens with its quoted reward.
	var v1 := {"version": 1, "revision": 4, "tutorial": 3, "cash": 45, "baggies": 0, "bricks": 0,
		"jobs_done": 1, "receipt": "", "active": {"id": "pickup", "level": 1, "due": 1016,
		"seconds": 16, "cash": 12, "baggies": 2, "bricks": 0}}
	_write(folders[1].path_join("street-0.save"), v1)
	var old_store := SaveStore.new(folders[1])
	var old := old_store.load_state()
	check(old.cash == 45 and old.contracts.size() == 1 and old.contracts[0].job == "pier_pickup",
		"a first-playable save opens with its running pickup")
	var old_run := JobRunner.new(old, catalog, events, old_store.save)
	check(not old_run.settle(old.contracts[0].uid, 1016).is_empty() and old.cash == 57 and old.count("baggie") == 2,
		"and pays the quoted $12 and 2 baggies")
	check(int(SaveStore.new(folders[1]).load_state().to_dict().version) == GameState.VERSION, "it is saved back as version 2")

	# Unreadable saves are kept, and nothing is overwritten.
	_write(folders[2].path_join("street-0.save"), {"version": 2, "cash": "lots"})
	var bad := SaveStore.new(folders[2])
	bad.load_state()
	check(bad.locked and not bad.save(GameState.new()), "an unreadable save locks instead of overwriting")

	# The main screen with its real buttons.
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(360, 640)
	var ui = Scene.instantiate()
	ui.save_dir = folders[3]
	ui.now_override = 1000
	root.add_child(ui)
	await process_frame
	await process_frame
	check(ui.selected == "night_window" and ui.action_button != null and ui.action_button.text == "Meet Lio",
		"the first job waits at the Night Window")
	check(ui.board.markers["night_window"].visible and not ui.board.markers["tide_pier"].visible,
		"during the tutorial the map shows only the next stop")
	for k in 3:
		ui.action_button.pressed.emit()
		await process_frame
	check(ui.state.cash == 45 and ui.state.count("baggie") == 0 and ui.state.flags.get("done:tut_sale", false),
		"real buttons finish the tutorial with a $45 sale")
	check(ui.selected == "tide_pier" and ui.action_button.text == "Start pickup", "the pier is suggested next")
	ui.action_button.pressed.emit()
	await process_frame
	check(ui.state.cash == 15 and ui.state.contracts.size() == 1 and ui.clock_labels.size() == 1,
		"the pickup takes $30 up front and shows its countdown")
	ui.board.markers["palm_arcade"].pressed.emit()
	await process_frame
	check(ui.selected == "palm_arcade" and ui.action_button == null, "a pin opens its place; the sale waits for stock")
	ui.now_override = 1020
	ui.board.markers["tide_pier"].pressed.emit()
	await process_frame
	check(ui.action_button != null and ui.action_button.text == "Collect", "the pickup is ready to collect")
	ui.action_button.pressed.emit()
	await process_frame
	check(ui.state.count("baggie") == 3 and ui.state.contracts.is_empty() and ui.notice.begins_with("Collected"),
		"collecting adds 3 baggies once")
	ui.board.markers["palm_arcade"].pressed.emit()
	await process_frame
	check(ui.action_button != null and ui.action_button.text == "Start sale", "with stock, the arcade sale can start")
	check(ui.nav_buttons["inventory"].text == "Inventory  1/25", "the tab shows blocks used")
	ui.nav_buttons["inventory"].pressed.emit()
	check(ui.inventory.visible and not ui.board.visible, "inventory from normal navigation")
	check(ui.inventory_grid.cells.size() == 25 and ui.inventory_grid.cells[0].item == "baggie"
		and ui.inventory_grid.cells[0].count == 3, "a 5 by 5 grid with the 3 baggies in one block")
	check(ui.perk_buttons.is_empty(), "no perk points at level 1")
	ui.state.rep = 30
	ui._refresh()
	check(ui.perk_buttons.has("deep_pockets") and ui.level_label.text.ends_with("1 perk point"),
		"level 2 brings a perk point")
	ui.perk_buttons["deep_pockets"].pressed.emit()
	await process_frame
	check(ui.state.inventory.capacity(ui.state) == 30 and ui.inventory_grid.cells.size() == 30
		and ui.nav_buttons["inventory"].text == "Inventory  1/30", "Deep Pockets adds a row to the grid")
	check(ui.perk_buttons.is_empty(), "the point is spent")
	ui._show_credits()
	check(ui.credits.visible, "licences screen can open")
	ui.credits.hide()
	ui.nav_buttons["map"].pressed.emit()
	for id: String in ui.board.markers:
		var pin: Button = ui.board.markers[id]
		if pin.visible:
			check(pin.size.x >= 48 and pin.size.y >= 48, "target size for " + id)
	var before: Vector2 = ui.board.camera.center
	ui.board.camera.pan(Vector2(-80, 0))
	check(ui.board.camera.center.x > before.x, "dragging moves the map")
	for dimensions in [Vector2i(320, 568), Vector2i(360, 640), Vector2i(390, 780)]:
		root.size = dimensions
		ui.size = Vector2(dimensions)
		await process_frame
		await process_frame
		var panel_rect: Rect2 = ui.card.get_global_rect()
		var board_rect: Rect2 = ui.board.get_global_rect()
		check(board_rect.end.y <= panel_rect.position.y + 3 and board_rect.size.y >= 140, "map sits above the job card")
		check(panel_rect.end.x <= dimensions.x + 1 and panel_rect.end.y + 48 <= dimensions.y + 1, "controls fit the phone viewport")
		print(dimensions, " map ", board_rect, "; job card ", panel_rect)
	ui.queue_free()
	events.free()
	await process_frame
	for folder in folders:
		for nm in DirAccess.get_files_at(folder):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(folder.path_join(nm)))
	folders.reverse()
	for folder in folders:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(folder))
	print("%d checks, %d failed" % [checks, failed])
	quit(1 if failed else 0)


func _write(path: String, record: Dictionary) -> void:
	var payload := JSON.stringify(record)
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"payload": payload, "hash": payload.sha256_text()}))
	f.close()
