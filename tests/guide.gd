extends SceneTree
## Lio's leads: the data holds together, a save always has a lead from the
## first launch to the late game, each lead finishes on the right thing, and Lio
## texts each lead once.
##   godot --headless --script res://tests/guide.gd

var failed := 0
var checks := 0
var catalog: Dictionary


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failed += 1
		printerr("FAIL: " + message)


func _initialize() -> void:
	EventCalendar.shared().enabled = false
	catalog = Catalog.load_jobs()
	_data()
	_order()
	_texts()
	_alternate_opening()
	print("%d checks, %d failed" % [checks, failed])
	quit(1 if failed else 0)


func _data() -> void:
	var leads := Guide.leads()
	var city := Guide.city()
	var assets := Catalog.load_folder("res://data/assets")
	check(leads.size() >= 20, "Lio has leads from the tutorial to level 10")
	var orders := {}
	for lead in leads:
		check(not orders.has(lead.order), "%s has its own place in the order" % lead.id)
		orders[lead.order] = true
		check(not lead.title.is_empty() and not lead.text.is_empty(), "%s has a title and a text" % lead.id)
		check(lead.jobs.is_empty() != lead.link.is_empty(), "%s points at jobs or a link, not both" % lead.id)
		for job_id in lead.jobs:
			var job: Job = catalog.get(job_id)
			check(job != null and (job.once or lead.order < 50), "%s's step %s is a one-time job, or the opening's repeatable work" % [lead.id, job_id])
			check(job == null or city.place(job.place) != null, "%s's step %s has a place on the map" % [lead.id, job_id])
		var parts := lead.link.split(":")
		match parts[0]:
			"maps":
				check(city.place(parts[1]) != null, "%s links to a real place" % lead.id)
				check(parts.size() < 3 or catalog.has(parts[2]), "%s links to a real job" % lead.id)
			"estate":
				check(catalog.get(parts[1]) is AcquireJob, "%s links to a real listing" % lead.id)
			"stash", "calendar", "":
				pass
			_:
				check(false, "%s has an unknown link %s" % [lead.id, lead.link])
		check(lead.done_owns.is_empty() or assets.has(lead.done_owns), "%s finishes on a real asset" % lead.id)
		check(lead.done_seen.is_empty() or city.place(lead.done_seen) != null, "%s finishes on a real place" % lead.id)
		check(lead.done_rep == 0 or lead.done_rep > lead.min_rep, "%s can open before it times out" % lead.id)


