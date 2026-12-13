extends SceneTree
## Open trading, concurrent targets, save migration and the phone view.

const PHONE = preload("res://game/main.tscn")

var checks := 0
var failures := 0
var clock := 1800000000
var catalog: Dictionary
var targets: Array[MissionDef]
var events := GameEvents.new()


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", description)


func _run() -> void:
	EventCalendar.shared().enabled = false
	catalog = Catalog.load_jobs()
	targets = Catalog.load_targets()
	var folder := "user://targets-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	for name in ["trade", "legacy", "phone", "den"]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder.path_join(name)))
	_catalogue()
	_stock_before_selling()
	_concurrent_targets(folder.path_join("trade"))
	_den_pin(folder.path_join("den"))
	_legacy_save(folder.path_join("legacy"))
	await _phone(folder.path_join("phone"))
	for name in ["trade", "legacy", "phone", "den"]:
		_clear(folder.path_join(name))
	_clear(folder)
	events.free()
	print("%d checks, %d failed" % [checks, failures])
	quit(1 if failures else 0)


func _catalogue() -> void:
	check(targets.size() == 7, "all seven targets load")
	var city: CityData = load("res://data/city/miami.tres")
	for target in targets:
		check(not target.title.is_empty() and not target.description.is_empty() and target.cash_bonus > 0,
			target.id + " has a player-facing target and a bonus")
		check(not target.items.is_empty() and target.items.values().all(func(n: int) -> bool: return n > 0),
			target.id + " has positive quantities")
	for job: Job in catalog.values():
		if not job.placement_notes.is_empty():
			check(city.place(job.place) != null, job.id + " has a valid provisional pin")


func _stock_before_selling() -> void:
	var state := GameState.new()
	var runner := _runner(state, func(_state: GameState) -> bool: return true)
	check(state.cash == 0 and state.level() == 1, "start from a new wallet")
	for run in 6:
		_finish(runner, "lio_catch_up")
	_finish(runner, "window_stock")
	_finish(runner, "pier_pickup")
	check(state.count("baggie") == 5 and not state.flags.get("target:sample_run", false),
		"stock from two suppliers adds together before any sale")
	_finish(runner, "tut_pickup")
	check(state.count("baggie") == 6 and state.cash == 33 and state.flags.get("target:sample_run", false),
		"the free sample is independent and completes the six-baggie target for $25")
	check(not state.flags.has("done:tut_meet") and not state.flags.has("done:tut_sale"),
		"stockpiling needs neither a briefing nor a sale")
	_finish(runner, "pier_counter_sale")
	_finish(runner, "arcade_sale")
	check(state.count("baggie") == 4 and state.cash == 72 and state.flags.get("target:sample_run", false),
		"both buyers take pooled inventory and the completed stock target stays complete")
	_finish(runner, "tut_sale")
	check(state.count("baggie") == 3 and state.cash == 117, "the optional $45 offer accepts existing stock")


