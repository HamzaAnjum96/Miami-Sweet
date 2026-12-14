extends SceneTree
## Plays the job system headless: tutorial, pickups that cost cash, sales,
## location concurrency, den work, garages and vehicles, saving,
## and opening a save from the first playable.
##   godot --headless --script res://tests/job_system.gd

var failed := 0
var checks := 0
var saves := 0
var save_ok := true
var heard: Array[String] = []


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failed += 1
		printerr("FAIL: " + message)


func _initialize() -> void:
	# These checks run on fixed clocks from 1970; events are tested in live_ops.gd.
	EventCalendar.shared().enabled = false
	var catalog := Catalog.load_jobs()
	var events := GameEvents.new()
	events.level_up.connect(func(level: int) -> void: heard.append("level %d" % level))
	events.stock_changed.connect(func(item: String, a: int, b: int) -> void: heard.append("%s %d>%d" % [item, a, b]))
	var state := GameState.new()
	var run := JobRunner.new(state, catalog, events, _store)
	run.dice.seed = 7

	# Every job is a Job; the kinds differ only in their overrides.
	var kinds := {}
	for job: Job in catalog.values():
		kinds[job.kind()] = true
		check(job.quote(state).has("reward"), job.id + " quotes a reward")
	check(kinds.size() == 7, "seven card kinds on the board: " + str(kinds.keys()))

	# The optional starter offers are available on the map together.
	check(JobBoard.pin("night_window", state, catalog, 0) == JobBoard.Status.AVAILABLE, "Lio is available")
	check(JobBoard.pin("tide_pier", state, catalog, 0) == JobBoard.Status.AVAILABLE, "the pier opens before meeting Lio")
	check(run.start("tut_meet", 100) == "", "meet Lio")
	check(not run.settle(_uid(state, "tut_meet"), 100).is_empty(), "instant meeting settles")
	# The first paid action: a sale on Lio's behalf, with nothing of the player's own.
	check(run.start("lio_catch_up", 101) == "" and state.cash == 0 and state.stock.is_empty(), "Lio's sale starts with nothing of your own")
	check(run.settle(_uid(state, "lio_catch_up"), 160).is_empty(), "it isn't paid before a minute")
	check(not run.settle(_uid(state, "lio_catch_up"), 161).is_empty(), "and pays after it")
	check(state.cash == 30 and state.count("baggie") == 0 and state.flags.get("did:lio_catch_up", false), "Lio's sale pays $30")
	check(JobBoard.pin("night_window", state, catalog, 161) == JobBoard.Status.AVAILABLE, "the meeting is gone, Lio's sale open again")

	# Level 1: pickups cost cash and pay out stock.
	var pier := JobBoard.at("tide_pier", state, catalog, 200)
	check(pier.any(func(row: Dictionary) -> bool: return row.job.id == "pier_pickup" and row.status == JobBoard.Status.AVAILABLE)
		and pier.any(func(row: Dictionary) -> bool: return row.job.id == "pier_ten" and row.reason == "Needs $60 more"),
		"the pier offers the pickup and quotes the ten-pack cash shortfall")
	check(run.start("pier_pickup", 200) == "" and state.cash == 0, "Lio's $30 pays for the pickup up front")
	check(run.start("pier_counter_sale", 201) == Job.LOCATION_BUSY, "a different action cannot use the busy pier")
	check(run.start("arcade_sale", 201) == "Needs 1 baggie", "another location checks its own stock requirement")
	var pickup := _uid(state, "pier_pickup")
	check(run.settle(pickup, 219).is_empty(), "not ready before 20 s")
	check(not run.settle(pickup, 220).is_empty() and state.count("baggie") == 3, "pickup delivers 3 baggies")
	check(run.settle(pickup, 999).is_empty() and state.count("baggie") == 3, "collect only once")
	for i in 3:
		check(run.start("arcade_sale", 300 + i * 20) == "", "corner sale %d" % (i + 1))
		run.settle(_uid(state, "arcade_sale"), 320 + i * 20)
	check(state.cash == 60 and state.count("baggie") == 0, "three sales at $20")
	check(state.level() == 2 and heard.has("level 2"), "level 2 after the first loop")
	check(run.start("arcade_sale", 400) == "Needs 1 baggie", "sale says what's missing")

	for id in ActionContract.RETIRED_JOBS:
		check(not catalog.has(id) and run.start(id, 500) == "Unknown job", id + " is retired")

	# Bricks and a den. Property work reserves the actual location.
	state.rep = 200
	state.cash = 5000
	state.stock["baggie"] = 0
	check(run.start("marco_brick", 2030) == "" and state.cash == 4860 and not state.flags.has("met_marco"),
		"a brick costs $140 and can be bought directly")
	run.settle(_uid(state, "marco_brick"), 2210)
	check(state.count("brick") == 1, "brick delivered")
	var den_rows := JobBoard.at("stash_flat", state, catalog, 2210)
	check(den_rows.any(func(r: Dictionary) -> bool: return r.status == JobBoard.Status.LOCKED and r.reason == "Own this den first"),
		"den work teased before you own the den")
	check(run.start("buy_stash_flat", 2210) == "", "buying the den starts the paperwork")
	check(run.start("pier_pickup", 2211) == "", "purchases and pickups run at separate locations")
	run.settle(_uid(state, "buy_stash_flat"), 2270)
	run.settle(_uid(state, "pier_pickup"), 2270)
	check(state.owns_den_at("stash_flat") and state.active_at("stash_flat") == 0, "the owned den is free")
	check(run.start("buy_stash_flat", 2270) == "Owned", "a den is bought once")
	state.stock["brick"] = 2
	check(run.start("split_flat", 2300) == "", "split a brick in the den")
	check(run.start("split_flat", 2301) == Job.LOCATION_BUSY, "one active job at the den")
	check(run.start("arcade_sale", 2302) == "", "den work runs alongside street work")
	run.settle(_uid(state, "split_flat"), 2660)
	check(state.count("baggie") == 22 and state.count("brick") == 1, "1 brick became 20 baggies")

	# Level 5-6: garages hold vehicles; vehicles open jobs and are busy while used.
	state.rep = 700
	var city: CityData = load("res://data/city/miami.tres")
	var bridge: CausewayDef = city.causeways.filter(func(b: CausewayDef) -> bool: return b.id == "macarthur")[0]
	check(not bridge.is_open(state.level(), state.owns_vehicle("car")), "MacArthur stays barred without a car")
	check(run.start("club_supply", 3000) == "Needs a car", "South Beach supply requires a car")
	check(JobBoard.at("sunset_motors", state, catalog, 3000).any(
		func(r: Dictionary) -> bool: return r.reason == "Needs a garage"), "car dealer teases until you have a garage")
	run.start("buy_lockup", 3000)
	run.settle(_uid(state, "buy_lockup"), 3090)
	check(run.start("buy_car", 3090) == "", "buy a car with a free bay")
	var alternate_car := (catalog["buy_car"] as AcquireJob).duplicate() as AcquireJob
	alternate_car.id = "alternate_car"
	alternate_car.place = "body_shop"
	catalog[alternate_car.id] = alternate_car
	check(run.start(alternate_car.id, 3091) == "Needs a free garage bay",
		"a purchase at a different location cannot claim the same bay")
	catalog.erase(alternate_car.id)
	run.settle(_uid(state, "buy_car"), 3150)
	check(bridge.is_open(1, state.owns_vehicle("car")), "the car opens MacArthur even at level one")
	check(run.start("buy_car", 3150) == "Needs a free garage bay", "one bay, one vehicle")
	run.settle(_uid(state, "arcade_sale"), 3150)
	check(run.start("club_supply", 3200) == "", "the car opens club supply on the beach")
	check(run.start("lantern_drop", 3201) == "Your car is out on a job", "a vehicle does one job at a time")
	check(heard.has("baggie 22>12"), "stock changes are announced for the motion layer")

	# Saving: round trip through JSON, then settle after a restart.
	var club := _uid(state, "club_supply")
	var reloaded := GameState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	var run2 := JobRunner.new(reloaded, catalog, events, _store)
	check(not run2.settle(club, 3680).is_empty() and reloaded.cash > state.cash, "settles after reload")
	check(not reloaded.free_vehicle("car").is_empty(), "collecting the job releases its car")

	var fleet := GameState.from_dict(reloaded.to_dict())
	fleet.rep = GameState.LEVELS[7]
	fleet.cash = 15000
	var fleet_run := JobRunner.new(fleet, catalog, events, _store)
	check(fleet_run.start("van_haul", 3700) == "Needs a van", "Marco's bulk haul needs a van")
	check(fleet_run.start("buy_van", 3700) == "Needs a free garage bay", "the car occupies the only bay")
	check(fleet_run.start("buy_body_shop", 3700) == "", "buy a garage with room for a van")
	fleet_run.settle(_uid(fleet, "buy_body_shop"), 3880)
	check(fleet_run.start("buy_van", 3880) == "", "buy a van with a free garage bay")
	fleet_run.settle(_uid(fleet, "buy_van"), 3970)
	check(fleet_run.start("van_haul", 3970) == "", "the van opens Marco's bulk haul")
	var bricks := fleet.count("brick")
	fleet_run.settle(_uid(fleet, "van_haul"), 4570)
	check(fleet.count("brick") == bricks + 3, "Marco's bulk haul delivers three bricks")

	# A failed save changes nothing.
	save_ok = false
	var cash_before := reloaded.cash
	check(run2.start("pier_pickup", 4000) == "Couldn't save. Nothing was spent.", "failed save is reported")
	check(reloaded.cash == cash_before and reloaded.contracts.is_empty(), "failed save rolls back")
	save_ok = true

	# A save from the first playable, mid-pickup at Tide Pier.
	var v1 := {"version": 1, "revision": 4, "tutorial": 3, "cash": 45, "baggies": 0, "bricks": 0,
		"jobs_done": 1, "receipt": "", "active": {"id": "pickup", "level": 1, "due": 1016,
		"seconds": 16, "cash": 12, "baggies": 2, "bricks": 0}}
	var old := GameState.from_dict(v1)
	var run3 := JobRunner.new(old, catalog, events, _store)
	check(old.flags.get("done:tut_sale", false) and JobBoard.pin("tide_pier", old, catalog, 1000) == JobBoard.Status.RUNNING,
		"v1 save keeps the tutorial and the running pickup")
	check(not run3.settle(old.contracts[0].uid, 1016).is_empty(), "v1 pickup settles")
	check(old.cash == 57 and old.count("baggie") == 2, "v1 player gets the quoted $12 and 2 baggies")

	# Inventory: a 5 by 5 grid of blocks. 3 baggies share a block; a brick fills one.
	var inv := Inventory.shared()
	var bag := GameState.new()
	check(inv.capacity(bag) == 25 and inv.stack_limit(bag, "baggie") == 3 and inv.stack_limit(bag, "brick") == 1,
		"a 5 by 5 grid; 3 baggies or 1 brick to a block")
	bag.stock = {"baggie": 4, "brick": 2}
	check(inv.used(bag) == 4, "4 baggies take 2 blocks and 2 bricks take 2")
	bag.stock = {"baggie": 72}
	bag.cash = 500
	for flag in ["done:tut_meet", "done:tut_pickup", "done:tut_sale"]:
		bag.flags[flag] = true
	var pier_job: Job = catalog["pier_pickup"]
	check(pier_job.blocked_reason(bag) == "", "3 more baggies fit in the last block")
	var run4 := JobRunner.new(bag, catalog, events, _store)
	check(run4.start("pier_pickup", 9000) == "" and inv.used(bag) == 24 and inv.reserved(bag) == 1,
		"starting a pickup reserves its block")
	check((catalog["window_stock"] as Job).blocked_reason(bag) == "No room · needs 1 more block", "a full grid stops another pickup and says why")
	check((catalog["arcade_sale"] as Job).blocked_reason(bag) == "", "selling still works when the grid is full")
	run4.settle(bag.contracts[0].uid, 9020)
	check(inv.used(bag) == 25 and bag.count("baggie") == 75, "the reserved block fills on collect")

	# Perks: one point for every level after the first.
	bag.rep = GameState.LEVELS[2]
	check(bag.perk_points() == 2, "two perk points at level 3")
	check(run4.learn("brick_strap") == "Reach level 6", "a perk waits for its level")
	check(run4.learn("deep_pockets") == "" and inv.capacity(bag) == 30, "Deep Pockets adds a row of 5 blocks")
	check(run4.learn("tight_packing") == "" and inv.stack_limit(bag, "baggie") == 4 and inv.used(bag) == 19,
		"Tight Packing fits 4 baggies to a block")
	check(run4.learn("deep_pockets") == "Needs 1 perk point", "points run out")

	# Dens add rows; the Safe House also packs tighter.
	bag.add_asset(load("res://data/assets/stash_flat.tres"), "stash_flat")
	check(inv.capacity(bag) == 35, "the Stash Flat adds a row")
	bag.add_asset(load("res://data/assets/safe_house.tres"), "safe_house")
	check(inv.capacity(bag) == 45 and inv.stack_limit(bag, "baggie") == 5, "the Safe House adds 2 rows and fits 5 baggies to a block")
	var cells := inv.layout(bag)
	check(cells.size() == 45 and cells[0].item == "baggie" and cells[14].count == 5 and cells[25].get("extra", false),
		"the grid lists every block and marks the extra rows")
	var saved := GameState.from_dict(JSON.parse_string(JSON.stringify(bag.to_dict())))
	check(saved.rank("deep_pockets") == 1 and saved.perk_points() == bag.perk_points() and inv.capacity(saved) == 45,
		"perks survive a save")

	# Trade eligibility is based on the bundle and activity requirements.
	var sweets := GameState.new()
	sweets.cash = 100
	var sweets_run := JobRunner.new(sweets, catalog, events, _store)
	sweets.stock["baggie"] = 2
	check(sweets_run.start("halo_taffy", 10000) == "Needs 1 taffy pack", "sugar cannot fill a taffy order")
	check(sweets_run.start("pier_taffy", 10000) == "" and sweets.cash == 52 and inv.reserved(sweets) == 1,
		"a fresh trader can buy taffy for $48 and reserve one block")
	sweets_run.settle(_uid(sweets, "pier_taffy"), 10025)
	check(sweets.count("taffy") == 3 and inv.stack_limit(sweets, "taffy") == 4, "taffy collection fills the reserved block")
	check(sweets_run.start("halo_taffy", 10025) == "", "Halo Lobby buys taffy")
	sweets_run.settle(_uid(sweets, "halo_taffy"), 10043)
	check(sweets.cash == 76 and sweets.count("taffy") == 2 and sweets.count("baggie") == 2,
		"the sale pays $24 and consumes one taffy pack")

	_location_and_recovery(catalog, events)
	_scoped_reputation(catalog, events)
	print("%d checks, %d failed, %d saves" % [checks, failed, saves])
	events.free()
	quit(1 if failed else 0)


