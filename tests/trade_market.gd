extends SceneTree
## Rotating offers, settlement and the phone's live trade drawer.

const PHONE := preload("res://game/main.tscn")
const CLOCK := 1800000000
var checks := 0
var failed := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		printerr("FAIL: ", description)


func _run() -> void:
	EventCalendar.shared().enabled = false
	var folder := "user://trade-test-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var cases := ["engine", "upgrade", "phone"]
	for sub in cases:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder.path_join(sub)))
	_market(folder.path_join("engine"))
	_route_upgrade(folder.path_join("upgrade"))
	await _phone(folder.path_join("phone"))
	for sub in cases:
		var path := folder.path_join(sub)
		for file in DirAccess.get_files_at(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path.path_join(file)))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(folder))
	print("%d checks, %d failed" % [checks, failed])
	quit(1 if failed else 0)


func _market(folder: String) -> void:
	var market := _fixture_market()
	var state := GameState.new()
	state.rep = 3600
	state.cash = 120
	state.stock = {"baggie": 8, "taffy": 6}
	var events := GameEvents.new()
	var store := SaveStore.new(folder)
	var runner := JobRunner.new(state, {}, events, store.save, [], market)
	var branch := market.visit("tide_pier", state)
	check(not branch.open and branch.greeting == "Welcome to reception.", "a locked branch has public dialogue")
	check(JobBoard.pin("tide_pier", state, {}, CLOCK, market) == JobBoard.Status.LOCKED
		and JobBoard.at("tide_pier", state, {}, CLOCK, market).is_empty(), "street reputation cannot reveal a buyer's orders")
	check(market.offer_at("night_window", state, CLOCK) == null, "the legal ingredient appears when there is a need")

	var first := market.offer_at("palm_arcade", state, CLOCK)
	var again := market.offer_at("palm_arcade", state, CLOCK + 59)
	check(first.id == again.id and Job.same_terms(first.quote(state), again.quote(state)), "one window recreates the same quote")
	check(runner.start(first.id, CLOCK + 60, "", first.quote(state)) == JobRunner.OFFER_CHANGED
		and state.cash == 120 and state.contracts.is_empty(), "an expired quote leaves balances and reservations alone")
	var current := market.offer_at("palm_arcade", state, CLOCK + 60)
	check(first.id != current.id and first.title != current.title, "the next window rotates the order")
	runner.store = func(_state: GameState) -> bool: return false
	var before := state.to_dict()
	check(runner.start(current.id, CLOCK + 60).begins_with("Couldn't save") and state.to_dict() == before,
		"a failed save releases the offer claim and restores inputs")
	runner.store = store.save
	check(runner.start(current.id, CLOCK + 60).is_empty(), "a current offer starts")
	if state.contracts.is_empty():
		events.free()
		return
	var accepted := state.contracts[0]
	check(market.offer_at("palm_arcade", state, CLOCK + 60) == null, "the accepted order is claimed for its window")
	var switched := market.offer_at("palm_arcade", state, CLOCK + 120)
	check(switched != null and runner.start(switched.id, CLOCK + 120) == Job.LOCATION_BUSY, "a new offer respects the active site")

	state = store.load_state()
	runner = JobRunner.new(state, {}, events, store.save, [], market)
	check(market.offer_at("palm_arcade", state, CLOCK + 60) == null, "the claimed window survives a restart")
	var due := int(accepted.due)
	var result := runner.settle(str(accepted.uid), due)
	check(not result.is_empty() and state.cash == 120 + int(accepted.reward.cash), "accepted terms pay after expiry")
	check(runner.settle(str(accepted.uid), due).is_empty() and state.selling_rep("hotel_group") == 2, "a completed sale earns scope credit once")
	check(state.customer_loyalty.get("palm_arcade", 0) == 1 and state.customer_loyalty.get("tide_pier", 0) == 0,
		"loyalty belongs to the actual buyer")
	check(market.visit("tide_pier", state).greeting == "The kitchen has an order." and market.offer_at("tide_pier", state, due) != null,
		"the allied branch reveals its own offer after the shared sale")
	check(market.offer_at("halo_lobby", state, due) == null and state.selling_rep("halo_lobby") == 0,
		"an independent buyer retains its own standing")
	check(state.knows_ingredient("milk") and market.offer_at("night_window", state, due) is PickupJob,
		"a qualifying order reveals the legal supplier")
	state.rep = 0
	check(market.offer_at("night_window", state, due) != null, "legal purchases have no reputation gate")
	var small := market.offer_at("tide_pier", state, due) as SaleJob
	state.trade_capacity["tide_pier"] = 2
	var bulk := market.offer_at("tide_pier", state, due) as SaleJob
	check(small.amount == 1 and bulk.amount == 2 and int(bulk.reward(state).cash) == int(small.reward(state).cash) * 2,
		"route capacity increases quantities and preserves the unit price")
	var original := market.offer_at("palm_arcade", state, due)
	var dairy := market.offer_at("night_window", state, due)
	check(runner.start(original.id, due).is_empty() and runner.start(bulk.id, due).is_empty()
		and runner.start(dairy.id, due).is_empty() and state.contracts.size() == 3,
		"two affiliated buyers and a legal supplier can work concurrently")
	var loaded := store.load_state()
	check(loaded.knows_ingredient("milk") and loaded.customer_loyalty.get("palm_arcade", 0) == 1
		and loaded.trade_capacity.get("tide_pier", 0) == 2, "trade state reloads with the jobs and stock")
	events.free()