func _concurrent_targets(folder: String) -> void:
	var state := GameState.new()
	state.rep = GameState.LEVELS[9]
	state.cash = 30000
	state.stock = {"baggie": 12, "taffy": 5, "brick": 3}
	var store := SaveStore.new(folder)
	var runner := _runner(state, store.save)
	runner.tick(clock)
	var running := _start(runner, "arcade_sale")
	if running.is_empty():
		return
	check(state.target_progress.is_empty(), "a pending order has not sold anything for a target")
	var balance := state.cash
	runner.store = func(_state: GameState) -> bool: return false
	check(runner.settle(running.uid, int(running.due)).is_empty()
		and state.cash == balance and state.target_progress.is_empty() and state.contracts.size() == 1,
		"a failed save rolls back the payout and all target progress")
	var reopened := SaveStore.new(folder)
	state = reopened.load_state()
	runner = _runner(state, reopened.save)
	_collect(runner, running)
	check(runner.settle(running.uid, clock).is_empty() and state.cash == balance + 20,
		"the resumed sale collects once")
	for id in ["across_bay", "hotel_round", "big_table"]:
		check(_count(state, id, "baggie") == 1, "one ordinary sale advances " + id)

	_finish(runner, "market_assortment")
	check(_count(state, "across_bay", "baggie") == 6 and _count(state, "hotel_round", "baggie") == 6
		and _count(state, "big_table", "taffy") == 3 and _count(state, "lobby_account", "taffy") == 3,
		"a different buyer and mixed order independently credit both goods")

	check(runner.start("round_hotel", clock) == "Needs a car", "the hotel offer still needs its own car")
	_finish(runner, "buy_lockup")
	_finish(runner, "buy_car")
	balance = state.cash
	_finish(runner, "round_hotel")
	check(state.cash == balance + 146 and not state.free_vehicle("car").is_empty() and _count(state, "hotel_round", "baggie") == 10
		and not state.flags.has("done:round_club") and not state.flags.has("target:hotel_round"),
		"the hotel deal is independent of the club and does not complete a target by its job ID")
	_finish(runner, "pier_taffy")
	balance = state.cash
	_finish(runner, "account_trial")
	check(state.cash == balance + 90 + 45 and state.flags.get("target:lobby_account", false),
		"taffy sold to different buyers earns the one-time target bonus")
	_finish(runner, "pier_counter_sale")
	balance = state.cash
	_finish(runner, "arcade_sale")
	check(state.cash == balance + 20 + 100 and state.flags.get("target:hotel_round", false)
		and not state.flags.get("target:big_table", false), "the mixed target finishes across buyers while another stays open")

	_finish(runner, "lantern_drop")
	check(_count(state, "port_contract", "brick") == 1, "ordinary brick sales count towards the wholesale target")
	_finish(runner, "buy_body_shop")
	_finish(runner, "buy_van")
	balance = state.cash
	_finish(runner, "freight_delivery")
	check(state.cash == balance + 420 + 120 and state.flags.get("target:port_contract", false)
		and not state.flags.has("done:freight_load"), "two bricks bought elsewhere can finish wholesale without the original supplier")

	_finish(runner, "marco_brick")
	_finish(runner, "buy_safe_house")
	balance = state.cash
	_finish(runner, "split_safe")
	check(state.cash == balance + 60 and state.flags.get("target:prep_room", false),
		"production at a different den finishes the prep target")
	var saved := reopened.load_state()
	check(saved.flags.get("target:hotel_round", false) and saved.flags.get("target:port_contract", false)
		and _count(saved, "big_table", "baggie") == 12 and _count(saved, "big_table", "taffy") == 8,
		"partial progress and completed bonuses both survive a restart")


func _den_pin(folder: String) -> void:
	var state := GameState.new()
	state.rep = GameState.LEVELS[3]
	state.cash = 5000
	state.stock["brick"] = 1
	var store := SaveStore.new(folder)
	var runner := _runner(state, store.save)
	_finish(runner, "buy_stash_flat")
	var pending := _start(runner, "prep_split")
	if pending.is_empty():
		return
	_finish(runner, "pier_pickup")
	var moved_catalog := catalog.duplicate()
	var moved: Job = moved_catalog["prep_split"].duplicate()
	moved.place = "night_window"
	moved_catalog[moved.id] = moved
	state = store.load_state()
	runner = JobRunner.new(state, moved_catalog, events, store.save, targets)
	check(state.contracts.size() == 1, "running den work survives an independent pickup and reload")
	if state.contracts.is_empty():
		return
	var batch: Dictionary = state.contracts[0]
	check(batch.uid == pending.uid and int(batch.due) == int(pending.due)
		and batch.place == moved.place and batch.work_site == "stash_flat", "the moved pin keeps the original room and timer")
	check(runner.start("split_flat", clock) == "Every slot in this den is busy", "the moved offer still reserves its physical room")
	check(runner.settle(batch.uid, int(batch.due) - 1).is_empty(), "a relocated batch is due at the original time")
	_collect(runner, batch)
	check(state.used(Job.Slot.DEN, "stash_flat") == 0 and state.count("baggie") == 23, "the batch pays its frozen stock and releases its room")