func _location_and_recovery(catalog: Dictionary, events: GameEvents) -> void:
	var state := GameState.new()
	var run := JobRunner.new(state, catalog, events, _store)
	check(run.start("lio_catch_up", 12000) == "", "paid work starts with no money, stock or assets")
	var work := _uid(state, "lio_catch_up")
	check(run.start("window_stock", 12060) == Job.LOCATION_BUSY, "ready work holds the site through collection")
	save_ok = false
	check(run.settle(work, 12060).is_empty() and state.cash == 0 and state.active_at("night_window") == 1,
		"failed settlement leaves the payout and location reservation intact")
	save_ok = true
	check(not run.settle(work, 12060).is_empty() and state.cash == 30 and state.active_at("night_window") == 0,
		"successful settlement credits the pay and releases the site")
	check(run.settle(work, 12060).is_empty() and run.start("lio_catch_up", 12061) == "",
		"the recovery offer repeats without repaying its prior contract")
	state.cash = 100
	state.stock["baggie"] = 1
	var pickup: Job = catalog["pier_pickup"]
	var seen := pickup.quote(state)
	check(run.start("arcade_sale", 12062) == "", "a sale can run during paid work elsewhere")
	check(run.start(pickup.id, 12063, "", seen) == JobRunner.OFFER_CHANGED and state.cash == 100,
		"a stale quote cannot debit stock or cash")
	check(run.start(pickup.id, 12063, "", pickup.quote(state)) == "" and state.contracts.size() == 3,
		"one sale, one pickup and one paid job can run at three locations")
	check(run.start("pier_ten", 12064) == Job.LOCATION_BUSY and state.count("baggie") == 0,
		"another pickup at the same pier waits for collection")
	_recovery_tiers(catalog, events)


