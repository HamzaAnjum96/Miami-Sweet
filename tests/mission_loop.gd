extends SceneTree
## Completes the mission chains and checks map relocation with a real save.

const PHONE = preload("res://game/main.tscn")

var checks := 0
var failures := 0
var clock := 1800000000


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", description)


func _run() -> void:
	EventCalendar.shared().enabled = false
	var catalog := Catalog.load_jobs()
	_catalogue(catalog)
	var folder := "user://mission-test-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder.path_join("phone")))
	_play_missions(catalog, folder)
	await _phone_link(folder.path_join("phone"))
	_clear(folder.path_join("phone"))
	_clear(folder)
	print("%d checks, %d failed" % [checks, failures])
	quit(1 if failures else 0)


func _catalogue(catalog: Dictionary) -> void:
	var missions := Catalog.load_folder("res://data/missions")
	var city: CityData = load("res://data/city/miami.tres")
	var all_steps := {}
	for id in ["sample_run", "lobby_account", "across_bay", "prep_room", "hotel_round", "port_contract", "big_table"]:
		check(missions.has(id), id + " is in the mission catalogue")
	for mission: MissionDef in missions.values():
		check(not mission.title.is_empty() and mission.steps.size() == 3, mission.id + " has a title and three stages")
		for step_index in mission.steps.size():
			var id := mission.steps[step_index]
			var job: Job = catalog.get(id)
			check(job != null and not all_steps.has(id), id + " is a unique catalogued step")
			all_steps[id] = true
			if not job:
				continue
			check(job.mission == mission and job.once and mission.step_index(id) == step_index, id + " has a stable order")
			check(city.place(job.place) != null and not job.placement_notes.is_empty(), id + " has a pin and placement intent")
			check(not job.blurb.is_empty() and not job.pitch.is_empty() and Messenger.shared().contacts.has(job.contact),
				id + " has a brief and a contact")
			var newcomer := GameState.new()
			newcomer.rep = GameState.LEVELS[-1]
			check(not job.lock(newcomer).is_empty(), id + " cannot skip the tutorial")
		if not mission.follow_up.is_empty():
			var regular: Job = catalog.get(mission.follow_up)
			check(regular != null and regular.mission == mission and not regular.once
				and city.place(regular.place) != null and not regular.placement_notes.is_empty(), "the follow-up has a pin and stays repeatable")