## Plays the milestones by setting what the player has done.
func _order() -> void:
	var state := GameState.new()
	_expect(state, "meet_lio", "a new game starts with meeting Lio")
	check(_lead(state).title == "Meet Lio at the Night Window" and _lead(state).link == "maps:night_window:tut_meet",
		"which names the stop and links to the job")
	state.flags["done:tut_meet"] = true
	_expect(state, "first_run", "then running Lio's sale for cash")
	check(_lead(state).link == "maps:night_window:lio_catch_up", "at the Night Window")
	state.flags["did:lio_catch_up"] = true
	_expect(state, "own_stock", "then buying sugar of your own")
	check(_lead(state).link == "maps:tide_pier:pier_pickup", "at Tide Pier")
	state.flags["did:pier_pickup"] = true
	_expect(state, "first_sale", "then selling it")
	check(_lead(state).link == "maps:palm_arcade:arcade_sale", "at Palm Arcade")
	state.flags["did:arcade_sale"] = true
	_expect(state, "stock_shelves", "then holding six baggies")
	var legacy := GameState.new()
	for job in ["tut_meet", "tut_pickup", "tut_sale"]:
		legacy.flags["done:" + job] = true
	_expect(legacy, "stock_shelves", "a save that finished the old opening skips the new one")
	check(_lead(state).link == "maps:tide_pier:pier_pickup", "with the pier pickup")
	state.flags["target:sample_run"] = true
	_expect(state, "targets", "with nothing left at level 1, Lio points at the targets")

	_level(state, 2)
	_expect(state, "rosa_tasting", "level 2 brings Rosa's tasting")
	check(_lead(state).title == "Meet Rosa for the tasting at Night Window", "naming the first step and its place")
	state.flags["done:sample_brief"] = true
	check(_lead(state).job == "sample_stock" and _lead(state).place == "tide_pier", "and following her chain step by step")
	_level(state, 3)
	_expect(state, "rosa_tasting", "a chain the player has started stays the lead past its level")
	for job in ["sample_stock", "sample_tasting"]:
		state.flags["done:" + job] = true
	_expect(state, "office_account", "then level 3 brings the office account")
	for job in ["account_pickup", "account_trial", "account_signoff"]:
		state.flags["done:" + job] = true
	_expect(state, "violet_yard", "then a look at Violet Yard")
	state.flags[Guide.seen_flag("violet_yard")] = true
	_expect(state, "targets", "which finishes once the player has looked")

	_level(state, 4)
	_expect(state, "meet_marco", "level 4 brings Marco")
	state.flags["done:meet_marco"] = true
	state.flags["met_marco"] = true
	_expect(state, "first_den", "then a den")
	check(_lead(state).link == "estate:buy_stash_flat" and _lead(state).quiet, "from the listing, which Dina already texts")
	_own(state, "stash_flat")
	_expect(state, "prep_room", "then the Prep Room")
	for job in ["prep_brick", "prep_split", "prep_bulk"]:
		state.flags["done:" + job] = true

	_level(state, 5)
	_expect(state, "garage", "level 5 starts with a garage")
	_own(state, "lockup")
	_expect(state, "car", "then a car")
	_own(state, "car")
	_expect(state, "across_bay", "then the club delivery")
	for job in ["bay_brief", "bay_loading", "bay_delivery"]:
		state.flags["done:" + job] = true

	_level(state, 6)
	_expect(state, "lantern_steps", "level 6 points at Lantern Steps")
	_level(state, 7)
	_expect(state, "hotel_round", "level 7 brings Nico's hotel round, and Lantern Steps times out")
	for job in ["round_brief", "round_club", "round_hotel"]:
		state.flags["done:" + job] = true
	_expect(state, "safe_house", "then the Safe House listing")
	_level(state, 8)
	_expect(state, "van", "level 8 starts with a van")
	_own(state, "van")
	_expect(state, "port_contract", "then the freight contract")
	for job in ["freight_brief", "freight_load", "freight_delivery"]:
		state.flags["done:" + job] = true
	_level(state, 9)
	_expect(state, "star_island", "level 9 points at Star Island")
	_level(state, 10)
	_expect(state, "big_table", "level 10 brings Rosa's Big Table")
	for job in ["table_brief", "table_taffy", "table_showcase"]:
		state.flags["done:" + job] = true
	_expect(state, "warehouse", "then the Port Warehouse")
	_own(state, "warehouse")
	_expect(state, "targets", "and finally the targets again")

	# A save that skipped a level's work still gets that level's lead.
	for level in range(1, GameState.LEVELS.size() + 1):
		var fresh := GameState.new()
		fresh.flags["done:tut_meet"] = true
		for job in ["lio_catch_up", "pier_pickup", "arcade_sale"]:
			fresh.flags["did:" + job] = true
		fresh.rep = GameState.LEVELS[level - 1]
		var lead := _lead(fresh)
		check(not lead.is_empty() and lead.id != "targets", "a level %d save with nothing done has a lead" % level)
		var place := Guide.city().place(str(lead.get("place", "")))
		check(place != null or str(lead.get("link", "")) in ["stash", "calendar"], "and it points somewhere real (%s)" % lead)
		if level == 3:
			check(lead.id == "office_account", "an untouched chain from level 2 gives way at level 3")
		elif level >= 6:
			check(lead.id == "garage", "from level 6 on, a save with no garage is pointed at one first (level %d)" % level)


func _texts() -> void:
	var state := GameState.new()
	var events := GameEvents.new()
	var saved := func(_s: GameState) -> bool: return true
	var runner := JobRunner.new(state, catalog, events, saved)
	var t := 1_800_000_000
	var first := runner.tick(t)
	check(first.size() == 1 and first[0].contact == "lio" and first[0].link == "maps:night_window:tut_meet",
		"a new game gets Lio's first lead")
	check(runner.tick(t + 60).is_empty(), "once")
	var at := t + 100
	for job in ["tut_meet", "lio_catch_up", "pier_pickup", "arcade_sale"]:
		check(runner.start(job, at) == "", "the opening's %s starts" % job)
		at = int(state.contracts[0].due)
		check(not runner.settle(state.contracts[0].uid, at).is_empty(), "and collects")
		at += 1
	check(state.cash == 20 and state.count("baggie") == 2, "Lio's $30 bought three baggies and one sold for $20")
	for flag in ["msg:welcome", "msg:lead:first_run", "msg:lead:own_stock", "msg:tut_sale", "msg:tut_done"]:
		check(state.flags.get(flag, false), "each opening lead is texted once: " + flag)
	var lio := state.inbox.filter(func(m: Dictionary) -> bool: return m.contact == "lio")
	check(lio.size() == 5, "Lio sends one text per opening lead")

	# Marco's introduction is Lio's own pitch: one text, not two.
	state.rep = GameState.LEVELS[3]
	state.flags["done:sample_brief"] = true
	state.flags["done:sample_stock"] = true
	state.flags["done:sample_tasting"] = true
	for job in ["account_pickup", "account_trial", "account_signoff"]:
		state.flags["done:" + job] = true
	state.flags[Guide.seen_flag("violet_yard")] = true
	runner.tick(t + 200)
	var marco := state.inbox.filter(func(m: Dictionary) -> bool: return str(m.text).contains("Marco, at Marco's Wharf"))
	check(marco.size() == 1 and state.flags.get("msg:lead:meet_marco", false), "Lio introduces Marco once")

	# A quiet lead sets its flag without a text.
	state.flags["done:meet_marco"] = true
	state.flags["met_marco"] = true
	var count := state.inbox.size()
	runner.tick(t + 300)
	var quiet := state.inbox.slice(count).filter(func(m: Dictionary) -> bool: return m.contact == "lio")
	check(state.flags.get("msg:lead:first_den", false) and quiet.is_empty(), "the den lead is quiet: Dina's listing says it")
	events.free()