func _route_upgrade(folder: String) -> void:
	const WHARF := "marco_wharf"
	var market := TradeMarket.new()
	market.locations[WHARF] = load("res://data/trade/marco_wharf.tres")
	var state := GameState.new()
	state.cash = 2000
	var store := SaveStore.new(folder)
	var events := GameEvents.new()
	var runner := JobRunner.new(state, {}, events, store.save, [], market)
	var normal := market.offer_at(WHARF, state, CLOCK) as PickupJob
	var upgrade := market.upgrade_at(WHARF, state)
	check(upgrade != null and upgrade.price == 240 and upgrade.capacity == 2, "the Wharf quotes the first upgrade")
	assert(normal != null and upgrade != null)
	check(runner.start(normal.id, CLOCK).is_empty() and runner.start(upgrade.id, CLOCK) == Job.LOCATION_BUSY,
		"an upgrade shares the stock pickup's site reservation")
	var pickup: Dictionary = state.contracts[0]
	var now := int(pickup.due)
	check(not runner.settle(pickup.uid, now).is_empty(), "collecting the lot frees the Wharf")
	var before := state.to_dict()
	runner.store = func(_state: GameState) -> bool: return false
	check(runner.start(upgrade.id, now).begins_with("Couldn't save") and state.to_dict() == before,
		"a failed upgrade start leaves cash and the site intact")
	runner.store = store.save
	check(runner.start(upgrade.id, now).is_empty() and state.cash == 2000 - normal.price - 240
		and state.trade_capacity.get(WHARF, 1) == 1 and state.active_at(WHARF) == 1,
		"the player pays at acceptance and waits for the capacity")
	var pending: Dictionary = state.contracts[0]
	check(not pending.has("market_window") and market.offer_at(WHARF, state, now) == null,
		"the accepted upgrade preserves the lot's window claim")
	state = store.load_state()
	runner = JobRunner.new(state, {}, events, store.save, [], market)
	now = int(pending.due)
	check(state.active_at(WHARF) == 1 and runner.settle(pending.uid, now - 1).is_empty(),
		"the upgrade survives a restart with its original timer")
	before = state.to_dict()
	runner.store = func(_state: GameState) -> bool: return false
	check(runner.settle(pending.uid, now).is_empty() and state.to_dict() == before,
		"a failed collection preserves the paid contract and old capacity")
	runner.store = store.save
	check(not runner.settle(pending.uid, now).is_empty() and runner.settle(pending.uid, now).is_empty()
		and state.trade_capacity.get(WHARF, 1) == 2 and state.active_at(WHARF) == 0,
		"collecting applies the upgrade and frees the location exactly once")
	check(market.offer_at(WHARF, state, now) == null and runner.start(upgrade.id, now) == JobRunner.OFFER_CHANGED,
		"collection neither reopens the stock window nor accepts the old tier")
	var second := market.upgrade_at(WHARF, state)
	check(second != null and second.price == 650 and second.capacity == 3, "the next tier has its own quote")
	assert(second != null)
	check(runner.start(second.id, now).is_empty(), "the next upgrade can start after collection")
	var final: Dictionary = state.contracts[0]
	check(not runner.settle(final.uid, int(final.due)).is_empty() and market.upgrade_at(WHARF, state) == null,
		"the finished route has no further upgrades")
	var loaded := store.load_state()
	var next_window := market.window_end(WHARF, CLOCK)
	var base := market.offer_at(WHARF, GameState.new(), next_window) as PickupJob
	var larger := market.offer_at(WHARF, loaded, next_window) as PickupJob
	check(loaded.trade_capacity.get(WHARF, 1) == 3 and larger.amount == base.amount * 3 and larger.price == base.price * 3,
		"the larger future lots survive a restart and keep their unit price")
	events.free()