func _play_missions(catalog: Dictionary, folder: String) -> void:
	var state := _progressed()
	var store := SaveStore.new(folder)
	var events := GameEvents.new()
	var runner := JobRunner.new(state, catalog, events, store.save)
	runner.tick(clock)
	check(_text_count(state, "rosa", "maps:night_window:sample_brief") == 1, "Rosa texts the first stop once")
	check(runner.start("sample_stock", clock) == "Complete the previous mission step", "a later step cannot be skipped")
	_finish(runner, "sample_brief")
	check(_text_count(state, "rosa", "maps:tide_pier:sample_stock") == 1, "collecting the briefing reveals its pickup")

	var pending := _start(runner, "sample_stock")
	if pending.is_empty():
		events.free()
		return
	state.street_slots = 2
	check(runner.start("sample_stock", clock) == "This job is already running", "a second slot cannot duplicate a mission contract")
	state.street_slots = 1
	check(runner.start("sample_tasting", int(pending.due)) == "Complete the previous mission step",
		"the next step still waits when a pickup is ready but uncollected")
	var moved_catalog := catalog.duplicate()
	var moved: Job = catalog["sample_stock"].duplicate()
	moved.place = "night_window"
	moved_catalog[moved.id] = moved
	var reopened := SaveStore.new(folder)
	state = reopened.load_state()
	runner = JobRunner.new(state, moved_catalog, events, reopened.save)
	check(state.contracts.size() == 1, "the active mission persists on disk")
	if state.contracts.size() != 1:
		events.free()
		return
	var resumed: Dictionary = state.contracts[0]
	check(resumed.uid == pending.uid and resumed.place == moved.place and int(resumed.due) == int(pending.due)
		and int(resumed.reward.items.baggie) == 3 and int(resumed.seconds) == 25, "moving the pin preserves identity, due time and quote")
	check(_has_row(moved.place, state, moved_catalog, "sample_stock", int(resumed.due))
		and not _has_row("tide_pier", state, moved_catalog, "sample_stock", int(resumed.due)), "only the new pin shows the active pickup")
	check(runner.settle(resumed.uid, int(resumed.due) - 1).is_empty(), "relocation cannot finish a timer early")
	clock = int(resumed.due)
	check(not runner.settle(resumed.uid, clock).is_empty() and state.count("baggie") == 3, "the saved pickup pays its original stock")
	check(runner.settle(resumed.uid, clock).is_empty() and state.count("baggie") == 3, "the pickup cannot be collected twice")
	runner.tick(clock + 1)
	check(_text_count(state, "rosa", "maps:palm_arcade:sample_tasting") == 1, "the tasting message does not repeat")
	_finish(runner, "arcade_sale")
	check(runner.start("sample_tasting", clock) == "Needs 1 baggie", "spent samples must be replaced")
	_finish(runner, "pier_pickup")
	var balance := state.cash
	_finish(runner, "sample_tasting")
	check(state.cash == balance + 72 and state.count("baggie") == 2, "the tasting uses replacement stock and pays $72")
	check(runner.start("sample_tasting", clock) == "Done", "finished steps are one-time")

	state.rep = GameState.LEVELS[2]
	runner.tick(clock)
	check(_text_count(state, "lio", "maps:tide_pier:account_pickup") == 1, "Lio introduces the taffy account at level three")
	check(not (catalog["office_restock"] as Job).lock(state).is_empty(), "the regular order waits for sign-off")
	balance = state.cash
	_finish(runner, "account_pickup")
	check(state.count("taffy") == 3 and state.cash == balance - 48, "the samples cost $48 and arrive in Stash")
	_finish(runner, "account_trial")
	_finish(runner, "account_signoff")
	check(state.cash == balance + 62 and state.count("taffy") == 0, "trial sale and account sign-off pay the quoted terms")
	check(_text_count(state, "lio", "maps:halo_lobby:office_restock") == 1, "the completion text links to the recurring order")
	for repeat_order in 2:
		_finish(runner, "pier_taffy")
		_finish(runner, "office_restock")
	check(not state.flags.has("done:office_restock"), "the regular order can run repeatedly")

	state.rep = GameState.LEVELS[4]
	state.cash = 5000
	check(runner.start("bay_brief", clock) == "Meet Marco at the wharf", "Marco's run waits for the meeting")
	_finish(runner, "meet_marco")
	_finish(runner, "bay_brief")
	_finish(runner, "bay_loading")
	check(runner.start("bay_delivery", clock) == "Needs a car", "stock alone does not unlock the club delivery")
	_finish(runner, "buy_lockup")
	_finish(runner, "buy_car")
	var original_car := state.free_vehicle("car")
	var delivery := _start(runner, "bay_delivery")
	if not delivery.is_empty():
		check(not original_car.is_empty() and delivery.vehicle == original_car and state.free_vehicle("car").is_empty(),
			"the six-baggie delivery reserves a car")
		balance = state.cash
		clock = int(delivery.due)
		check(not runner.settle(delivery.uid, clock).is_empty() and state.cash == balance + 150
			and state.free_vehicle("car") == original_car and state.count("baggie") == 2, "collection pays $150, uses six baggies and frees the car")
		check(reopened.load_state().flags.get("done:bay_delivery", false), "the finished delivery survives restart")
	events.free()


