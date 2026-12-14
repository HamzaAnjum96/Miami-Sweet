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
	for sub in ["engine", "phone"]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder.path_join(sub)))
	_market(folder.path_join("engine"))
	await _phone(folder.path_join("phone"))
	for sub in ["engine", "phone"]:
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
		check(quote != null and maps.sheet_scroll.get_global_rect().encloses(quote.get_global_rect()),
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
	ui.queue_free()
	await process_frame
