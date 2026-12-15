extends SceneTree
## Plays the phone headless with its real buttons, and checks the save store:
## restarts, an interrupted write, a first-playable save and the layout at
## three portrait sizes.
##   godot --headless --script res://tests/street_loop.gd

const Scene = preload("res://game/main.tscn")
## Canvas sizes: a 720 px phone at 3x, a 16:9 1080 px phone at 4x, a 1440 px phone at 5x.
const SIZES := [Vector2i(360, 640), Vector2i(390, 844), Vector2i(430, 932)]
const StreetStyle = preload("res://game/skin.gd")
var failed := 0
var checks := 0


func _initialize() -> void:
	call_deferred("_run")


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failed += 1
		printerr("FAIL: " + message)


## The place pictures are cut from the map by tools/iso/pictures.js (checked against it by
## tools/iso/check.js). Here: every place and listing has them, and Real Estate follows the clock.
func _place_pictures(catalog: Dictionary) -> void:
	var city: CityData = load("res://data/city/miami.tres")
	var icons := 0
	for place: PlaceDef in city.places:
		var tex: Texture2D = load("res://assets/pixel/map_places/%s.png" % place.id)
		if tex and tex.get_size() == Vector2(64, 64):
			icons += 1
	check(icons == city.places.size(), "every place has a 64 x 64 icon cut from the map")
	var listed := 0
	var lit := 0
	for job: Job in catalog.values():
		if not job is AcquireJob or (job as AcquireJob).asset.kind == AssetDef.Kind.VEHICLE:
			continue
		var asset := (job as AcquireJob).asset
		listed += 1
		var times := asset.listing_times
		if times.size() == 4 and times.all(func(t: Texture2D) -> bool: return t != null and t.get_size() == Vector2(360, 122)) \
				and asset.listing_art == times[0] and times[3].resource_path.ends_with("%s_night.png" % job.place):
			lit += 1
	check(listed == 5 and lit == listed, "every Real Estate listing has its street at the map's four times of day")
	var flat: AssetDef = (catalog["buy_stash_flat"] as AcquireJob).asset
	var Estate = load("res://game/phone/estate_app.gd")
	check(Estate.listing_picture(flat, 13.0) == flat.listing_times[0] and Estate.listing_picture(flat, 17.8) == flat.listing_times[1]
		and Estate.listing_picture(flat, 19.5) == flat.listing_times[2] and Estate.listing_picture(flat, 23.5) == flat.listing_times[3]
		and Estate.listing_picture(flat, 3.0) == flat.listing_times[3], "a listing shows the light the map has at that hour")


func frames(n := 2) -> void:
	for k in n:
		await process_frame