## Recovery never needs anything the player could have lost, opens bigger runs
## with street reputation, pays once across a restart, and stays slower than trading.
func _recovery_tiers(catalog: Dictionary, events: GameEvents) -> void:
	var tiers: Array[String] = ["lio_catch_up", "lio_hotel_drop", "lio_estate_run"]
	for id in tiers:
		var job: Job = catalog[id]
		var quote := job.quote(GameState.new())
		check(job is ErrandJob and not job.once and quote.cost.is_empty() and job.vehicle.is_empty(),
			id + " is repeatable paid work that costs nothing and needs no vehicle")
		check(not job.requirements.any(func(need: Requirement) -> bool: return not need is StreetRepRequirement),
			id + " asks only for street reputation")
	# A progressed save that has lost everything: no cash, stock, vehicles or property.
	var broke := GameState.new()
	broke.rep = 1100
	var run := JobRunner.new(broke, catalog, events, _store)
	for id in tiers:
		check((catalog[id] as Job).lock(broke).is_empty(), id + " is open to a broke player with the reputation")
	var fresh := GameState.new()
	check((catalog["lio_hotel_drop"] as Job).lock(fresh).get("reason", "") == "Needs 200 street rep"
		and (catalog["lio_estate_run"] as Job).lock(fresh).get("reason", "") == "Needs 1100 street rep",
		"a new player sees what the bigger runs need")
	check(run.start("lio_estate_run", 20000) == "" and run.start("lio_hotel_drop", 20000) == Job.LOCATION_BUSY,
		"one run with Lio at a time")
	# Restart mid-run: the reloaded save collects the run once.
	var reloaded := GameState.from_dict(broke.to_dict())
	var run2 := JobRunner.new(reloaded, catalog, events, _store)
	var uid := _uid(reloaded, "lio_estate_run")
	check(run2.settle(uid, 20359).is_empty(), "the estate order isn't paid early")
	check(not run2.settle(uid, 20360).is_empty() and reloaded.cash == 300, "after a restart it pays $300")
	check(run2.settle(uid, 20400).is_empty() and reloaded.cash == 300, "and only once")
	# Each tier pays more but stays below the margin of the trade it supports.
	var rate := func(id: String) -> float:
		var job: Job = catalog[id]
		return float(job.quote(reloaded).reward.get("cash", 0)) / float(job.seconds)
	var pickup: PickupJob = catalog["pier_pickup"]
	var sale: SaleJob = catalog["arcade_sale"]
	# Three baggies bought at the pier while the last three sell at the arcade: the
	# two sites run side by side, so the slower of the two sets the pace.
	var margin := float(sale.price_each * pickup.amount - pickup.price) / float(maxi(pickup.seconds, sale.seconds * pickup.amount))
	check(rate.call("lio_catch_up") < rate.call("lio_hotel_drop") and rate.call("lio_hotel_drop") < rate.call("lio_estate_run"),
		"each tier pays more per minute than the last")
	check(rate.call("lio_estate_run") * 60.0 < 60.0 and rate.call("lio_catch_up") <= margin,
		"recovery stays below a dollar a second, and Lio's sale below the first trade's margin")
	check((catalog["lio_catch_up"] as Job).quote(fresh).reward.cash >= pickup.price,
		"one run of Lio's sale buys the first pickup")
	# A save from before this opening, holding the old one-time sale ready to collect.
	var legacy := GameState.new()
	legacy.contracts.append({"uid": "old_sale", "job": "tut_sale", "place": "palm_arcade", "site": "palm_arcade",
		"action": ActionContract.Kind.SALE, "vehicle": "", "seed": 0, "odds": 1.0, "rep": 10, "seconds": 0,
		"started": 500, "due": 500, "cost": {"items": {"baggie": 1}}, "reward": {"cash": 45},
		"title": "One-time arcade offer", "once": true})
	var run5 := JobRunner.new(legacy, catalog, events, _store)
	check(not catalog.has("tut_sale") and not run5.settle("old_sale", 600).is_empty() and legacy.cash == 45
		and legacy.contracts.is_empty(), "a ready offer from the old opening still pays once its job is gone")


