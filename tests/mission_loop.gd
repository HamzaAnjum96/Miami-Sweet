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
	var folders := ["trade", "legacy", "pivot_save", "phone", "den", "pool_cart", "welcome_desk", "old_hotel",
		"hotel_phone", "hotel_animated", "expired_offers"]
	for name in folders:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder.path_join(name)))
	_catalogue()
	_stock_before_selling()
	_concurrent_targets(folder.path_join("trade"))
	_den_pin(folder.path_join("den"))
	_legacy_save(folder.path_join("legacy"))
	_pivot_save(folder.path_join("pivot_save"))
	_pool_cart(folder.path_join("pool_cart"))
	_welcome_desk(folder.path_join("welcome_desk"))
	_old_hotel_saves(folder.path_join("old_hotel"))
	await _phone(folder.path_join("phone"))
	await _hotel_phone(folder.path_join("hotel_phone"))
	await _hotel_phone_animated(folder.path_join("hotel_animated"))
	await _expired_offer_phone(folder.path_join("expired_offers"))
	for name in folders:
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
		if job.options.is_empty():
			continue
		var ids := {}
		for option in job.options:
			ids[option.id] = true
		check(ids.size() == job.options.size() and not ids.has(""), job.id + " has unique option IDs")
		# Screens and saves from before options read the job's own terms.
		var plain := GameState.new()
		check(Job.same_terms(job.quote(plain), job.variant(job.options[0].id).quote(plain)),
			job.id + " keeps its own terms equal to its first option")
		if not job.follows.is_empty():
			var leader: Job = catalog.get(job.follows)
			check(leader != null and ids.keys().all(func(id: String) -> bool: return leader.find_option(id) != null),
				job.id + " follows options that " + job.follows + " offers")
	var hotel: Job = catalog["round_hotel"]
	var desk := hotel.variant("welcome_desk")
	var cart := hotel.variant("pool_cart")
	check(hotel.choosable() and desk != null and cart != null and hotel.variant("valet") == null,
		"the hotel delivery offers its two named receiving spots")
	if desk == null or cart == null:
		return
	var plain := GameState.new()
	var at_desk := desk.quote(plain)
	var at_cart := cart.quote(plain)
	check(at_desk.option == "welcome_desk" and _goods(at_desk) == "4 baggies, 2 taffy packs" and int(at_desk.reward.cash) == 146
		and int(at_desk.seconds) == 135, "the welcome desk takes 4 baggies and 2 taffy for $146 in 2 min 15 sec")
	check(at_cart.option == "pool_cart" and _goods(at_cart) == "6 baggies" and int(at_cart.reward.cash) == 112
		and int(at_cart.seconds) == 75, "the pool cart takes 6 baggies for $112 in 1 min 15 sec")
	check(desk.vehicle == "car" and cart.vehicle == "car" and desk.once and cart.once and desk.id == cart.id,
		"both receiving spots need the car and share one job and one-time guard")
	var offer_text := Messenger.shared().pitch(hotel, plain)
	check(hotel.contact == "nico" and offer_text.begins_with("Hotel Mirage") and offer_text.contains("Welcome desk: 4 baggies and 2 taffy packs for $146")
		and offer_text.contains("Pool cart: 6 baggies for $112"), "Nico's offer names both spots with their goods and payouts")
	var refill: Job = catalog["hotel_refill"]
	check(_goods(refill.variant("welcome_desk").quote(plain)) == "3 baggies, 2 taffy packs"
		and int(refill.variant("welcome_desk").quote(plain).reward.cash) == 115
		and _goods(refill.variant("pool_cart").quote(plain)) == "4 baggies" and int(refill.variant("pool_cart").quote(plain).reward.cash) == 76
		and int(refill.variant("pool_cart").quote(plain).seconds) == 80, "each spot has its own recurring order")