func _fixture_market() -> TradeMarket:
	var market := TradeMarket.new()
	var first := _location("palm_arcade", "hotel_group", 0)
	first.offers = [_sale("trial_sugar", "baggie", 2), _sale("trial_taffy", "taffy", 2)]
	var branch := _location("tide_pier", "hotel_group", 2)
	var order := _sale("counter_order", "baggie", 2)
	order.reveals_ingredient = "milk"
	branch.offers = [order]
	var independent := _location("halo_lobby", "", 2)
	independent.offers = [_sale("independent_order", "taffy", 2)]
	var dairy := _location("night_window", "", 999)
	dairy.legal_supplier = true
	dairy.unlock_ingredient = "milk"
	var pickup := PickupJob.new()
	pickup.id = "milk"
	pickup.title = "Milk pickup"
	pickup.item = "milk"
	pickup.price = 20
	dairy.offers = [pickup]
	for profile in [first, branch, independent, dairy]:
		market.locations[profile.id] = profile
	return market


func _location(id: String, scope: String, reputation: int) -> TradeLocation:
	var place := TradeLocation.new()
	place.id = id
	place.public_greeting = "Welcome to reception."
	place.trade_greeting = "The kitchen has an order."
	place.refresh_seconds = 60
	place.selling_scope = scope
	place.minimum_selling_rep = reputation
	return place


func _sale(id: String, item: String, reputation: int) -> SaleJob:
	var order := SaleJob.new()
	order.id = id
	order.title = id.capitalize()
	order.item = item
	order.seconds = 85
	order.selling_rep_gain = reputation
	return order


func _phone(folder: String) -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(320, 568)
	var ui = PHONE.instantiate()
	ui.save_dir = folder
	ui.now_override = CLOCK
	ui.settings.reduce_motion = true
	ui.settings.large_text = true
	root.add_child(ui)
	await process_frame
	ui.state.stock["baggie"] = 8
	ui.state.stock["taffy"] = 6
	var offer: Job = ui.runner.market.offer_at("violet_yard", ui.state, CLOCK)
	check(offer != null, "a rotating buyer is available on the existing map")
	if offer:
		ui.follow("maps:violet_yard:" + offer.id)
		await process_frame
		var maps = ui.apps["maps"]
		var clock := maps.find_child("MarketClock", true, false) as Label
		check(clock != null and maps.action_button != null and maps.action_button.text == "Start sale",
			"the Maps offer shows its acceptance countdown and action")
		var quote: Control = maps.sheet_content.get_node_or_null("JobQuote")
		check(quote != null and maps.sheet.get_global_rect().encloses(quote.get_global_rect()),
			"the complete rotating quote fits a compact phone with Large Text")
		var cutoff: int = int(offer.market_window.ends)
		ui.now_override = cutoff
		maps.tick(cutoff)
		await process_frame
		var current: Job = ui.runner.market.offer_at("violet_yard", ui.state, cutoff)
		check(current != null and current.id != offer.id and maps.action_button != null,
			"the open drawer updates when an offer expires")
		if maps.action_button:
			maps.action_button.pressed.emit()
		await process_frame
		check(ui.state.contracts.size() == 1 and ui.state.contracts[0].job == current.id,
			"tapping the live Maps button starts the refreshed offer")
	await _phone_upgrade(ui)
	await _supplier_link(ui)
	await _static_offer_after_save(ui)
	await _production_entry(ui)
	await _nested_supplier_links(ui)
	await _incoming_stock_link(ui)
	await _owned_den_card(ui)
	await _place_actions_pages(ui)
	_pin_status(ui.apps["maps"].board.markers["palm_arcade"])
	ui.queue_free()
	await process_frame