func _scoped_reputation(catalog: Dictionary, events: GameEvents) -> void:
	var offers := catalog.duplicate()
	var sale := (offers["arcade_sale"] as SaleJob).duplicate() as SaleJob
	sale.selling_scope = "scouts"
	sale.selling_rep_gain = 3
	offers[sale.id] = sale
	var threshold := SellingRepRequirement.new()
	threshold.scope = "scouts"
	threshold.minimum = 3
	var second := (offers["pier_counter_sale"] as SaleJob).duplicate() as SaleJob
	second.requirements = [threshold]
	offers[second.id] = second
	var state := GameState.new()
	state.stock["baggie"] = 2
	state.rep = 3600
	var run := JobRunner.new(state, offers, events, _store)
	check(run.start(second.id, 13000) == threshold.reason(), "street reputation cannot satisfy a selling requirement")
	check(run.start(sale.id, 13000) == "", "the first network sale starts")
	var uid := _uid(state, sale.id)
	sale.selling_rep_gain = 9
	save_ok = false
	check(run.settle(uid, 13015).is_empty() and state.selling_rep("scouts") == 0,
		"a failed settlement cannot earn selling reputation")
	save_ok = true
	check(not run.settle(uid, 13015).is_empty() and state.selling_rep("scouts") == 3,
		"the accepted sale earns its frozen reputation")
	var reopened := GameState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	check(second.lock(reopened).is_empty() and reopened.selling_rep("cafe") == 0,
		"the network record survives restart and does not spill into independent businesses")


func _store(_state: GameState) -> bool:
	saves += 1
	return save_ok


func _uid(state: GameState, job_id: String) -> String:
	for c in state.contracts:
		if c.job == job_id:
			return c.uid
	return ""
