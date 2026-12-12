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
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder.path_join("expanded")))
	_play_missions(catalog, folder)
	_play_expanded_missions(catalog, folder.path_join("expanded"))
	await _phone_link(folder.path_join("phone"))
	_clear(folder.path_join("phone"))
	_clear(folder.path_join("expanded"))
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


func _play_expanded_missions(catalog: Dictionary, folder: String) -> void:
	var store := SaveStore.new(folder)
	var events := GameEvents.new()
	# Start with savings and advance to the next level between stories.
	var runner := JobRunner.new(_progressed(4, 30000), catalog, events, store.save)
	runner = _prep_room(runner, store)
	_hotel_round(runner)
	_port_contract(runner)
	_big_table(runner)
	var reopened := store.load_state()
	for id in ["prep_bulk", "round_hotel", "freight_delivery", "table_showcase"]:
		check(reopened.flags.get("done:" + id, false), id + " remains complete after restarting")
	events.free()


func _prep_room(runner: JobRunner, store: SaveStore) -> JobRunner:
	var state := runner.state
	check(runner.start("prep_brick", clock) == "Meet Marco at the wharf", "the brick supplier waits for the meeting")
	_finish(runner, "meet_marco")
	_finish(runner, "prep_brick")
	check(state.count("brick") == 1, "Marco supplies one brick")
	check(runner.start("prep_split", clock) == "Own this den first", "the prep room waits for a den")
	check(_text_count(state, "dina", "maps:stash_flat:prep_split") == 1, "the den text arrives before the player owns the den")
	check(_text_count(state, "rosa", "maps:palm_arcade:prep_bulk") == 0, "the bulk order text waits for the batch")
	_finish(runner, "buy_stash_flat")
	var pending := _start(runner, "prep_split")
	if pending.is_empty():
		return runner
	check(state.count("brick") == 0 and state.used(Job.Slot.DEN, "stash_flat") == 1, "starting work consumes the brick and reserves the room")
	_finish(runner, "pier_pickup")
	var moved_catalog := runner.catalog.duplicate()
	var moved: Job = moved_catalog["prep_split"].duplicate()
	moved.place = "night_window"
	moved_catalog[moved.id] = moved
	state = store.load_state()
	var resumed := JobRunner.new(state, moved_catalog, runner.events, store.save)
	check(state.contracts.size() == 1, "the running prep batch saves alongside concurrent street work")
	if state.contracts.size() != 1:
		return resumed
	var batch: Dictionary = state.contracts[0]
	check(batch.uid == pending.uid and int(batch.due) == int(pending.due)
		and batch.place == moved.place and batch.work_site == "stash_flat", "a moved mission keeps its timer and actual den")
	check(_has_row(moved.place, state, moved_catalog, moved.id, clock), "the resumed batch is on its new pin")
	check(resumed.start("split_flat", clock) == "Every slot in this den is busy", "the normal split still shares the room")
	check(resumed.settle(batch.uid, int(batch.due) - 1).is_empty(), "a moved den job cannot be collected early")
	clock = int(batch.due)
	check(not resumed.settle(batch.uid, clock).is_empty() and state.count("baggie") == 23
		and state.used(Job.Slot.DEN, "stash_flat") == 0, "collection adds 20 baggies to the street pickup and frees the room")
	var balance := state.cash
	_finish(resumed, "prep_bulk")
	check(state.count("baggie") == 11 and state.cash == balance + 276 and state.flags.get("msg:prep_thanks", false),
		"the vendor pays $276 for twelve baggies and Dina confirms the delivery")
	return resumed


func _hotel_round(runner: JobRunner) -> void:
	var state := runner.state
	state.rep = GameState.LEVELS[6]
	check(runner.start("round_brief", clock) == "Finish Across the Bay", "the hotel round follows the original club delivery")
	check(runner.start("table_brief", clock) == "Finish The Hotel Round", "the market showcase waits for the hotel")
	_finish(runner, "bay_brief")
	_finish(runner, "bay_loading")
	_finish(runner, "buy_lockup")
	_finish(runner, "buy_car")
	_finish(runner, "bay_delivery")
	_finish(runner, "round_brief")
	check(runner.start("hotel_refill", clock) == "Complete the previous mission step", "the hotel refill waits for the mixed delivery")
	_finish(runner, "pier_taffy")
	_finish(runner, "round_club")
	var balance := state.cash
	check(runner.start("round_hotel", clock) == "Needs 2 taffy packs"
		and state.count("baggie") == 11 and state.cash == balance, "a missing item leaves the whole order intact")
	_finish(runner, "pier_taffy")
	balance = state.cash
	var car := state.free_vehicle("car")
	var delivery := _start(runner, "round_hotel")
	if delivery.is_empty():
		return
	check(not car.is_empty() and delivery.vehicle == car and state.free_vehicle("car").is_empty()
		and state.count("baggie") == 7 and state.count("taffy") == 1, "starting the mixed order reserves the car and hands over both items")
	clock = int(delivery.due)
	check(not runner.settle(delivery.uid, clock).is_empty() and state.cash == balance + 146
		and state.free_vehicle("car") == car, "hotel collection pays $146 and returns the car")
	for order in 2:
		_finish(runner, "pier_taffy")
		balance = state.cash
		_finish(runner, "hotel_refill")
		check(state.cash == balance + 115, "each hotel refill pays $115")
	check(not state.flags.has("done:hotel_refill") and _text_count(state, "lio", "maps:hotel_mirage:hotel_refill") == 1,
		"one completion text links to the repeatable hotel order")