func _stock_before_selling() -> void:
	var state := GameState.new()
	var runner := _runner(state, func(_state: GameState) -> bool: return true)
	check(state.cash == 0 and state.level() == 1, "start from a new wallet")
	for run in 3:
		_finish(runner, "lio_catch_up")
	check(state.cash == 90 and state.stock.is_empty(), "Lio's sale pays with nothing of the player's own")
	_finish(runner, "window_stock")
	_finish(runner, "pier_pickup")
	check(state.count("baggie") == 5 and not state.flags.get("target:sample_run", false),
		"stock from two suppliers adds together before any sale")
	_finish(runner, "window_stock")
	check(state.count("baggie") == 7 and state.cash == 41 and state.flags.get("target:sample_run", false),
		"a second Night Window pickup completes the six-baggie target for $25")
	check(not state.flags.has("done:tut_meet") and not state.flags.has("did:arcade_sale"),
		"stockpiling needs neither a briefing nor a sale")
	_finish(runner, "pier_counter_sale")
	_finish(runner, "arcade_sale")
	check(state.count("baggie") == 5 and state.cash == 80 and state.flags.get("target:sample_run", false),
		"both buyers take pooled inventory and the completed stock target stays complete")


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
		and batch.place == moved.place and ActionContract.site(batch) == "stash_flat", "the moved pin keeps the original room and timer")
	check(runner.start("split_flat", clock) == Job.LOCATION_BUSY, "the moved offer still reserves its physical room")
	check(runner.settle(batch.uid, int(batch.due) - 1).is_empty(), "a relocated batch is due at the original time")
	_collect(runner, batch)
	check(state.active_at("stash_flat") == 0 and state.count("baggie") == 23, "the batch pays its frozen stock and releases its room")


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
	var contract: Dictionary = record.contracts[0]
	contract.erase("action")
	contract.erase("site")
	contract["slot"] = 0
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


func _pivot_save(folder: String) -> void:
	var old := GameState.new()
	old.revision = 8
	old.cash = 25
	old.stock["baggie"] = 1
	old.add_asset((catalog["buy_safe_house"] as AcquireJob).asset, "safe_house")
	var first := old.take_uid()
	var second := old.take_uid()
	var retired := old.take_uid()
	var sample := {"job": "split_safe", "place": "safe_house", "work_site": "safe_house", "slot": 1,
		"cost": {"items": {"brick": 1}}, "reward": {"items": {"baggie": 20}}, "rep": 10,
		"started": clock, "seconds": 300, "due": clock + 300, "odds": 1.0, "seed": 1, "vehicle": ""}
	old.contracts.append(sample.merged({"uid": first}))
	old.contracts.append(sample.merged({"uid": second}))
	old.contracts.append(sample.merged({"uid": retired, "job": "violet_van", "work_site": "violet_yard",
		"place": "violet_yard", "cost": {"cash": 15, "items": {"baggie": 2}}}, true))
	var record := old.to_dict()
	record.version = 3
	record["street_slots"] = 2
	record["pressure"] = {"violet": clock + 600}
	var payload := JSON.stringify(record)
	var file := FileAccess.open(folder.path_join("street-0.save"), FileAccess.WRITE)
	file.store_string(JSON.stringify({"payload": payload, "hash": payload.sha256_text()}))
	file.close()

	var store := SaveStore.new(folder)
	var loaded := store.load_state()
	var stale_store := SaveStore.new(folder)
	var stale := stale_store.load_state()
	var runner := JobRunner.new(loaded, catalog, events, store.save)
	check(not store.locked and loaded.cash == 40 and loaded.count("baggie") == 3,
		"the v3 save returns paid inputs from retired work")
	check(loaded.active_at("safe_house") == 2 and loaded.active_at("violet_yard") == 0,
		"both old batches survive and the retired location is released")
	var due := clock + 300
	check(runner.start("split_safe", due) == Job.LOCATION_BUSY, "legacy batches occupy the site even when ready")
	check(runner.settle(retired, due).is_empty() and not runner.settle(first, due).is_empty(),
		"old production can collect and retired work cannot pay again")
	var stale_runner := JobRunner.new(stale, catalog, events, stale_store.save)
	check(stale_runner.settle(second, due).is_empty() and stale.count("baggie") == 3 and stale.contracts.size() == 2,
		"a stale writer rolls back its settlement")
	var reopened_store := SaveStore.new(folder)
	loaded = reopened_store.load_state()
	runner = JobRunner.new(loaded, catalog, events, reopened_store.save)
	check(loaded.cash == 40 and loaded.count("baggie") == 23 and loaded.active_at("safe_house") == 1,
		"restart preserves the refund and one successful collection")
	check(not runner.settle(second, due).is_empty() and loaded.count("baggie") == 43 and loaded.active_at("safe_house") == 0,
		"the remaining legacy batch settles once and frees the production site")