func _phone_upgrade(ui) -> void:
	ui.state.cash = 1000
	ui.follow("maps:marco_wharf")
	await process_frame
	var maps = ui.apps["maps"]
	var upgrade: RouteUpgradeJob = ui.runner.market.upgrade_at("marco_wharf", ui.state)
	await _open_actions(maps)
	var row: Button = maps.sheet_content.get_node_or_null("Row_" + upgrade.id)
	check(row != null and maps.sheet.get_global_rect().encloses(row.get_global_rect()),
		"the current business offers its upgrade in the Actions menu")
	if not row:
		return
	row.pressed.emit()
	await process_frame
	var quote: Control = maps.sheet_content.get_node_or_null("JobQuote")
	check(quote != null and maps.sheet.get_global_rect().encloses(quote.get_global_rect())
		and maps.action_button != null and maps.action_button.text == "Upgrade route",
		"the route quote and action fit at 320 × 568 with Large Text")
	var offer: Job = ui.runner.market.offer_at("marco_wharf", ui.state, ui.now())
	await _open_actions(maps)
	var lot: Button = maps.sheet_content.get_node_or_null("Row_" + offer.id)
	check(lot != null and maps.sheet.get_global_rect().encloses(lot.get_global_rect()),
		"the lot is accessible from the same place menu")
	maps.actions_button.pressed.emit()
	await process_frame
	if not maps.action_button:
		return
	maps.action_button.pressed.emit()
	await process_frame
	var deals: Array[Dictionary] = ui.state.contracts
	var index := deals.find_custom(func(deal: Dictionary) -> bool: return deal.job == upgrade.id)
	check(index >= 0, "the Maps action starts paid dispatch work")
	if index < 0:
		return
	ui.now_override = int(deals[index].due)
	maps.tick(ui.now_override)
	await process_frame
	check(maps.action_button != null and maps.action_button.text == "Collect", "the route ticket uses the same collect action")
	if maps.action_button:
		maps.action_button.pressed.emit()
		await process_frame
	check(ui.state.trade_capacity.get("marco_wharf", 1) == 2, "collection from Maps activates the upgrade")


func _supplier_link(ui) -> void:
	var market := _fixture_market()
	var customer: TradeLocation = market.locations["tide_pier"]
	customer.refresh_seconds = 1800
	customer.offers = [_sale("milk_order", "milk", 2)]
	ui.runner.market = market
	ui.state.selling_reputation["hotel_group"] = 2
	ui.state.flags["ingredient:milk"] = true
	ui.now_override = CLOCK + 600
	var sale := market.offer_at("tide_pier", ui.state, ui.now())
	ui.follow("maps:tide_pier:" + sale.id)
	await process_frame
	var maps = ui.apps["maps"]
	check(maps.route_button == null and maps.actions_button.visible, "a blocked offer keeps its optional help in Actions")
	await _open_actions(maps)
	check(maps.route_button != null and maps.route_button.text.begins_with("Get milk cartons"),
		"a blocked milk order links to a rotating legal supplier")
	if not maps.route_button:
		return
	var before: Dictionary = ui.state.to_dict()
	ui.now_override += 60
	maps.route_button.pressed.emit()
	await process_frame
	check(maps.selected == "tide_pier" and maps.route_button != null, "an expired supplier link refreshes in place")
	if not maps.route_button:
		return
	var pickup := market.offer_at("night_window", ui.state, ui.now())
	maps.route_button.pressed.emit()
	await process_frame
	check(maps.selected == "night_window" and maps.focus_job == pickup.id and maps.action_button != null
		and maps.action_button.text == "Start pickup", "the refreshed shortcut opens the current pickup")
	check(ui.back() and maps.selected == "tide_pier" and maps.focus_job == sale.id, "Back returns to the same order")
	check(ui.state.cash == before.cash and ui.state.stock == before.stock
		and ui.state.contracts == before.contracts, "following a supplier link spends and reserves nothing")