func _run() -> void:
	EventCalendar.shared().utc_offset = 0
	for example: Array in [[999, "$999"], [1_000, "$1K"], [1_250, "$1.2K"], [999_999, "$999.9K"],
			[1_000_000, "$1M"], [1_250_000, "$1.2M"], [1_250_000_000, "$1.2B"],
			[1_250_000_000_000, "$1.2T"], [-1_250_000, "-$1.2M"],
			[-9_223_372_036_854_775_807 - 1, "-$9.2Qi"]]:
		check(Ledger.compact_money(example[0]) == example[1], "compact cash formats " + str(example[0]))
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
	for id in ["tut_meet", "lio_catch_up"]:
		run.start(id, 100)
		run.settle(state.contracts[0].uid, int(state.contracts[0].due))
	check(SaveStore.new(directory).load_state().cash == 30, "progress survives a restart")
	var file := FileAccess.open(directory.path_join("street-%d.save" % store.slot), FileAccess.WRITE)
	file.store_string("interrupted")
	file.close()
	var reopened := SaveStore.new(directory)
	var recovered := reopened.load_state()
	check(not reopened.locked and recovered.flags.get("done:tut_meet", false) and recovered.cash == 0,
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
	check(int(SaveStore.new(folders[1]).load_state().to_dict().version) == GameState.VERSION, "it is written with the current schema")
	_write(folders[2].path_join("street-0.save"), {"version": 2, "cash": "lots"})
	var bad := SaveStore.new(folders[2])
	bad.load_state()
	check(bad.locked and not bad.save(GameState.new()), "an unreadable save locks instead of overwriting")

	_place_pictures(catalog)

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
	check(ui.home.cash_label.text == "$0" and not ui.home.cash_exact_label.is_visible_in_tree(),
		"a small balance needs only the main cash figure")
	check(not ui.wallpaper.is_processing(), "Reduce motion stills the wallpaper")
	ui.set_setting("reduce_motion", false)
	check(ui.wallpaper.is_processing(), "the wallpaper animates on the launcher")
	check(ui.home.icons["messages"].badge == 1 and ui.home.next_label.text == "Meet Lio at the Night Window",
		"one text waits, and the widget names the first stop")
	check(not ui.banner_text.is_empty(), "the first text arrives as a banner")
	ui.home.icons["maps"].pressed.emit()
	await frames()
	var maps = ui.apps["maps"]
	check(not ui.wallpaper.is_processing(), "the wallpaper stops while an app covers it")
	ui.set_setting("reduce_motion", true)
	check(maps.board.view.reduce_motion and maps.board.view.local_hour == 21, "the map uses local light with motion off")
	check(ui.current == "maps" and maps.selected.is_empty() and maps.action_button == null and not maps.sheet.visible
		and maps.board.guide_place == "night_window", "the opening starts with the cue on the map")
	check(not ui._banner.visible, "entering Maps clears the duplicate tutorial popup")
	check(maps.board.markers["night_window"].visible and maps.board.markers["tide_pier"].visible,
		"regular trade pins stay available beside the tutorial cue")
	await create_timer(0.4).timeout
	maps.board.markers["tide_pier"].pressed.emit()
	await frames()
	check(maps.selected == "tide_pier" and maps.board.guide_place == "night_window" and ui.state.contracts.is_empty(),
		"players can inspect other work with the tutorial cue still on its own stop")
	await _check_roaming(maps)
	maps.board.focus("dairy_farm", true)
	await frames()
	var night_arrow: EdgeArrow = maps.board.arrows["night_window"]
	var night_pin: PinButton = maps.board.markers["night_window"]
	check(night_arrow.visible and night_arrow.guided and not night_pin.guided,
		"an off-screen tutorial stop has one map edge arrow")
	var point := night_arrow.get_global_rect().get_center()
	for down in [true, false]:
		var tap := InputEventMouseButton.new()
		tap.button_index = MOUSE_BUTTON_LEFT
		tap.position = point
		tap.pressed = down
		root.push_input(tap, true)
	await frames()
	check(maps.selected == "night_window" and maps.action_button != null and maps.action_button.text == "Meet Lio",
		"tapping the arrow opens the exact opening action")
	check(night_pin.guided and not night_arrow.visible and not night_pin.is_processing(),
		"Reduce Motion keeps the on-screen guide static")
	ui.set_setting("reduce_motion", false)
	maps.refresh(ui.now())
	check(night_pin.is_processing(), "the highlighted pin pulses with motion enabled")
	ui.set_setting("reduce_motion", true)
	maps.refresh(ui.now())
	check(maps.sheet_content.get_node_or_null("PlaceRail") == null,
		"the tutorial uses the map for navigation between shops")
	var aim: Vector2 = maps.board.camera.center
	maps.action_button.pressed.emit()
	await frames(1)
	check(ui.state.flags.get("done:tut_meet", false) and maps.selected == "night_window" and maps.board.camera.center == aim,
		"meeting Lio leaves the map where it is")
	check(maps.action_button.text == "Run the sale" and maps.focus_job == "lio_catch_up",
		"Lio's own sale is the next thing at the Night Window")
	check(not ui._banner.visible, "the next tutorial text is saved without another Maps popup")
	maps.action_button.pressed.emit()
	await frames(1)
	check(ui.state.contracts.size() == 1 and ui.state.cash == 0 and ui.state.stock.is_empty(),
		"Lio's sale runs with nothing of the player's own")
	ui.now_override = friday + 60
	await frames()
	check(maps.action_button != null and maps.action_button.text == "Collect", "after a minute it can be collected")
	maps.action_button.pressed.emit()
	await frames(1)
	check(ui.state.cash == 30 and ui.state.contracts.is_empty(), "Lio's sale pays $30")
	check(maps.selected == "night_window" and maps.notice.begins_with("Collected")
		and not night_pin.guided and maps.board.guide_place == "tide_pier"
		and maps.sheet_content.get_node_or_null("NextStopTitle") == null,
		"collection keeps the receipt at the Night Window and moves the cue to Tide Pier")
	ui.state.cash = 0
	maps.refresh(ui.now())
	check(maps.board.guide_place == "night_window" and ui.tutorial_lead().job == "lio_catch_up"
		and maps.sheet_content.get_node_or_null("NextStopTitle") == null,
		"the map cue leads to paid work when the suggested pickup is unaffordable")
	ui.state.cash = 30
	maps.refresh(ui.now())
	var pier_arrow: EdgeArrow = maps.board.arrows["tide_pier"]
	var pier_pin: PinButton = maps.board.markers["tide_pier"]
	check(pier_arrow.visible != pier_pin.guided, "the pier has one visible tutorial cue")
	if pier_arrow.visible:
		pier_arrow.pressed.emit()
	else:
		pier_pin.pressed.emit()
	await frames(1)
	check(maps.selected == "tide_pier" and maps.action_button.text == "Start pickup", "the pier is suggested next")
	maps.action_button.pressed.emit()
	await frames(1)
	check(ui.state.cash == 0 and ui.state.contracts.size() == 1 and maps.clock_labels.size() == 1,
		"the pickup takes Lio's $30 up front and shows its countdown")
	maps.fold(true)
	ui.now_override = friday + 61
	await frames()
	var timer := maps.action_box.get_child(0) as PanelContainer
	check(timer != null and timer.name == "RunningJobStatus" and timer.is_visible_in_tree() and maps.action_button == null
		and maps.clock_labels.values()[0].text.ends_with("19 sec"),
		"the running status counts down while the drawer is folded")
	ui.go_home()
	ui.now_override = friday + 62
	await frames()
	check(ui.home.next_label.text.ends_with("18 sec"), "Home counts down in place")
	ui.home.icons["stash"].pressed.emit()
	ui.now_override = friday + 63
	await frames()
	var pending: Button = ui.apps["stash"].job_buttons.values()[0]
	check(pending.text.ends_with("17 sec"), "Stash counts down without reopening")
	pending.pressed.emit()
	await frames()
	check(maps.focus_job == "pier_pickup" and ui.state.contracts.size() == 1, "Stash opens the exact contract")
	ui.go_home()
	ui.home.next_button.pressed.emit()
	await frames()
	check(maps.focus_job == "pier_pickup", "Home opens the exact contract")
	maps.board.markers["palm_arcade"].pressed.emit()
	await frames(1)
	check(maps.selected == "palm_arcade" and maps.action_button == null, "a pin opens its place; the sale waits for stock")
	maps.actions_button.pressed.emit()
	await frames(1)
	check(maps.route_button != null and maps.route_button.text.contains("Tide Pier"), "Actions can show stock help from the pier")
	maps.route_button.pressed.emit()
	await frames(1)
	check(maps.selected == "tide_pier" and ui.state.contracts.size() == 1, "following it opens the pier without starting anything")
	maps.fold(true)
	ui.now_override = friday + 80
	await frames()
	check(maps.collapsed and ui.home.icons["maps"].badge == 1, "a due job updates the badge and stays folded")
	check(maps.action_button != null and maps.action_button.text == "Collect", "the pickup is ready to collect")
	var pickup_uid: String = ui.state.contracts[0].uid
	ui.go_home()
	maps.reset()
	ui.home.icons["maps"].pressed.emit()
	await frames()
	check(maps.selected == "tide_pier" and maps.showing_contract(pickup_uid)
		and maps.action_button != null and maps.action_button.text == "Collect",
		"reopening Maps resumes the exact ready contract while the tutorial is active")
	maps.action_button.pressed.emit()
	await frames(1)
	check(ui.state.count("baggie") == 3 and ui.state.contracts.is_empty() and maps.notice.begins_with("Collected"),
		"collecting adds 3 baggies once")
	check(maps.selected == "tide_pier" and maps.board.guide_place == "palm_arcade",
		"the tutorial cue advances to Palm Arcade without a trip or a drawer link")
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
	var flat_price := estate.cards["buy_stash_flat"].find_child("ListingPrice", true, false) as Label
	check(estate.buy_buttons["buy_stash_flat"].text == "Buy" and flat_price != null and flat_price.text == "$600",
		"a listing shows its price beside a verb-only purchase action")
	estate.buy_buttons["buy_stash_flat"].pressed.emit()
	await frames()
	check(ui.state.cash == 400 and ui.state.contracts.any(func(c: Dictionary) -> bool: return c.job == "buy_stash_flat"),
		"buying pays $600 and starts the closing")
	ui.now_override = friday + 200
	ui.refresh()
	estate.buy_buttons["buy_stash_flat"].pressed.emit()
	await frames()
	check(ui.state.owns_def("stash_flat"), "collecting the keys gives you the flat")
	ui.follow("maps:stash_flat:split_flat")
	await frames()
	var slots = maps.sheet_content.get_node_or_null("DenSlots")
	check(slots != null and slots.text == "Production site  ·  Free", "owned production site shows availability")
	ui.state.stock["brick"] = 1
	check(ui.start_job("split_flat").is_empty(), "den work starts in the flat")
	await frames()
	slots = maps.sheet_content.get_node_or_null("DenSlots")
	check(slots != null and slots.text == "Production site  ·  1 active", "running job occupies the production site")
	ui.now_override += int(ui.catalog["split_flat"].seconds)
	check(not ui.collect(ui.state.contracts[0].uid).is_empty(), "collect the split to release the production site")
	ui.state.stock["baggie"] = 0
	ui.state.rep = GameState.LEVELS[4]
	ui.follow("maps:sunset_motors:buy_car")
	await frames()
	maps.actions_button.pressed.emit()
	await frames()
	check(maps.route_button != null, "the car offers a route when you need a garage")
	if maps.route_button:
		maps.route_button.pressed.emit()
		await frames()
		check(ui.current == "estate" and estate.highlight == "buy_lockup", "car route opens the garage listing")

	# Calendar and settings.
	ui.follow("calendar")
	await frames()
	check(ui.current == "calendar" and ui.apps["calendar"].cards.size() >= 3, "the calendar lists events")
	ui.open_app("settings")
	await frames()
	var settings = ui.apps["settings"]
	settings.toggles["haptics"].button_pressed = false
	check(not ui.settings.haptics and settings._readouts["haptics"].text == "OFF"
		and FileAccess.file_exists(folders[3].path_join("settings.cfg")), "settings are saved and the switch shows its new state")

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
			var action: Control = maps.action_button if maps.action_button else maps.actions_button
			check(sheet.end.x <= dimensions.x + 1 and sheet.position.x >= -1, "%s sheet fits the width at %s" % [place, dimensions])
			check(action != null and action.visible and action.get_global_rect().end.y <= indicator.position.y + 1,
				"%s action stays above the home bar at %s" % [place, dimensions])
			check(indicator.end.y <= dimensions.y + 1, "home bar on screen at %s" % [dimensions])
			check(sheet.size.y <= maps.board.size.y * 0.5 + 2, "%s sheet covers at most half the map at %s" % [place, dimensions])
			check(maps.board.is_visible_on_map(place), "%s pin and name visible above the sheet at %s" % [place, dimensions])
		ui.follow("estate:buy_warehouse")
		await frames(3)
		var listing: Control = estate.cards["buy_warehouse"]
		var buying: Control = estate.buy_buttons["buy_warehouse"]
		check(listing.get_global_rect().end.x <= dimensions.x and buying.get_global_rect().end.x <= dimensions.x,
			"the longest property title and its actions fit at %s" % dimensions)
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
	check(maps.collapsed and not maps.sheet_content.visible and maps.sheet.size.y < open_height and maps.action_button != null,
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
	check(maps.board.view.local_hour == 12, "map lighting follows a change to noon")

	# A running deal must survive the end of the promotion. A new offer
	# must update even if the player never navigates away or taps early.
	var end := Time.get_unix_time_from_datetime_string("2026-11-02T00:00:00")
	ui.now_override = end - 1
	ui.follow("maps:tide_pier:pier_pickup")
	await frames()
	check(maps.sheet_content.find_child("EventChip", true, false) != null, "the live offer has its event")
	var old_cash: int = ui.state.cash
	ui.now_override = end
	maps.action_button.pressed.emit()
	check(ui.state.cash == old_cash and ui.state.contracts.is_empty() and maps.notice.contains("Offer changed"),
		"a tap across the cutoff cannot spend against changed terms")
	await frames()
	check(not maps.board.markers["tide_pier"].boosted and maps.sheet_content.find_child("EventChip", true, false) == null,
		"the ring and on-screen offer expire together")
	ui.now_override = end - 1
	await frames()
	maps.action_button.pressed.emit()
	var contract: Dictionary = ui.state.contracts[0]
	ui.now_override = end
	await frames()
	check(int(contract.seconds) == 15 and maps.sheet_content.find_child("EventChip", true, false) != null
		and not maps.board.markers["tide_pier"].boosted, "only the started job retains its Halloween terms")
	check(ui.home.icons["calendar"].day == 2 and ui.wallpaper.season.is_empty(), "midnight updates date and wallpaper")

	# The next Saturday event starts while its contact's chat is open.
	ui.now_override = Time.get_unix_time_from_datetime_string("2026-12-12T09:59:59")
	ui.follow("messages:rosa")
	await frames()
	var links_before: int = messages.link_buttons.size()
	ui.now_override += 1
	await frames()
	check(messages.link_buttons.size() == links_before + 1 and Messenger.unread(ui.state, "rosa") == 0,
		"a timed text appears and is read in the open chat")
	check(ui.home.icons["messages"].badge == Messenger.unread(ui.state), "the unread badge agrees with the chat")
	ui.open_app("calendar")
	await frames()
	var first_card: String = ui.apps["calendar"].cards[0].name
	ui.now_override += 10 * 3600
	await frames()
	check(first_card != ui.apps["calendar"].cards[0].name and not ui.home.icons["calendar"].dot,
		"Calendar drops the expired event while open")

	# Reopen a progressed save. The very first deep link arrives before
	# Maps has laid out its sheet or computed the camera's zoom.
	ui.state.cash = 25000
	ui.state.rep = 3600
	ui.state.revision += 1
	check(ui.store.save(ui.state), "the progressed phone fixture saves")
	ui.queue_free()
	await frames()
	for dimensions: Vector2i in SIZES:
		root.size = dimensions
		ui = Scene.instantiate()
		ui.save_dir = folders[3]
		ui.now_override = Time.get_unix_time_from_datetime_string("2026-10-30T12:00:00")
		root.add_child(ui)
		await frames(4)
		check(ui.home.event_button.visible and ui.home.icons["calendar"].dot and ui.state.cash == 25000,
			"the saved launcher shows the live event at %s" % dimensions)
		for icon: AppIcon in ui.home.icons.values():
			check(ui.home.get_global_rect().encloses(icon.get_global_rect()) and icon.size.x >= 48 and icon.size.y >= 48,
				"%s remains reachable at %s" % [icon.title, dimensions])
		ui.follow("maps:violet_yard")
		await frames(4)
		maps = ui.apps["maps"]
		check(ui.state.flags.get(Guide.seen_flag("violet_yard"), false), "opening a place in Maps counts as having looked at it")
		var marker: Rect2 = maps.board.markers["violet_yard"].get_global_rect()
		check(maps.board.is_visible_on_map("violet_yard") and marker.end.y <= maps.sheet.get_global_rect().position.y,
			"first open keeps the entire Violet Yard pin above the sheet at %s" % dimensions)
		ui.go_home()
		for id: String in ui.home.icons:
			ui.home.icons[id].pressed.emit()
			await frames()
			check(ui.current == id and ui.apps[id].visible, "%s opens from the saved launcher at %s" % [id, dimensions])
			ui.go_home()
		if dimensions != SIZES[-1]:
			ui.queue_free()
			await frames()

	# A post-tutorial sweet routes to its own pickup and appears in Stash.
	ui.state.contracts.clear()
	ui.follow("maps:halo_lobby:halo_taffy")
	await frames()
	maps.actions_button.pressed.emit()
	await frames()
	check(maps.route_button != null and maps.route_button.text == "Get taffy packs at Tide Pier",
		"the taffy sale points to the missing stock")
	if maps.route_button:
		var wallet: int = ui.state.cash
		maps.route_button.pressed.emit()
		await frames()
		check(maps.selected == "tide_pier" and maps.focus_job == "pier_taffy" and ui.state.cash == wallet,
			"following the route previews the exact pickup without buying it")
	check(ui.start_job("pier_taffy").is_empty(), "taffy pickup starts")
	ui.now_override += 25
	check(not ui.collect(ui.state.contracts[0].uid).is_empty(), "taffy pickup collects")
	ui.open_app("stash")
	await frames()
	var taffy_summary: Label = ui.apps["stash"].find_child("Stock_taffy", true, false)
	check(taffy_summary != null and taffy_summary.text == "3 taffy packs", "Stash identifies the taffy")

	# Every screen fits the width at each size, for a player well into the game.
	ui.now_override = friday
	ui.state.rep = 3600
	ui.state.cash = 25000
	ui.state.flags["met_marco"] = true
	ui.state.stock["taffy"] = 3
	ui.refresh()
	for large in [false, true]:
		ui.set_setting("large_text", large)
		await _check_widths(ui, large)
	ui.set_setting("large_text", false)
	check(StreetStyle.text_scale == 1.0, "Large text turns off again")
	await _check_ticket(ui, friday)
	ui.go_home()
	ui.set_setting("reduce_motion", false)
	ui.follow("messages:lio")
	await create_timer(0.4).timeout
	var notified_chat = ui.apps["messages"]
	var latest_text: Control = notified_chat._content.get_child(-1)
	check(ui.current == "messages" and latest_text.get_global_rect().end.y <= notified_chat._scroll.get_global_rect().end.y + 1.0,
		"a notification deep link reveals the latest message after the transition")
	ui.set_setting("reduce_motion", true)
	await _check_active_jobs(ui, friday)
	root.size = Vector2i(360, 800)
	ui.size = Vector2(360, 800)

	# Starting over.
	ui.reset_progress()
	await frames()
	check(ui.current == "home" and ui.state.cash == 0 and ui.state.inbox.size() == 1, "reset starts a new game with Lio's first text")

	# Testing: the jump to the endgame, from that new game.
	ui.open_app("settings")
	await frames()
	var jump := ui.apps["settings"].find_child("JumpToEndgame", true, false) as Button
	check(jump != null and jump.is_visible_in_tree(), "debug builds show the jump to the endgame in Settings")
	ui.jump_to_endgame()
	await frames()
	var late: GameState = ui.state
	check(ui.current == "home" and late.level() == GameState.LEVELS.size() and late.cash >= 50000,
		"the jump lands on the home screen at level 10 with money to spend")
	check(["stash_flat", "lockup", "safe_house", "body_shop", "car", "van"].all(func(a: String) -> bool: return late.owns_def(a))
		and not late.owns_def("warehouse"), "with the property and vehicles from before level 10, and the warehouse still for sale")
	check(late.flags.get("done:round_hotel", false) and late.flags.get("target:hotel_round", false)
		and not late.flags.get("done:table_brief", false), "earlier missions and targets are done, and level 10's work is open")
	check(Inventory.shared().blocks(late, late.stock) <= Inventory.shared().capacity(late) and late.count("taffy") > 0,
		"the stock fits in Stash")
	var lio_texts := late.inbox.filter(func(m: Dictionary) -> bool: return m.contact == "lio")
	check(lio_texts.size() == 2 and lio_texts[-1].link == "maps:starling_estate:table_brief",
		"Lio texts only her endgame lead, Rosa's Big Table, without a flood of old news")
	check(SaveStore.new(ui.save_dir).load_state().level() == GameState.LEVELS.size(), "and the jump is saved")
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


## Every screen fits the width at each size, with or without Large text.
func _check_widths(ui: Control, large: bool) -> void:
	var body: Label = StreetStyle.label("Sample", 14)
	var reading := body.get_theme_font("font") as FontVariation
	check(reading != null and reading.base_font == StreetStyle.PIXEL and ThemeDB.get_default_theme().default_font.base_font == StreetStyle.PIXEL,
		"reading text and the default font use the pixel face")
	check(body.get_theme_font_size("font_size") == (StreetStyle.LARGE_BODY_SIZE if large else StreetStyle.BODY_SIZE),
		"reading text is 8, and Large text doubles it to 16")
	body.free()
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
			check(over.is_empty(), "%s fits the width at %s%s %s" % [screen, dimensions, " with Large text" if large else "", over])
			if screen == "thread":
				var chat = ui.apps["messages"]
				var latest: Control = chat._content.get_child(-1)
				check(latest.get_global_rect().end.y <= chat._scroll.get_global_rect().end.y + 1.0,
					"the thread opens to its latest message after wrapping at %s" % dimensions)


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


func _check_roaming(maps) -> void:
	var point := Vector2(80, 150)
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.position = point
	press.pressed = true
	var before: Vector2 = maps.board.camera.center
	maps.board._gui_input(press)
	var motion := InputEventMouseMotion.new()
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	motion.relative = Vector2(-22, 0)
	motion.position = point + motion.relative
	maps.board._gui_input(motion)
	var release := press.duplicate() as InputEventMouseButton
	release.position = motion.position
	release.pressed = false
	maps.board._gui_input(release)
	check(maps.selected == "tide_pier" and maps.sheet.visible and maps.board.camera.center != before,
		"a mouse drag pans without dismissing the panel")
	var finger := InputEventScreenTouch.new()
	finger.position = point
	finger.pressed = true
	maps.board._gui_input(finger)
	var second := finger.duplicate() as InputEventScreenTouch
	second.index = 1
	maps.board._gui_input(second)
	finger.pressed = false
	second.pressed = false
	maps.board._gui_input(finger)
	maps.board._gui_input(second)
	check(maps.selected == "tide_pier" and maps.sheet.visible, "a two-finger gesture keeps the selection")
	before = maps.board.camera.center
	finger.pressed = true
	maps.board._gui_input(finger)
	finger.pressed = false
	maps.board._gui_input(finger)
	await frames()
	check(maps.selected.is_empty() and not maps.sheet.visible and maps.board.inset_bottom == 0.0
		and maps.board.camera.center == before, "one ground tap clears the entire panel and leaves the camera in place")


func _check_ticket(ui: Control, now: int) -> void:
	root.size = Vector2i(320, 568)
	ui.size = Vector2(320, 568)
	ui.now_override = now
	ui.state.stock["baggie"] = 1
	ui.set_setting("large_text", true)
	ui.follow("maps:palm_arcade:arcade_sale")
	await frames(3)
	var maps = ui.apps["maps"]
	var quote := maps.sheet_content.get_node_or_null("JobQuote") as Button
	check(quote != null and maps.sheet.get_global_rect().encloses(quote.get_global_rect()),
		"the short sale quote is fully visible with Large text on a compact phone")
	if quote:
		quote.pressed.emit()
		await frames(3)
		check(maps.sheet_content.get_node_or_null("JobQuote") is PanelContainer and ui.state.contracts.is_empty(),
			"opening the detailed quote reveals the full terms without starting the sale")
	var expanded_height: float = maps.sheet.size.y
	check(maps.action_button != null and maps.action_button.text == "Start sale", "the compact offer has a visible sale action")
	if maps.action_button == null:
		return
	maps.action_button.pressed.emit()
	check(ui.state.contracts.size() == 1, "the drawer starts the selected sale")
	if ui.state.contracts.is_empty():
		return
	var deal: Dictionary = ui.state.contracts[0]
	ui.now_override = int(deal.due)
	await frames(3)
	var details: Button = maps.find_child("TicketDetails", true, false)
	check(details != null and details.is_visible_in_tree() and not maps.sheet_content.visible and maps.sheet.size.y < expanded_height,
		"the ready sale automatically opens the smaller ticket with Large text")
	var payout := maps.find_child("TicketPayout", true, false) as Label
	check(maps.action_button != null and maps.action_button.text == "Collect" and payout != null and payout.text == "$20",
		"the ticket puts the payout in the details beside a verb-only collection action")
	check(absf(maps.sheet.position.y + maps.board.inset_bottom - maps.board.size.y) < 1.0
		and maps.board.inset_bottom < 86.0, "the compact ticket leaves the map open and stays at the bottom")
	if details:
		details.pressed.emit()
		await frames(3)
		var expanded: Control = maps.sheet_content.get_node_or_null("JobQuote")
		check(expanded != null and maps.sheet_content.visible and maps.sheet.get_global_rect().encloses(expanded.get_global_rect()),
			"the ticket opens the full saved terms")
		maps.fold(true)
		await frames(2)
	var button_width: float = maps.action_button.size.x
	var late_payout := 12_345_678_901
	deal.reward["cash"] = late_payout
	maps.refresh(ui.now())
	await frames(3)
	var collect_button: Button = maps.action_button
	payout = maps.find_child("TicketPayout", true, false) as Label
	check(payout != null and payout.text == "$12,345,678,901" and collect_button != null
		and payout.is_visible_in_tree() and payout.get_global_rect().end.x <= collect_button.get_global_rect().position.x
		and is_equal_approx(collect_button.size.x, button_width) and overflow(ui, 320.0).is_empty(),
		"a late-game payout fits left of the same collection button at compact Large Text")
	if details:
		details.pressed.emit()
		await frames(3)
		var full_amount := maps.sheet_content.find_child("GetValue", true, false) as Label
		check(full_amount != null and full_amount.text == "$12,345,678,901" and full_amount.get_line_count() == 1,
			"the expanded quote keeps the large payout together")
		maps.fold(true)
		await frames(2)
		collect_button = maps.action_button
	if collect_button and details:
		var before: int = ui.state.cash
		collect_button.pressed.emit()
		collect_button.pressed.emit()
		await frames(3)
		check(ui.state.cash == before + late_payout and ui.state.contracts.is_empty() and not details.is_visible_in_tree(),
			"two collect taps pay the saved late-game sale once")
	ui.go_home()
	await frames(3)
	var wallet := ui.find_child("Wallet", true, false) as Label
	var full_balance := Ledger.money(ui.state.cash)
	check(ui.home.cash_label.text == "$12.3B" and ui.home.cash_exact_label.text == full_balance
		and ui.home.cash_exact_label.is_visible_in_tree() and overflow(ui, 320.0).is_empty(),
		"the compact launcher shows both the short and full late-game balance")
	check(wallet != null and wallet.text == "$12.3B" and wallet.accessibility_name.ends_with(full_balance),
		"the status bar shows the compact balance with the full amount for assistive technology")
	ui.set_setting("large_text", false)


func _check_active_jobs(ui: Control, now: int) -> void:
	root.size = Vector2i(320, 568)
	ui.size = Vector2(320, 568)
	ui.set_setting("large_text", true)
	ui.now_override = now
	ui.state.add_asset((ui.catalog["buy_safe_house"] as AcquireJob).asset, "safe_house")
	if not ui.state.owns_def("stash_flat"):
		ui.state.add_asset((ui.catalog["buy_stash_flat"] as AcquireJob).asset, "stash_flat")
	ui.state.stock["brick"] = 2
	ui.state.stock["baggie"] = 1
	var deals: Array[Dictionary] = []
	for id in ["arcade_sale", "split_safe", "split_flat"]:
		var why: String = ui.start_job(id)
		check(why.is_empty(), "start an active jobs fixture: %s %s" % [id, why])
		if not why.is_empty():
			return
		deals.append(ui.state.contracts.back())
		ui.now_override += 4
	var sale := deals[0]
	var earlier := deals[1]
	var later := deals[2]
	ui.now_override = int(sale.due)
	ui.follow("maps:palm_arcade:arcade_sale")
	await frames(3)
	var maps = ui.apps["maps"]
	var jobs := maps.find_child("ActiveJobs", true, false) as Button
	check(jobs != null and jobs.is_visible_in_tree(), "Maps shows the active jobs control")
	if jobs == null:
		return
	jobs.pressed.emit()
	await frames(3)
	var rows: VBoxContainer = maps.sheet_content
	check(rows.get_child_count() == 3 and rows.get_child(0).name == "ActiveJob_" + str(sale.uid)
		and rows.get_child(1).name == "ActiveJob_" + str(earlier.uid) and overflow(ui, 320.0).is_empty(),
		"the jobs drawer fits compact Large Text and lists ready and soonest jobs first")
	var countdown: Label = maps.clock_labels.get(later.uid)
	check(countdown != null, "the second den job has its own countdown")
	if countdown != null:
		var previous := countdown.text
		maps.tick(ui.now() + 1)
		check(countdown.text != previous and maps.clock_labels.get(later.uid) == countdown,
			"the jobs countdown updates in place")
	check(ui.back() and ui.current == "maps" and maps.action_button != null and maps.showing_contract(str(sale.uid)),
		"Back closes the jobs drawer and returns to the previous ticket")
	jobs.pressed.emit()
	ui.now_override = int(earlier.due)
	ui.refresh()
	await frames(3)
	var second_row := maps.find_child("ActiveJob_" + str(later.uid), true, false) as Button
	check(second_row != null, "the drawer lists both production sites")
	if second_row != null:
		second_row.pressed.emit()
		await frames(3)
		var running_status := maps.find_child("RunningJobStatus", true, false) as Control
		check(maps.selected == "stash_flat" and maps.showing_contract(str(later.uid)) and maps.action_button == null
			and running_status != null and running_status.is_visible_in_tree() and ui.state.contracts.size() == 3,
			"the later row opens its running status without starting or collecting a job")
		check(ui.back() and ui.current == "maps" and maps._panel_title.text == "ACTIVE JOBS",
			"Back from an active job returns to the jobs drawer")
	ui.follow("maps:%s:%s:%s" % [earlier.place, earlier.job, earlier.uid])
	await frames(3)
	check(maps.showing_contract(str(earlier.uid)) and maps.action_button != null and maps.action_button.text == "Collect",
		"a saved job deep link opens the earlier action's collection ticket")
	if maps.action_button != null:
		maps.action_button.pressed.emit()
		await frames(3)
		check(ui.state.contracts.size() == 2 and ui.state.contracts.any(func(deal: Dictionary) -> bool: return deal.uid == later.uid),
			"collecting the first den job leaves the second one running")
	ui.set_setting("large_text", false)


func _write(path: String, record: Dictionary) -> void:
	var payload := JSON.stringify(record)
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"payload": payload, "hash": payload.sha256_text()}))
	f.close()