## The plan's first check: 6 baggies and no taffy. The pool cart is the order
## within reach, and it survives a failed save, a restart and a moved pin.
func _pool_cart(folder: String) -> void:
	var store := SaveStore.new(folder)
	var runner := _hotel_runner(store.save)
	var state := runner.state
	state.stock = {"baggie": 6}
	var balance := state.cash
	var hotel: Job = catalog["round_hotel"]
	var desk_offer := hotel.variant("welcome_desk").quote(state)
	var offer := hotel.variant("pool_cart").quote(state)
	check(runner.start("round_hotel", clock, "welcome_desk", desk_offer) == "Needs 2 taffy packs" and _untouched(state, balance, 6),
		"without taffy the welcome desk can't start and nothing is spent")
	check(runner.start("round_hotel", clock, "pool_cart", desk_offer) == JobRunner.OFFER_CHANGED and _untouched(state, balance, 6),
		"another spot's offer can't dispatch the pool cart")
	var changed := offer.duplicate(true)
	changed.reward = {"cash": 120}
	check(runner.start("round_hotel", clock, "pool_cart", changed) == JobRunner.OFFER_CHANGED and _untouched(state, balance, 6),
		"an offer that no longer matches the live terms is refused")
	check(runner.start("round_hotel", clock, "valet", offer) == JobRunner.OFFER_CHANGED and _untouched(state, balance, 6),
		"an option the hotel doesn't offer is refused")
	runner.store = func(_state: GameState) -> bool: return false
	check(runner.start("round_hotel", clock, "pool_cart", offer) == "Couldn't save. Nothing was spent." and _untouched(state, balance, 6)
		and not state.flags.has("msg:hotel_cart_sent"), "a failed save leaves the order, the stock and the car available, with no reply")
	runner.store = store.save
	check(runner.start("round_hotel", clock, "pool_cart", offer).is_empty(), "the pool cart dispatches on the terms shown")
	check(not runner.start("round_hotel", clock, "pool_cart", offer).is_empty() and state.contracts.size() == 1
		and state.count("baggie") == 0, "a second fast tap starts nothing and spends nothing more")
	check(state.flags.get("msg:hotel_cart_sent", false) and not state.flags.get("msg:hotel_desk_sent", false)
		and _texts(state, "maps:hotel_mirage:round_hotel").size() == 1, "Nico's one reply on dispatch is about the pool cart")
	if state.contracts.is_empty():
		return
	var deal: Dictionary = state.contracts[0]
	check(deal.option == "pool_cart" and int(deal.due) == clock + 75 and int(deal.reward.cash) == 112
		and not str(deal.vehicle).is_empty() and state.free_vehicle("car").is_empty(),
		"the dispatch spends six baggies, reserves the car and freezes its option and timer")

	# Restart with the pin moved and the pool cart repriced in the data.
	var moved_catalog := catalog.duplicate()
	var moved: Job = hotel.duplicate()
	moved.place = "night_window"
	var repriced: JobOption = moved.options[1].duplicate()
	repriced.order_price = 90
	var options: Array[JobOption] = [moved.options[0], repriced]
	moved.options = options
	moved_catalog[moved.id] = moved
	state = store.load_state()
	runner = JobRunner.new(state, moved_catalog, events, store.save, targets)
	var resumed: Dictionary = state.contracts[0] if state.contracts.size() == 1 else {}
	check(resumed.get("option") == "pool_cart" and resumed.get("place") == "night_window"
		and resumed.get("site") == "hotel_mirage" and int(resumed.get("due", 0)) == int(deal.due),
		"after a restart the order keeps its spot and timer at the moved pin")
	if resumed.is_empty():
		return
	var rows := JobBoard.at("night_window", state, moved_catalog, clock)
	check(not rows.is_empty() and rows[0].job.title == "Stock the pool cart" and rows[0].job.option_id == "pool_cart",
		"the moved pin shows the running pool cart order")
	clock = int(resumed.due)
	runner.store = func(_state: GameState) -> bool: return false
	check(runner.settle(resumed.uid, clock).is_empty() and state.contracts.size() == 1 and state.cash == balance
		and not state.flags.has("done:round_hotel") and not state.flags.has(Job.choice_flag("round_hotel", "pool_cart")),
		"a failed save at collection keeps the order unpaid and the choice unrecorded")
	runner.store = store.save
	var outcome := runner.settle(resumed.uid, clock)
	check(int(outcome.get("gain", {}).get("cash", 0)) == 112 and state.cash == balance + 112,
		"the pool cart pays its frozen $112 after the data changed")
	check(runner.settle(resumed.uid, clock + 5).is_empty() and state.cash == balance + 112, "and pays only once")
	check(state.flags.get("done:round_hotel", false) and state.flags.get(Job.choice_flag("round_hotel", "pool_cart"), false)
		and not state.flags.has(Job.choice_flag("round_hotel", "welcome_desk")), "collection records the shared completion flag and the pool cart outcome")
	check(state.receipt.begins_with("Stock the pool cart") and not state.free_vehicle("car").is_empty(),
		"the receipt names the receiving spot and the car comes back")
	check(_count(state, "hotel_round", "baggie") == 6 and _count(state, "across_bay", "baggie") == 6
		and _count(state, "hotel_round", "taffy") == 0, "the six baggies count towards every matching target")
	var replies := _texts(state, "maps:hotel_mirage:hotel_refill")
	check(replies.size() == 1 and state.flags.get("msg:pool_thanks", false) and not state.flags.get("msg:round_thanks", false),
		"one reply links the pool cart restock and the welcome desk reply stays unsent")
	check(replies.size() == 1 and replies[0].contact == "nico" and str(replies[0].text).contains("four baggies"),
		"Nico's reply names the restock's goods")

	# The refill follows the choice, and the player can't swap it.
	state = store.load_state()
	runner = JobRunner.new(state, catalog, events, store.save, targets)
	var refill: Job = catalog["hotel_refill"].current(state)
	var terms := refill.quote(state)
	check(refill.option_id == "pool_cart" and refill.title == "Restock the pool cart" and _goods(terms) == "4 baggies"
		and int(terms.reward.cash) == 76 and int(terms.seconds) == 80, "after a restart the refill is the pool cart's: 4 baggies for $76")
	rows = JobBoard.at("hotel_mirage", state, catalog, clock)
	check(rows.any(func(r: Dictionary) -> bool: return r.job.id == "hotel_refill" and r.job.title == "Restock the pool cart")
		and not rows.any(func(r: Dictionary) -> bool: return r.job.id == "round_hotel"), "the hotel pin lists the restock and no longer offers the first delivery")
	state.stock["baggie"] = 4
	check(runner.start("hotel_refill", clock, "welcome_desk") == "That order isn't on offer" and state.contracts.is_empty(),
		"the welcome desk refill isn't on offer after the pool cart")
	check(runner.start("hotel_refill", clock, "", terms).is_empty() and state.count("baggie") == 0
		and state.contracts.size() == 1 and state.contracts[0].option == "pool_cart", "the restock starts on the pool cart's terms")