func _static_offer_after_save(ui) -> void:
	ui.runner.market = TradeMarket.shared()
	ui.state.stock["baggie"] = 6
	ui.follow("maps:palm_arcade:arcade_sale")
	await process_frame
	var maps = ui.apps["maps"]
	var revision: int = ui.state.revision
	ui.state.inbox.append({"uid": ui.state.take_uid(), "contact": "lio", "text": "See you around.",
		"at": ui.now(), "read": false})
	ui.runner.mark_read("lio")
	check(ui.state.revision > revision, "an inbox save advances the revision while a regular sale is open")
	maps.tick(ui.now())
	await process_frame
	if maps.action_button:
		maps.action_button.pressed.emit()
		await process_frame
	check(ui.state.contracts.any(func(deal: Dictionary) -> bool: return deal.job == "arcade_sale")
		and maps.notice.is_empty(), "the first tap starts a regular sale after an unrelated save")


func _production_entry(ui) -> void:
	ui.follow("maps:stack_calle_ocho")
	await process_frame
	var maps = ui.apps["maps"]
	var pay := maps.sheet_content.find_child("PayValue", true, false) as Label
	check(pay != null and pay.get_parent().get_parent() is HBoxContainer
		and pay.text.contains("milkshake"), "the compact quote gives a long product name a full row")
	await _open_actions(maps)
	check(maps.route_button != null and maps.route_button.text == "Find a den",
		"a finished-product order can point a player without property to a den")
	if not maps.route_button:
		return
	var cash_before: int = ui.state.cash
	maps.route_button.pressed.emit()
	await process_frame
	check(ui.current == "estate" and ui.apps["estate"].highlight == "buy_stash_flat"
		and ui.state.cash == cash_before and ui.state.assets.is_empty(),
		"the order opens the den listing for inspection")
	check(ui.back() and maps.selected == "stack_calle_ocho", "Back returns from the listing to the buyer")

	ui.state.add_asset((ui.catalog["buy_safe_house"] as AcquireJob).asset, "safe_house")
	ui.state.den_at("safe_house")["station"] = "confectionery"
	ui.state.den_at("safe_house")["batches"] = 2
	maps.refresh(ui.now())
	await process_frame
	await _open_actions(maps)
	if not maps.route_button:
		check(false, "the buyer can show a station switch if all dens are equipped")
		return
	maps.route_button.pressed.emit()
	await process_frame
	var brief: Label = maps.sheet_content.get_node_or_null("JobBrief")
	check(maps.focus_job == "setup~safe_house~drinks~1" and maps.action_button != null
		and maps.action_button.text == "Switch station" and brief != null and brief.text.contains("batch upgrade"),
		"the switch quote explains which equipment investment it replaces")
	check(ui.back() and maps.selected == "stack_calle_ocho", "Back returns from the station quote to the buyer")

	ui.state.add_asset((ui.catalog["buy_stash_flat"] as AcquireJob).asset, "stash_flat")
	maps.refresh(ui.now())
	await process_frame
	await _open_actions(maps)
	if not maps.route_button:
		check(false, "the buyer can open station setup at the newly available flat")
		return
	maps.route_button.pressed.emit()
	await process_frame
	check(maps.focus_job == "setup~stash_flat~drinks~1" and maps.action_button != null
		and maps.action_button.text == "Install station", "the order prefers an idle, unfitted den")
	if not maps.action_button:
		return
	maps.action_button.pressed.emit()
	await process_frame
	var installation: Dictionary = {}
	for deal: Dictionary in ui.state.contracts:
		if deal.job == "setup~stash_flat~drinks~1":
			installation = deal
			break
	check(not installation.is_empty(), "installation starts only after taking the setup action")
	if installation.is_empty():
		return
	ui.follow("maps:stack_calle_ocho")
	await process_frame
	await _open_actions(maps)
	check(maps.route_button != null and maps.route_button.text == "View station installation",
		"the buyer leads back to an installation already underway")
	if not maps.route_button:
		return
	maps.route_button.pressed.emit()
	await process_frame
	check(maps.focus_job == installation.job and maps.selected == "stash_flat",
		"the shortcut brings the paid installation into view")
	ui.now_override = int(installation.due)
	maps.tick(ui.now_override)
	await process_frame
	if maps.action_button and maps.action_button.text == "Collect":
		maps.action_button.pressed.emit()
		await process_frame
	check(ui.state.den_at("stash_flat").get("station", "") == "drinks" and ui.state.knows_ingredient("milk")
		and ui.state.den_at("safe_house").get("batches", 0) == 2,
		"collection fits the new station and preserves the existing bench")
	check(ui.back() and maps.selected == "stack_calle_ocho", "the buyer stays in the trail after station collection")