func _lead(state: GameState) -> Dictionary:
	return Guide.current(state, catalog)


func _alternate_opening() -> void:
	var state := GameState.new()
	var events := GameEvents.new()
	var runner := JobRunner.new(state, catalog, events, func(_next: GameState) -> bool: return true)
	var t := 1_800_000_000
	for id: String in ["tut_meet", "lio_catch_up"]:
		var started := runner.start(id, t)
		assert(started.is_empty(), started)
		var deal := state.contracts.back() as Dictionary
		t = int(deal.due)
		assert(not runner.settle(deal.uid, t).is_empty())

	# Follow the same opening lead after spending part or all of Lio's pay.
	state.cash = 0
	var prior := state.to_dict()
	var recovery := Guide.opening_stop(_lead(state), state, catalog, runner.market, t)
	check(recovery.get("job") == "lio_catch_up" and recovery.get("id") == "own_stock" and state.to_dict() == prior,
		"the stock cue offers paid work without spending or changing the opening milestone")
	state.cash = 25
	var pickup := Guide.opening_stop(_lead(state), state, catalog, runner.market, t)
	check(pickup.get("job") == "window_stock", "the stock cue can suggest the cheaper two-pack")
	assert(runner.start("window_stock", t).is_empty())
	var lot := state.contracts.back() as Dictionary
	var pending := Guide.opening_stop(_lead(state), state, catalog, runner.market, t)
	check(pending.get("uid") == lot.uid and state.cash == 3, "stock already on order picks the exact pickup ticket")
	t = int(lot.due)
	assert(not runner.settle(lot.uid, t).is_empty())
	_expect(state, "first_sale", "sugar from another supplier advances to selling")
	check(not state.flags.get("did:pier_pickup", false), "an alternate pickup earns only its own job completion")

	state.stock["baggie"] = 1
	assert(runner.start("pier_counter_sale", t).is_empty())
	var sale := state.contracts.back() as Dictionary
	var sale_cue := Guide.opening_stop(_lead(state), state, catalog, runner.market, t)
	check(state.count("baggie") == 0 and sale_cue.get("uid") == sale.uid and sale_cue.get("place") == "tide_pier",
		"the active sale keeps the same cue after the last baggie has been paid")
	t = int(sale.due)
	assert(not runner.settle(sale.uid, t).is_empty())
	var reopened := GameState.from_dict(state.to_dict())
	check(reopened.has_sold_stock() and reopened.events_available() and not reopened.flags.get("did:arcade_sale", false),
		"the first sale at any buyer is recognized after reload")
	_expect(reopened, "stock_shelves", "a different buyer completes the opening and leads to optional stocking")
	var stock_texts := reopened.inbox.filter(func(message: Dictionary) -> bool: return str(message.text).contains("Use your earnings"))
	check(stock_texts.size() == 1, "changing tutorial destinations doesn't repeat the stock lesson")
	events.free()


func _expect(state: GameState, id: String, message: String) -> void:
	var lead := _lead(state)
	check(lead.get("id", "") == id, "%s (got %s)" % [message, lead.get("id", "none")])


func _level(state: GameState, level: int) -> void:
	state.rep = GameState.LEVELS[level - 1]


func _own(state: GameState, def_id: String) -> void:
	state.assets.append({"def": def_id, "kind": 0, "capacity": 1, "vehicle_type": ""})