## The welcome desk takes both sweets and sets the mixed refill.
func _welcome_desk(folder: String) -> void:
	var store := SaveStore.new(folder)
	var runner := _hotel_runner(store.save)
	var state := runner.state
	state.stock = {"baggie": 7, "taffy": 4}
	var balance := state.cash
	var offer: Dictionary = catalog["round_hotel"].variant("welcome_desk").quote(state)
	check(runner.start("round_hotel", clock, "welcome_desk", offer).is_empty() and state.count("baggie") == 3
		and state.count("taffy") == 2, "the welcome desk takes four baggies and two taffy packs")
	check(state.flags.get("msg:hotel_desk_sent", false) and not state.flags.get("msg:hotel_cart_sent", false),
		"Nico's reply on dispatch is about the welcome desk")
	check(runner.start("round_hotel", clock, "pool_cart", catalog["round_hotel"].variant("pool_cart").quote(state)) == "This job is already running"
		and state.contracts.size() == 1, "the other spot can't run alongside it")
	if state.contracts.is_empty():
		return
	_collect(runner, state.contracts[0])
	check(state.cash == balance + 146 and state.flags.get("done:round_hotel", false)
		and state.flags.get(Job.choice_flag("round_hotel", "welcome_desk"), false) and not state.flags.has(Job.choice_flag("round_hotel", "pool_cart")),
		"it pays $146 and records the shared completion flag with the welcome desk outcome")
	check(_count(state, "hotel_round", "baggie") == 4 and _count(state, "hotel_round", "taffy") == 2
		and _count(state, "lobby_account", "taffy") == 2 and _count(state, "across_bay", "baggie") == 4,
		"both sweets count towards every matching target")
	var replies := _texts(state, "maps:hotel_mirage:hotel_refill")
	check(state.flags.get("msg:round_thanks", false) and not state.flags.get("msg:pool_thanks", false) and replies.size() == 1
		and str(replies[0].text).contains("Three baggies and two taffy packs"), "the welcome desk reply links its refill and names its goods")
	var refill: Job = catalog["hotel_refill"].current(store.load_state())
	var terms := refill.quote(state)
	check(refill.option_id == "welcome_desk" and _goods(terms) == "3 baggies, 2 taffy packs" and int(terms.reward.cash) == 115
		and int(terms.seconds) == 140, "the saved refill is the welcome desk's mixed order")

	# An event that starts between preview and dispatch changes the refill's terms.
	var calendar := EventCalendar.shared()
	var halloween := Time.get_unix_time_from_datetime_string("2026-10-30T12:00:00")
	state.clock = halloween
	var before := refill.quote(state)
	calendar.enabled = true
	balance = state.cash
	check(runner.start("hotel_refill", halloween, "", before) == JobRunner.OFFER_CHANGED and state.count("baggie") == 3
		and state.contracts.is_empty() and state.cash == balance, "a refill card from before the event needs the new terms confirmed")
	var boosted := refill.quote(state)
	check(runner.start("hotel_refill", halloween, "", boosted).is_empty() and state.count("baggie") == 0,
		"confirming the new terms dispatches the refill")
	calendar.enabled = false
	if state.contracts.is_empty():
		return
	var deal: Dictionary = state.contracts[0]
	check(deal.option == "welcome_desk" and int(deal.reward.cash) > 115 and runner.settle(deal.uid, int(deal.due)).gain.cash == deal.reward.cash
		and state.cash == balance + int(deal.reward.cash), "the refill pays its event price after the event ends")