func _nested_supplier_links(ui) -> void:
	ui.follow("maps:stack_calle_ocho")
	await process_frame
	var maps = ui.apps["maps"]
	await _open_actions(maps)
	check(maps.route_button != null and maps.route_button.text.begins_with("Get milkshakes"),
		"an order with missing products can open the equipped den")
	if not maps.route_button:
		return
	maps.route_button.pressed.emit()
	await process_frame
	var result: Label = maps.sheet_content.find_child("GetValue", true, false)
	check(result != null and result.get_line_count() == 1, "the compact Large Text quote keeps the recipe result on one line")
	await _open_actions(maps)
	check(maps.focus_job == "recipe~stash_flat~milkshake" and maps.route_button != null
		and maps.route_button.text.begins_with("Get milk cartons"), "the recipe can link onward to its own ingredient")
	if not maps.route_button:
		return
	maps.route_button.pressed.emit()
	await process_frame
	check(maps.selected == "dairy_farm", "the ingredient shortcut opens the dairy")
	check(ui.back() and maps.focus_job == "recipe~stash_flat~milkshake", "Back returns to the recipe")
	check(ui.back() and maps.selected == "stack_calle_ocho", "a second Back returns to the original buyer")


func _incoming_stock_link(ui) -> void:
	ui.state.den_at("safe_house")["station"] = "drinks"
	ui.state.stock["milk"] = 3
	ui.state.stock["sugar_syrup"] = 3
	var recipe := "recipe~stash_flat~milkshake"
	var started: String = ui.start_job(recipe)
	check(started.is_empty(), "a milkshake batch is underway with a second kitchen free")
	if not started.is_empty():
		return
	var batch: Dictionary = ui.state.contracts[-1]
	ui.state.trade_capacity["stack_calle_ocho"] = 2
	ui.follow("maps:stack_calle_ocho")
	await process_frame
	var maps = ui.apps["maps"]
	await _open_actions(maps)
	check(maps.route_button != null and maps.route_button.text == "Get milkshakes at Safe House",
		"the buyer can still point to another producer if the incoming batch falls short")

	ui.state.stock["milkshake"] = 1
	maps.refresh(ui.now())
	await process_frame
	var incoming: bool = maps.route_button != null and maps.route_button.text == "View stock at Stash Flat"
	check(incoming, "the buyer points to the running batch when it covers the rest of the order")
	if not incoming:
		return
	maps.route_button.pressed.emit()
	await process_frame
	check(maps.selected == "stash_flat" and maps.showing_contract(batch.uid) and ui.state.count("milk") == 2,
		"opening the batch selects its ticket without spending ingredients")
	check(ui.back() and maps.selected == "stack_calle_ocho", "Back returns to the buyer while the batch runs")

	ui.now_override = int(batch.due)
	maps.refresh(ui.now())
	await process_frame
	await _open_actions(maps)
	var ready: bool = maps.route_button != null and maps.route_button.text == "Ready at Stash Flat"
	check(ready, "the buyer indicates when the existing batch is ready to collect")
	if not ready:
		return
	maps.route_button.pressed.emit()
	await process_frame
	var collectable: bool = (maps.showing_contract(batch.uid) and maps.action_button != null
		and maps.action_button.text == "Collect")
	check(collectable, "ready stock opens the collection ticket")
	if not collectable:
		return
	maps.action_button.pressed.emit()
	await process_frame
	check(ui.back() and maps.selected == "stack_calle_ocho" and ui.state.count("milkshake") == 2
		and maps.route_button == null and maps.action_button != null and maps.action_button.text == "Start sale",
		"collecting fills the order and leaves the sale available")