func _legacy_save(folder: String) -> void:
	var old := GameState.new()
	old.rep = GameState.LEVELS[6]
	old.cash = 40
	old.stock["baggie"] = 0
	old.flags["done:sample_tasting"] = true
	var deal: Dictionary = catalog["arcade_sale"].quote(old)
	deal.merge({"uid": old.take_uid(), "started": clock, "due": clock + 15, "vehicle": "", "seed": 1})
	old.contracts.append(deal)
	var record := old.to_dict()
	record.version = 2
	record.erase("target_progress")
	var payload := JSON.stringify(record)
	var file := FileAccess.open(folder.path_join("street-0.save"), FileAccess.WRITE)
	file.store_string(JSON.stringify({"payload": payload, "hash": payload.sha256_text()}))
	file.close()
	var store := SaveStore.new(folder)
	var loaded := store.load_state()
	check(not store.locked and loaded.cash == 40 and loaded.flags.get("target:sample_run", false),
		"version 2 opens and maps a finished chain without an extra payout")
	var runner := _runner(loaded, store.save)
	_collect(runner, deal)
	check(loaded.cash == 60 and _count(loaded, "hotel_round", "baggie") == 1,
		"an old paid sale collects at its frozen price and contributes once")
	check(store.load_state().to_dict().version == GameState.VERSION, "a legacy save writes back in the current format")


func _phone(folder: String) -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(320, 568)
	var ui = PHONE.instantiate()
	ui.save_dir = folder
	ui.now_override = clock
	ui.settings.reduce_motion = true
	root.add_child(ui)
	await process_frame
	ui.follow("maps:tide_pier:pier_pickup")
	await process_frame
	var maps = ui.apps["maps"]
	check(maps.route_button != null and maps.route_button.text.begins_with("Earn cash"),
		"a player with no money gets a route to paid work")
	if maps.route_button:
		maps.route_button.pressed.emit()
		await process_frame
		check(maps.selected == "night_window" and maps.focus_job == "lio_catch_up",
			"the paid-work shortcut opens the exact starter offer")
	ui.state.rep = GameState.LEVELS[6]
	ui.state.stock["baggie"] = 3
	ui.state.target_progress["lobby_account"] = {"taffy": 2}
	ui.open_app("stash")
	await process_frame
	var stash = ui.apps["stash"]
	var button: Button = stash.find_child("Targets", true, false)
	check(button != null and button.get_global_rect().end.x <= 320.0, "Targets is reachable on the compact phone")
	if button:
		button.pressed.emit()
		await process_frame
		var stock_card: Control = stash.find_child("Target_sample_run", true, false)
		var taffy_card: Control = stash.find_child("Target_lobby_account", true, false)
		var stock_progress: Label = stock_card.find_child("Progress", true, false) if stock_card else null
		var taffy_progress: Label = taffy_card.find_child("Progress", true, false) if taffy_card else null
		check(stash.title_label.text == "Targets" and stock_progress != null and stock_progress.text == "3 / 6 baggies"
			and taffy_progress != null and taffy_progress.text == "2 / 6 taffy packs", "the phone shows two targets and their independent progress")
		check(ui.back() and ui.current == "stash" and stash.title_label.text == "Stash", "Back restores the inventory view")

	var moved: Job = ui.catalog["sample_stock"].duplicate()
	moved.place = "night_window"
	ui.catalog[moved.id] = moved
	ui.follow("maps:tide_pier:sample_stock")
	await process_frame
	await process_frame
	var quote: Control = maps.sheet_content.get_node_or_null("JobQuote")
	check(maps.selected == moved.place and maps.focus_job == moved.id and quote != null,
		"an old text resolves the moved offer and its terms")
	check(quote != null and quote.get_global_rect().end.y <= maps.sheet_scroll.get_global_rect().end.y + 1.0,
		"the terms fit before the description on a compact phone")
	check(ui.state.contracts.is_empty() and ui.state.cash == 0, "browsing and viewing targets spends nothing")
	ui.queue_free()
	await process_frame


func _runner(state: GameState, save: Callable) -> JobRunner:
	return JobRunner.new(state, catalog, events, save, targets)


func _count(state: GameState, target: String, item: String) -> int:
	return int(state.target_progress.get(target, {}).get(item, 0))


func _start(runner: JobRunner, job_id: String) -> Dictionary:
	var why := runner.start(job_id, clock)
	check(why.is_empty(), job_id + " starts. " + why)
	if why.is_empty():
		for deal in runner.state.contracts:
			if deal.job == job_id:
				return deal
	return {}


func _collect(runner: JobRunner, deal: Dictionary) -> void:
	clock = int(deal.due)
	check(not runner.settle(deal.uid, clock).is_empty(), str(deal.job) + " collects")


func _finish(runner: JobRunner, job_id: String) -> void:
	var deal := _start(runner, job_id)
	if not deal.is_empty():
		_collect(runner, deal)


func _clear(folder: String) -> void:
	for filename in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(folder.path_join(filename)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(folder))