## Saves from before the hotel had options: a running delivery and a finished one.
func _old_hotel_saves(folder: String) -> void:
	var store := SaveStore.new(folder)
	var runner := _hotel_runner(store.save)
	var old := runner.state
	old.stock = {"baggie": 4, "taffy": 2}
	# The contract a build without options froze: no option field.
	var deal: Dictionary = catalog["round_hotel"].quote(old)
	check(not deal.has("option"), "the job's own quote carries no option, like an old contract")
	deal.merge({"uid": old.take_uid(), "started": clock, "due": clock + 135, "seed": 1, "sale": true,
		"vehicle": old.free_vehicle("car")})
	old.pay(deal.cost)
	old.contracts.append(deal)
	old.revision += 1
	check(store.save(old), "an old hotel contract saves")
	var balance := old.cash
	var state := store.load_state()
	runner = JobRunner.new(state, catalog, events, store.save, targets)
	check(state.contracts.size() == 1 and Job.of(catalog, state.contracts[0]).option_id == "welcome_desk",
		"an old running delivery reads as the welcome desk")
	if state.contracts.is_empty():
		return
	runner.tick(clock)
	check(not state.flags.has("msg:hotel_desk_sent"), "an old running delivery gets no late dispatch reply")
	_collect(runner, state.contracts[0])
	check(state.cash == balance + 146 and state.flags.get("done:round_hotel", false)
		and state.flags.get(Job.choice_flag("round_hotel", "welcome_desk"), false) and state.flags.get("msg:round_thanks", false),
		"it pays its saved deal once and yields the welcome desk reply")
	check(catalog["hotel_refill"].current(state).option_id == "welcome_desk", "and the welcome desk refill")

	# Finished before options existed: only the completion flag.
	var finished := GameState.new()
	finished.rep = GameState.LEVELS[6]
	finished.flags["done:round_hotel"] = true
	finished.flags["msg:round_thanks"] = true
	var refill: Job = catalog["hotel_refill"].current(finished)
	check(refill.option_id == "welcome_desk" and refill.title == "Refill the welcome trays", "a finished old save keeps the welcome desk refill")
	# A refill running from before options.
	var old_refill: Dictionary = catalog["hotel_refill"].quote(finished)
	old_refill.merge({"uid": "u900", "started": clock, "due": clock + 140, "seed": 2, "vehicle": ""})
	check(not old_refill.has("option") and Job.of(catalog, old_refill).title == "Refill the welcome trays",
		"an old running refill shows the welcome desk's name")