func _owned_den_card(ui) -> void:
	const LISTING := "buy_safe_house"
	const WORK := "recipe~safe_house~milkshake"
	var started: String = ui.start_job(WORK)
	check(started.is_empty(), "an equipped property has a running batch to show in Real Estate")
	if not started.is_empty():
		return
	var batch: Dictionary = ui.state.contracts[-1]
	var stock_before: int = ui.state.count("milkshake")
	var cash_before: int = ui.state.cash
	ui.open_app("estate")
	await process_frame
	var estate = ui.apps["estate"]
	var card: Control = estate.cards[LISTING]
	var equipment := card.find_child("DenEquipment", true, false) as Label
	var status := card.find_child("DenJob", true, false) as Label
	var route := card.find_child("DenMap", true, false) as Button
	check(equipment != null and equipment.text.contains("Drinks station") and equipment.text.contains("2× batches")
		and card.find_child("ListingPrice", true, false) == null,
		"the owned den card shows its real equipment and batch size in place of the listing price")
	check(status != null and status.text.contains("Blend a milkshake") and status.text.contains("ready in"),
		"the property names its current production job and remaining time")
	var unopened: Control = estate.cards["buy_warehouse"]
	check(unopened.find_child("ListingPrice", true, false) is Label, "unowned properties still show the asking price")
	if not status or not route:
		return
	ui.now_override = int(batch.due) - 4
	estate.tick(ui.now_override)
	check(status.text.ends_with("4 sec"), "the den countdown updates without reopening Real Estate")
	route.pressed.emit()
	await process_frame
	var maps = ui.apps["maps"]
	check(maps.selected == "safe_house" and maps.showing_contract(batch.uid)
		and ui.state.cash == cash_before and ui.state.count("milkshake") == stock_before,
		"the property opens its exact job ticket without charging or collecting")
	check(ui.back() and ui.current == "estate" and estate.highlight == LISTING,
		"Back restores the owned property on the Real Estate page")

	ui.now_override = int(batch.due)
	estate.refresh(ui.now())
	await process_frame
	card = estate.cards[LISTING]
	status = card.find_child("DenJob", true, false) as Label
	route = card.find_child("DenMap", true, false) as Button
	check(status != null and status.text.contains("Ready to collect") and route != null,
		"the den card shows when the batch is ready")
	if not route:
		return
	route.pressed.emit()
	await process_frame
	check(maps.showing_contract(batch.uid) and maps.action_button != null and maps.action_button.text == "Collect",
		"the ready badge leads to the regular collection action")
	if not maps.action_button or maps.action_button.text != "Collect":
		return
	maps.action_button.pressed.emit()
	await process_frame
	check(ui.back() and ui.current == "estate" and ui.state.count("milkshake") == stock_before + 2,
		"collecting pays the batch and returns to the property")
	card = estate.cards[LISTING]
	route = card.find_child("DenMap", true, false) as Button
	check(route != null and route.text == "Open in Maps" and card.find_child("DenJob", true, false) == null,
		"an idle den links to the workshop and clears settled work")


func _open_actions(maps) -> void:
	if maps.actions_button.visible and not maps._menu_open:
		maps.actions_button.pressed.emit()
		await process_frame


func _place_actions_pages(ui) -> void:
	ui.state.rep = GameState.LEVELS[9]
	ui.follow("maps:tide_pier:pier_pickup")
	await process_frame
	var maps = ui.apps["maps"]
	await _open_actions(maps)
	var next := maps.sheet_content.find_child("NextPage", true, false) as Button
	check(next != null and not next.disabled and maps.sheet.find_children("*", "ScrollContainer", true, false).is_empty(),
		"a busy location pages its Actions menu without a scroll view")
	if next == null or next.disabled:
		return
	next.pressed.emit()
	await process_frame
	var previous := maps.sheet_content.find_child("PreviousPage", true, false) as Button
	var options: Array[Node] = maps.sheet_content.find_children("Row_*", "Button", false, false)
	var later := options[-1] as Button if not options.is_empty() else null
	check(previous != null and not previous.disabled and later != null
		and maps.sheet.get_global_rect().encloses(later.get_global_rect()),
		"the next page keeps later options in reach")
	if later:
		var job_id := str(later.name).trim_prefix("Row_")
		later.pressed.emit()
		await process_frame
		check(maps.selected == "tide_pier" and maps.focus_job == job_id and not maps._menu_open,
			"an action on the next page opens that offer in place")


func _pin_status(pin: PinButton) -> void:
	pin.show_state(JobBoard.Status.IDLE, 0.0, false)
	check(pin.visible and pin.accessibility_name.ends_with("no current offers"),
		"a business with a claimed offer still has a readable and visitable pin")
	pin.show_state(JobBoard.Status.AVAILABLE, 0.0, false)
	check(pin.accessibility_name.ends_with("job available"), "an available pin announces its offer")
	pin.show_state(JobBoard.Status.RUNNING, 0.0, false)
	check(pin.accessibility_name.ends_with("job running"), "a running pin announces the active job")
