extends SceneTree
## Plays the phone headless with its real buttons, and checks the save store:
## restarts, an interrupted write, a first-playable save and the layout at
## three portrait sizes.
##   godot --headless --script res://tests/street_loop.gd

const Scene = preload("res://game/main.tscn")
## Canvas sizes: a 720 px phone at 3x, a 16:9 1080 px phone at 4x, a 1440 px phone at 5x.
const SIZES := [Vector2i(360, 640), Vector2i(390, 844), Vector2i(430, 932)]
var failed := 0
var checks := 0


func _initialize() -> void:
	call_deferred("_run")


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failed += 1
		printerr("FAIL: " + message)


func frames(n := 2) -> void:
	for k in n:
		await process_frame


func _run() -> void:
	EventCalendar.shared().utc_offset = 0
	var directory := "user://test-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var folders: Array[String] = [directory, directory.path_join("v1"), directory.path_join("bad"), directory.path_join("ui")]
	for folder in folders:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))

	# Save store: progress survives a restart, and an interrupted write falls back.
	EventCalendar.shared().enabled = false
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
	_write(folders[2].path_join("street-0.save"), {"version": 2, "cash": "lots"})
	var bad := SaveStore.new(folders[2])
	bad.load_state()
	check(bad.locked and not bad.save(GameState.new()), "an unreadable save locks instead of overwriting")

	# The phone, with its real buttons, on a Friday night before a bake sale.
	EventCalendar.shared().enabled = true
	var friday := Time.get_unix_time_from_datetime_string("2026-12-11T21:00:00")
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(360, 800)
	var ui = Scene.instantiate()
	ui.save_dir = folders[3]
	ui.now_override = friday
	ui.settings.reduce_motion = true
	root.add_child(ui)
	ui.set_setting("reduce_motion", true)
	await frames()
	check(ui.current == "home" and ui.home.icons.size() == 6, "the phone opens on the home screen with six apps")
	check(ui.home.icons["messages"].badge == 1 and ui.home.next_label.text == "Meet Lio at the Night Window",
		"one text waits, and the widget names the first stop")
	check(not ui.banner_text.is_empty(), "the first text arrives as a banner")
	ui.home.icons["maps"].pressed.emit()
	await frames()
	var maps = ui.apps["maps"]
	check(ui.current == "maps" and maps.selected == "night_window" and maps.action_button.text == "Meet Lio",
		"Maps opens on the first job at the Night Window")
	check(maps.board.markers["night_window"].visible and not maps.board.markers["tide_pier"].visible,
		"during the tutorial the map shows only the next stop")
	for k in 3:
		maps.action_button.pressed.emit()
		await frames(1)
	check(ui.state.cash == 45 and ui.state.count("baggie") == 0 and ui.state.flags.get("done:tut_sale", false),
		"real buttons finish the tutorial with a $45 sale")
	check(maps.selected == "tide_pier" and maps.action_button.text == "Start pickup", "the pier is suggested next")
	maps.action_button.pressed.emit()
	await frames(1)
	check(ui.state.cash == 15 and ui.state.contracts.size() == 1 and maps.clock_labels.size() == 1,
		"the pickup takes $30 up front and shows its countdown")
	maps.board.markers["palm_arcade"].pressed.emit()
	await frames(1)
	check(maps.selected == "palm_arcade" and maps.action_button == null, "a pin opens its place; the sale waits for stock")
	check(maps.route_button != null and maps.route_button.text.contains("Tide Pier"), "and offers the way to the pier")
	maps.route_button.pressed.emit()
	await frames(1)
	check(maps.selected == "tide_pier" and ui.state.contracts.size() == 1, "following it opens the pier without starting anything")
	ui.now_override = friday + 20
	ui.refresh()
	maps.board.markers["tide_pier"].pressed.emit()
	await frames(1)
	check(maps.action_button != null and maps.action_button.text == "Collect", "the pickup is ready to collect")
	maps.action_button.pressed.emit()
	await frames(1)
	check(ui.state.count("baggie") == 3 and ui.state.contracts.is_empty() and maps.notice.begins_with("Collected"),
		"collecting adds 3 baggies once")
	maps.board.markers["palm_arcade"].pressed.emit()
	await frames(1)
	check(maps.action_button != null and maps.action_button.text == "Start sale", "with stock, the arcade sale can start")

	# Back goes home; Stash shows the blocks.
	check(ui.back() and ui.current == "home", "back from Maps returns home")
	ui.home.icons["stash"].pressed.emit()
	await frames()
	var stash = ui.apps["stash"]
	check(stash.grid.cells.size() == 25 and stash.grid.cells[0].item == "baggie" and stash.grid.cells[0].count == 3,
		"a 5 by 5 grid with the 3 baggies in one block")
	check(stash.perk_buttons.is_empty(), "no perk points at level 1")
	ui.state.rep = 30
	ui.refresh()
	check(stash.perk_buttons.has("deep_pockets") and ui.home.icons["stash"].badge == 1, "level 2 brings a perk point")
	stash.perk_buttons["deep_pockets"].pressed.emit()
	await frames(1)
	check(ui.state.inventory.capacity(ui.state) == 30 and stash.grid.cells.size() == 30, "Deep Pockets adds a row to the grid")

	# Messages: a recommendation opens its pin, never the job; back returns to the chat.
	ui.go_home()
	ui.home.icons["messages"].pressed.emit()
	await frames()
	var messages = ui.apps["messages"]
	check(messages.rows.has("lio") and messages.rows.has("rosa"), "chats with Lio and Tía Rosa")
	messages.rows["lio"].pressed.emit()
	await frames()
	check(messages.thread == "lio" and Messenger.unread(ui.state, "lio") == 0, "opening a chat reads it")
	var chip: Button = messages.link_buttons[-1]
	var running: int = ui.state.contracts.size()
	chip.pressed.emit()
	await create_timer(0.6).timeout
	check(ui.current == "maps" and maps.selected == "tide_pier" and ui.state.contracts.size() == running,
		"Lio's recommendation opens the pier pin without starting the job")
	check(maps.board.is_visible_on_map("tide_pier"), "with the pin fully in view above the sheet")
	check(ui.back() and ui.current == "messages" and messages.thread == "lio", "back returns to the chat")
	check(ui.back() and messages.thread.is_empty(), "back again shows the chat list")
	check(ui.back() and ui.current == "home", "and once more goes home")

	# Maps -> a den you don't own -> its listing -> back to the map.
	ui.state.rep = 200
	ui.state.cash = 1000
	ui.follow("maps:stash_flat")
	await frames()
	check(maps.action_button != null and maps.action_button.text == "View listing", "an unowned den offers its listing")
	maps.action_button.pressed.emit()
	await frames()
	var estate = ui.apps["estate"]
	check(ui.current == "estate" and estate.highlight == "buy_stash_flat" and estate.buy_buttons.has("buy_stash_flat"),
		"Real Estate opens on that exact listing")
	check(ui.back() and ui.current == "maps" and maps.selected == "stash_flat", "back returns to the den on the map")
	ui.follow("estate:buy_stash_flat")
	await frames()
	estate.buy_buttons["buy_stash_flat"].pressed.emit()
	await frames()
	check(ui.state.cash == 400 and ui.state.contracts.any(func(c: Dictionary) -> bool: return c.job == "buy_stash_flat"),
		"buying pays $600 and starts the closing")
	ui.now_override = friday + 200
	ui.refresh()
	estate.buy_buttons["buy_stash_flat"].pressed.emit()
	await frames()
	check(ui.state.owns_def("stash_flat"), "collecting the keys gives you the flat")

	# Calendar and settings.
	ui.follow("calendar")
	await frames()
	check(ui.current == "calendar" and ui.apps["calendar"].cards.size() >= 3, "the calendar lists events")
	ui.open_app("settings")
	await frames()
	ui.apps["settings"].toggles["haptics"].button_pressed = false
	check(not ui.settings.haptics and FileAccess.file_exists(folders[3].path_join("settings.cfg")), "settings are saved")

	# Layout: the review's progressed save at three phone sizes.
	ui.go_home()
	ui.state.rep = 3600
	ui.state.cash = 25000
	for dimensions: Vector2i in SIZES:
		root.size = dimensions
		ui.size = Vector2(dimensions)
		await frames(3)
		for place in ["violet_yard", "tide_pier"]:
			ui.follow("maps:" + place)
			await create_timer(0.6).timeout
			var sheet: Rect2 = maps.sheet.get_global_rect()
			var indicator: Rect2 = ui.find_child("HomeIndicator", true, false).get_global_rect()
			var action: Control = maps.action_button if maps.action_button else maps.route_button
			check(sheet.end.x <= dimensions.x + 1 and sheet.position.x >= -1, "%s sheet fits the width at %s" % [place, dimensions])
			check(action != null and action.get_global_rect().end.y <= indicator.position.y + 1,
				"%s action stays above the home bar at %s" % [place, dimensions])
			check(indicator.end.y <= dimensions.y + 1, "home bar on screen at %s" % [dimensions])
			check(sheet.size.y <= maps.board.size.y * 0.5 + 2, "%s sheet covers at most half the map at %s" % [place, dimensions])
			check(maps.board.is_visible_on_map(place), "%s pin and name visible above the sheet at %s" % [place, dimensions])
	root.size = Vector2i(360, 800)
	ui.size = Vector2(360, 800)
	await frames(3)
	for id: String in maps.board.markers:
		var pin: Button = maps.board.markers[id]
		if pin.visible:
			check(pin.size.x >= 40 and pin.size.y >= 40, "target size for " + id)
	var before: Vector2 = maps.board.camera.center
	maps.board.camera.pan(Vector2(-80, 0))
	check(maps.board.camera.center.x > before.x, "dragging moves the map")
	check(not maps.board.labels.shown.is_empty(), "the map shows names")
	ui.follow("maps:tide_pier")
	await frames(3)
	var open_height: float = maps.sheet.size.y
	maps.fold(true)
	await frames(2)
	check(maps.collapsed and not maps.sheet_scroll.visible and maps.sheet.size.y < open_height and maps.action_button != null,
		"the sheet folds down to its button, giving the map more room")
	check(maps.board.is_visible_on_map("tide_pier"), "and the pin stays in view")
	maps.board.markers["palm_arcade"].pressed.emit()
	await frames(2)
	check(not maps.collapsed, "a new place opens the sheet again")
	ui.now_override = Time.get_unix_time_from_datetime_string("2026-10-30T12:00:00")
	ui.refresh()
	await frames(2)
	check(maps.board.markers["palm_arcade"].boosted and ui.wallpaper.season == "halloween",
		"during Halloween, boosted places get a gold ring and the wallpaper changes")

	# Every screen fits the width at each size, for a player well into the game.
	ui.now_override = friday
	ui.state.rep = 3600
	ui.state.cash = 25000
	ui.state.flags["met_marco"] = true
	ui.refresh()
	for dimensions: Vector2i in SIZES:
		root.size = dimensions
		ui.size = Vector2(dimensions)
		for screen in ["home", "maps", "messages", "thread", "calendar", "estate", "stash", "settings"]:
			if screen == "home":
				ui.go_home()
			elif screen == "thread":
				ui.follow("messages:lio")
			else:
				ui.open_app(screen)
				if screen == "messages" and not ui.apps["messages"].thread.is_empty():
					ui.back()
			await frames(3)
			var over := overflow(ui, float(dimensions.x))
			check(over.is_empty(), "%s fits the width at %s %s" % [screen, dimensions, over])
	root.size = Vector2i(360, 800)
	ui.size = Vector2(360, 800)

	# Starting over.
	ui.reset_progress()
	await frames()
	check(ui.current == "home" and ui.state.cash == 0 and ui.state.inbox.size() == 1, "reset starts a new game with Lio's first text")
	ui.queue_free()
	events.free()
	await frames()
	for folder in folders:
		for nm in DirAccess.get_files_at(folder):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(folder.path_join(nm)))
	folders.reverse()
	for folder in folders:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(folder))
	print("%d checks, %d failed" % [checks, failed])
	quit(1 if failed else 0)


## Visible controls that poke past either side of a screen this wide. The
## map is skipped: its pins and names may sit off screen.
func overflow(node: Node, width: float) -> Array[String]:
	var out: Array[String] = []
	for child in node.get_children():
		var script: Script = child.get_script()
		if script != null and script.resource_path == "res://game/map_board.gd":
			continue
		if child is Control:
			var c := child as Control
			if not c.is_visible_in_tree():
				continue
			var r := c.get_global_rect()
			if r.size.x > 0.5 and (r.position.x < -1.0 or r.end.x > width + 1.0):
				out.append("%s %s" % [c.name, r])
				continue
		out.append_array(overflow(child, width))
	return out


func _write(path: String, record: Dictionary) -> void:
	var payload := JSON.stringify(record)
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"payload": payload, "hash": payload.sha256_text()}))
	f.close()