func _hotel_runner(save: Callable) -> JobRunner:
	var state := GameState.new()
	state.rep = GameState.LEVELS[6]
	state.cash = 20000
	state.flags["target:sample_run"] = true
	var runner := JobRunner.new(state, catalog, events, save, targets)
	runner.tick(clock)
	_finish(runner, "buy_lockup")
	_finish(runner, "buy_car")
	check(state.owns_vehicle("car") and state.contracts.is_empty() and state.level() == 7, "a level 7 save with a car")
	return runner


func _untouched(state: GameState, cash: int, baggies: int) -> bool:
	return state.cash == cash and state.count("baggie") == baggies and state.contracts.is_empty() \
		and not state.free_vehicle("car").is_empty() and not state.flags.has("done:round_hotel")


func _texts(state: GameState, link: String) -> Array[Dictionary]:
	return state.inbox.filter(func(m: Dictionary) -> bool: return m.link == link)


## "4 baggies, 2 taffy packs"
func _goods(deal: Dictionary) -> String:
	return Ledger.describe({"items": deal.cost.get("items", {})}, "", ", ")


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
	maps.actions_button.pressed.emit()
	await process_frame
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
	check(quote != null and quote.get_global_rect().end.y <= maps.sheet.get_global_rect().end.y + 1.0,
		"the terms fit before the description on a compact phone")
	check(ui.state.contracts.is_empty() and ui.state.cash == 0, "browsing and viewing targets spends nothing")
	ui.queue_free()
	await process_frame