func _phone_link(folder: String) -> void:
	var state := _progressed()
	state.flags["done:sample_brief"] = true
	var store := SaveStore.new(folder)
	check(store.save(state), "the phone test saves its progressed fixture")
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(320, 568)
	var ui = PHONE.instantiate()
	ui.save_dir = folder
	ui.now_override = clock
	ui.settings.reduce_motion = true
	root.add_child(ui)
	await process_frame
	ui.open_app("messages", {"contact": "rosa"})
	await process_frame
	var chat = ui.apps["messages"]
	var links: Array = ui.state.inbox.filter(func(row: Dictionary) -> bool: return row.contact == "rosa" and not row.link.is_empty())
	var original_text := links.find_custom(func(row: Dictionary) -> bool: return row.link == "maps:tide_pier:sample_stock")
	check(original_text >= 0 and original_text < chat.link_buttons.size(), "the original pickup text has a real link chip")
	if original_text >= 0 and original_text < chat.link_buttons.size():
		var moved: Job = ui.catalog["sample_stock"].duplicate()
		moved.place = "night_window"
		ui.catalog[moved.id] = moved
		chat.link_buttons[original_text].pressed.emit()
		await process_frame
		await process_frame
		var maps = ui.apps["maps"]
		check(ui.current == "maps" and maps.selected == moved.place and maps.focus_job == moved.id,
			"tapping a stale text opens the exact moved step")
		var progress: Label = maps.sheet_content.find_child("MissionProgress", true, false)
		check(progress != null and progress.text == "The Sample Run  ·  2/3", "the actual job sheet shows mission progress")
		var quote: Control = maps.sheet_content.get_node_or_null("JobQuote")
		var brief: Label = maps.sheet_content.get_node_or_null("MissionBrief")
		check(quote != null and brief != null and quote.get_index() < brief.get_index()
			and quote.get_global_rect().end.y <= maps.sheet_scroll.get_global_rect().end.y + 1.0,
			"the full deal terms fit before the longer description on the compact mission card")
		var action: Button = maps.action_button
		check(action != null and action.get_global_rect().end.x <= 320.0 and action.get_global_rect().end.y <= 568.0,
			"the mission action fits on the compact phone")
		check(ui.state.cash == 200 and ui.state.contracts.is_empty(), "previewing a mission never spends money or starts it")
		check(ui.back() and ui.current == "messages" and chat.thread == "rosa", "Back returns to the original thread")
	ui.state.rep = GameState.LEVELS[4]
	ui.state.flags["done:bay_brief"] = true
	ui.state.flags["done:bay_loading"] = true
	ui.state.stock["baggie"] = 6
	ui.follow("maps:club_azul:bay_delivery")
	await process_frame
	var maps = ui.apps["maps"]
	check(maps.route_button != null and maps.route_button.text.begins_with("Find a car"),
		"the blocked delivery gives a route even when the player has no garage")
	if maps.route_button:
		maps.route_button.pressed.emit()
		await process_frame
		check(maps.selected == "sunset_motors" and maps.focus_job == "buy_car", "the route opens the exact car offer")
		check(maps.route_button != null and maps.route_button.text == "View listing in Real Estate",
			"the car offer explains how to get a garage")
		if maps.route_button:
			maps.route_button.pressed.emit()
			await process_frame
			check(ui.current == "estate" and ui.apps["estate"].highlight == "buy_lockup",
				"the garage route opens the entry-level garage listing")
	check(ui.state.cash == 200 and ui.state.contracts.is_empty(), "following the vehicle and garage routes makes no purchases")
	ui.queue_free()
	await process_frame


func _progressed() -> GameState:
	var state := GameState.new()
	state.cash = 200
	state.rep = GameState.LEVELS[1]
	for flag in ["done:tut_meet", "done:tut_pickup", "done:tut_sale", "msg:seeded", "met_lio"]:
		state.flags[flag] = true
	return state


func _start(runner: JobRunner, job_id: String) -> Dictionary:
	var why := runner.start(job_id, clock)
	check(why.is_empty(), job_id + " starts. " + why)
	if not why.is_empty():
		return {}
	for deal in runner.state.contracts:
		if deal.job == job_id:
			return deal
	check(false, job_id + " created no contract")
	return {}


func _finish(runner: JobRunner, job_id: String) -> void:
	var deal := _start(runner, job_id)
	if deal.is_empty():
		return
	clock = int(deal.due)
	check(not runner.settle(deal.uid, clock).is_empty(), job_id + " collects")


func _has_row(place: String, state: GameState, catalog: Dictionary, job_id: String, now: int) -> bool:
	return JobBoard.at(place, state, catalog, now).any(func(row: Dictionary) -> bool: return row.job.id == job_id)


func _text_count(state: GameState, contact: String, link: String) -> int:
	return state.inbox.filter(func(row: Dictionary) -> bool: return row.contact == contact and row.link == link).size()


func _clear(folder: String) -> void:
	for filename in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(folder.path_join(filename)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(folder))