func _port_contract(runner: JobRunner) -> void:
	var state := runner.state
	state.rep = GameState.LEVELS[7]
	check(runner.start("table_brief", clock) == "Finish Port Contract", "the showcase also waits for the port")
	_finish(runner, "freight_brief")
	check(runner.start("freight_load", clock) == "Needs a van"
		and _text_count(state, "marco", "maps:marco_wharf:freight_load") == 1, "Marco texts the blocked loading job")
	_finish(runner, "buy_body_shop")
	_finish(runner, "buy_van")
	var van := state.free_vehicle("van")
	var balance := state.cash
	var freight := _start(runner, "freight_load")
	if freight.is_empty():
		return
	check(not van.is_empty() and freight.vehicle == van and state.cash == balance - 260, "the pickup reserves a van and costs $260")
	state.street_slots = 2
	check(runner.start("van_haul", clock) == "Your van is out on a job", "an extra street slot cannot borrow the van twice")
	state.street_slots = 1
	clock = int(freight.due)
	check(not runner.settle(freight.uid, clock).is_empty() and state.count("brick") == 2, "the freight pickup adds two bricks")
	balance = state.cash
	_finish(runner, "freight_delivery")
	check(state.count("brick") == 0 and state.cash == balance + 420 and state.free_vehicle("van") == van
		and state.flags.get("msg:freight_thanks", false), "delivery pays $420, frees the van and closes the port story")


func _big_table(runner: JobRunner) -> void:
	var state := runner.state
	state.rep = GameState.LEVELS[9]
	check(runner.start("market_assortment", clock) == "Complete the previous mission step", "the market restock waits for the showcase")
	_finish(runner, "table_brief")
	_finish(runner, "table_taffy")
	_finish(runner, "marco_brick")
	_finish(runner, "split_flat")
	var balance := state.cash
	_finish(runner, "table_showcase")
	check(state.cash == balance + 350 and state.count("baggie") == 11 and state.count("taffy") == 3,
		"the showcase uses ten baggies and five taffy packs and pays $350")
	balance = state.cash
	_finish(runner, "market_assortment")
	check(state.cash == balance + 190 and state.count("baggie") == 6 and state.count("taffy") == 0,
		"the market refill hands over both items and pays $190")
	_finish(runner, "pier_taffy")
	_finish(runner, "market_assortment")
	check(not state.flags.has("done:market_assortment") and _text_count(state, "rosa", "maps:starling_estate:market_assortment") == 1,
		"one completion text links to the repeatable market order")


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
	await _expanded_phone_links(ui)
	ui.queue_free()
	await process_frame


func _expanded_phone_links(ui: Control) -> void:
	var maps = ui.apps["maps"]
	ui.state.flags["done:prep_brick"] = true
	var moved: Job = ui.catalog["prep_split"].duplicate()
	moved.place = "night_window"
	ui.catalog[moved.id] = moved
	ui.follow("maps:stash_flat:prep_split")
	await process_frame
	check(maps.selected == moved.place and maps.focus_job == moved.id and maps.route_button != null,
		"the old den message opens the current job and offers a property route")
	if maps.route_button:
		maps.route_button.pressed.emit()
		await process_frame
		check(ui.current == "estate" and ui.apps["estate"].highlight == "buy_stash_flat",
			"the route leads to the assigned room's property even after the pin moves")
	ui.state.rep = GameState.LEVELS[7]
	ui.state.flags["done:freight_brief"] = true
	ui.follow("maps:marco_wharf:freight_load")
	await process_frame
	check(maps.route_button != null and maps.route_button.text.begins_with("Find a van"), "freight loading offers a van route")
	if maps.route_button:
		maps.route_button.pressed.emit()
		await process_frame
		check(maps.selected == "sunset_motors" and maps.focus_job == "buy_van", "the freight route opens the exact van offer")
	ui.state.rep = GameState.LEVELS[9]
	ui.state.flags["done:table_taffy"] = true
	ui.state.stock["baggie"] = 10
	ui.follow("maps:starling_estate:table_showcase")
	await process_frame
	check(maps.focus_job == "table_showcase" and maps.route_button != null
		and maps.route_button.text.begins_with("Get taffy packs"), "the mixed order routes to its missing second ingredient")
	if maps.route_button:
		maps.route_button.pressed.emit()
		await process_frame
		check(maps.selected == "tide_pier" and maps.focus_job == "pier_taffy", "the supply link opens the exact taffy pickup")
	ui.state.stock["taffy"] = 5
	ui.follow("maps:starling_estate:table_showcase")
	await process_frame
	await process_frame
	var quote: Control = maps.sheet_content.get_node_or_null("JobQuote")
	check(quote != null and quote.get_global_rect().end.x <= 320.0
		and quote.get_global_rect().end.y <= maps.sheet_scroll.get_global_rect().end.y + 1.0,
		"both items and the payout fit in the first view on the 320 × 568 phone")
	if quote:
		var labels := quote.find_children("*", "Label", true, false)
		check(labels.any(func(label: Label) -> bool: return label.text == "10 baggies\n5 taffy packs"),
			"each required item is on its own line")
	check(ui.state.cash == 200 and ui.state.contracts.is_empty(), "route previews leave the wallet and jobs untouched")


func _progressed(level := 2, cash := 200) -> GameState:
	var state := GameState.new()
	state.cash = cash
	state.rep = GameState.LEVELS[level - 1]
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