## The two hotel offers on a compact phone, from Nico's text and from the pin.
func _hotel_phone(folder: String) -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(320, 568)
	var ui = PHONE.instantiate()
	ui.save_dir = folder
	ui.now_override = clock
	ui.settings.reduce_motion = true
	root.add_child(ui)
	await process_frame
	var state: GameState = ui.state
	state.rep = GameState.LEVELS[6]
	state.cash = 300
	state.stock = {"baggie": 6}
	state.add_asset(catalog["buy_car"].asset, "body_shop")
	ui.follow("maps:hotel_mirage:round_hotel")
	await process_frame
	await process_frame
	var maps = ui.apps["maps"]

	var picked: Control = maps.sheet_content.get_node_or_null("JobQuote")
	check(maps.selected == "hotel_mirage" and picked != null and picked.get_meta("option") == "pool_cart",
		"Nico's link selects the offer the player can dispatch")
	if picked == null:
		ui.queue_free()
		await process_frame
		return
	var shown := _card_text(picked)
	check(shown.contains("$112") and shown.contains("1 min 15 sec by car") and not shown.contains("Refill:"),
		"the base quote shows goods, pay and transport time")
	check(maps.action_button != null and maps.action_button.text == "Deliver · Pool cart", "the action names the selected spot")
	var screen := Rect2(Vector2.ZERO, Vector2(320, 568))
	check(screen.encloses(picked.get_global_rect()) and screen.encloses(maps.action_button.get_global_rect())
		and maps.sheet.find_children("*", "ScrollContainer", true, false).is_empty(), "the quote and action fit without scrolling")
	check(maps.board.is_visible_on_map("hotel_mirage"), "the hotel pin stays in view above the offer")
	maps.select("hotel_mirage")
	await process_frame
	check(maps.sheet_content.get_node("JobQuote").get_meta("option") == "pool_cart",
		"the hotel pin opens the same actionable quote")

	maps.actions_button.pressed.emit()
	await process_frame
	var desk := maps.sheet_content.get_node_or_null("Option_welcome_desk") as Button
	var pool := maps.sheet_content.get_node_or_null("Option_pool_cart") as Button
	check(desk != null and pool != null and desk.accessibility_name.contains("Needs 2 taffy packs")
		and maps.sheet.get_global_rect().encloses(desk.get_global_rect()) and maps.sheet.get_global_rect().encloses(pool.get_global_rect()),
		"the menu fits both options and explains what the welcome desk needs")
	if not desk or not pool:
		ui.queue_free()
		await process_frame
		return
	desk.pressed.emit()
	await process_frame
	picked = maps.sheet_content.get_node_or_null("JobQuote")
	var missing: Label = picked.find_child("Missing", true, false) if picked else null
	shown = _card_text(picked) if picked else ""
	check(picked != null and picked.get_meta("option") == "welcome_desk" and missing != null and missing.text == "Needs 2 taffy packs"
		and maps.action_button == null and maps.route_button == null, "the selected quote shows the blocker in place")
	var base_height: float = maps.sheet.size.y
	maps.fold(false)
	await process_frame
	await process_frame
	picked = maps.sheet_content.get_node_or_null("JobQuote")
	shown = _card_text(picked) if picked else ""
	check(shown.contains("4 baggies") and shown.contains("2 taffy packs") and shown.contains("$146")
		and shown.contains("2 min 15 sec by car") and shown.contains("You have 6 baggies, 0 taffy packs")
		and shown.contains("Refill: 3 baggies, 2 taffy packs for $115"), "the full mixed quote shows every term and the player's stock")
	maps.fold(true)
	await process_frame
	await process_frame
	check(maps.sheet_content.visible and is_equal_approx(maps.sheet.size.y, base_height),
		"folding returns to the base quote")
	maps.actions_button.pressed.emit()
	await process_frame
	check(maps.route_button != null and maps.route_button.text.begins_with("Get taffy packs"),
		"optional stock help is available in Actions")
	if maps.route_button:
		maps.route_button.pressed.emit()
		await process_frame
		check(maps.selected != "hotel_mirage", "the supplier help opens a taffy seller")
		check(ui.back() and ui.current == "maps" and maps.selected == "hotel_mirage", "Back returns to the hotel")
		await process_frame
		picked = maps.sheet_content.get_node_or_null("JobQuote")
		check(picked != null and picked.get_meta("option") == "welcome_desk", "the welcome desk stays selected")
	check(state.contracts.is_empty() and state.count("baggie") == 6 and not state.free_vehicle("car").is_empty() and state.cash == 300,
		"comparing offers and using stock help spends nothing and leaves the car free")

	maps.actions_button.pressed.emit()
	await process_frame
	maps.sheet_content.get_node("Option_pool_cart").pressed.emit()
	await process_frame
	var action: Button = maps.action_button
	check(action != null and action.text == "Deliver · Pool cart", "picking the pool cart brings back its dispatch")
	if action:
		action.pressed.emit()
		action.pressed.emit()
		await process_frame
	check(state.contracts.size() == 1 and state.contracts[0].get("option") == "pool_cart" and state.count("baggie") == 0
		and state.free_vehicle("car").is_empty() and maps.notice.is_empty(), "a double tap dispatches the pool cart once, without an error")
	check(state.flags.get("msg:hotel_cart_sent", false), "Nico replies about the pool cart")
	check(maps.sheet_content.get_node_or_null("Option_welcome_desk") == null and _sheet_text(maps).contains("Stock the pool cart"),
		"the running order shows the chosen spot, and the other offer is gone")
	check(ui.back() and ui.current == "home", "then Back leaves Maps")
	ui.queue_free()
	await process_frame


## With screen transitions on, a deep link builds the drawer while Maps is
## hidden. It must still open at full height with the pin in view.
func _hotel_phone_animated(folder: String) -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(320, 568)
	var ui = PHONE.instantiate()
	ui.save_dir = folder
	ui.now_override = clock
	ui.settings.reduce_motion = false
	root.add_child(ui)
	await process_frame
	var state: GameState = ui.state
	state.rep = GameState.LEVELS[6]
	state.stock = {"baggie": 6}
	state.add_asset(catalog["buy_car"].asset, "body_shop")
	ui.follow("maps:hotel_mirage:round_hotel")
	for k in 40:
		await process_frame
	var maps = ui.apps["maps"]
	var quote: Control = maps.sheet_content.get_node_or_null("JobQuote")
	check(quote != null and maps.sheet.get_global_rect().encloses(quote.get_global_rect())
		and maps.board.is_visible_on_map("hotel_mirage"), "after an animated deep link the full quote and pin are in view")
	maps.actions_button.pressed.emit()
	await process_frame
	check(maps.sheet_content.has_node("Option_welcome_desk") and maps.sheet_content.has_node("Option_pool_cart"),
		"the animated Maps drawer has the complete place menu")
	ui.queue_free()
	await process_frame


func _expired_offer_phone(folder: String) -> void:
	var sale := (catalog["arcade_sale"] as SaleJob).duplicate() as SaleJob
	sale.once = true
	sale.price_each = 45
	sale.id = "fixture_evening_sale"
	sale.seconds = 20
	sale.selling_scope = "arcade"
	sale.selling_rep_gain = 2
	var option := JobOption.new()
	option.id = "side_counter"
	option.title = "Evening counter sale"
	option.order_items = {"baggie": 1}
	option.order_price = 49
	sale.options = [option]
	var listing := (catalog["buy_stash_flat"] as AcquireJob).duplicate() as AcquireJob
	listing.id = "fixture_old_listing"
	listing.place = "former_leasing_office"
	listing.price = 30
	listing.seconds = 25

	var state := GameState.new()
	state.cash = 80
	state.stock["baggie"] = 2
	var offers := catalog.duplicate()
	offers[sale.id] = sale
	offers[listing.id] = listing
	var store := SaveStore.new(folder)
	var runner := JobRunner.new(state, offers, events, store.save)
	check(runner.start(sale.id, clock, option.id).is_empty() and runner.start(listing.id, clock).is_empty(),
		"two accepted offers save before the catalog changes")
	if state.contracts.size() != 2:
		return
	var sale_deal := state.contracts[0]
	var listing_deal := state.contracts[1]
	for field in ["title", "blurb", "card_kind", "purchase", "completion_flags"]:
		listing_deal.erase(field)
	state.revision += 1
	check(store.save(state), "a legacy closing can lack its ownership snapshot")

	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(320, 568)
	var ui = PHONE.instantiate()
	ui.save_dir = folder
	ui.now_override = clock + 10
	ui.settings.reduce_motion = true
	root.add_child(ui)
	await process_frame
	ui.follow(ui.contract_link(sale_deal))
	await process_frame
	var maps = ui.apps["maps"]
	var jobs := maps.find_child("ActiveJobs", true, false) as Button
	check(maps.showing_contract(str(sale_deal.uid)) and maps.action_button == null and jobs != null and jobs.is_visible_in_tree(),
		"a removed running offer is still visible at its pin and in Jobs")
	if jobs:
		jobs.pressed.emit()
		await process_frame
		var saved_sale := maps.find_child("ActiveJob_" + str(sale_deal.uid), true, false) as Button
		var saved_listing := maps.find_child("ActiveJob_" + str(listing_deal.uid), true, false) as Button
		check(saved_sale != null and saved_sale.accessibility_name.contains(option.title) and saved_listing != null,
			"Jobs retains the accepted choice title and shows the closing after its location was removed")

	ui.now_override = clock + 25
	ui.follow(ui.contract_link(sale_deal))
	await process_frame
	var payout := maps.find_child("TicketPayout", true, false) as Label
	check(payout != null and payout.text == "$49" and maps.action_button != null and maps.action_button.text == "Collect",
		"a retired offer shows its frozen payout and standard collection action")
	if maps.action_button:
		maps.action_button.pressed.emit()
	await process_frame
	check(ui.state.cash == 99 and ui.state.count("baggie") == 1 and ui.state.selling_rep("arcade") == 2
		and ui.state.flags.get("done:" + sale.id, false) and ui.state.flags.get(Job.choice_flag(sale.id, option.id), false),
		"collection applies the accepted cash, reputation and choice exactly once")
	ui.catalog[sale.id] = sale
	check(ui.start_job(sale.id) == "Done", "restoring a completed one-time offer keeps it closed")
	ui.follow(ui.contract_link(listing_deal))
	await process_frame
	payout = maps.find_child("TicketPayout", true, false) as Label
	check(payout != null and payout.text == "$30" and maps.action_button != null and maps.action_button.text == "Collect",
		"a missing property and listing expose the original deposit refund")
	if maps.action_button:
		maps.action_button.pressed.emit()
	await process_frame
	var reopened := SaveStore.new(folder).load_state()
	check(reopened.cash == 129 and reopened.assets.is_empty() and reopened.contracts.is_empty(),
		"the refund frees the location and survives reload")
	ui.queue_free()
	await process_frame


func _card_text(card: Node) -> String:
	var words := PackedStringArray()
	for label in card.find_children("*", "Label", true, false):
		words.append((label as Label).text)
	return " ".join(words)


func _sheet_text(maps: Node) -> String:
	return _card_text(maps.sheet_content)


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
