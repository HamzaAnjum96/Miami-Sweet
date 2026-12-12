extends SceneTree
## Plays the job system headless: tutorial, pickups that cost cash, sales,
## street jobs with frozen odds, den work, garages and vehicles, saving,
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
	check(kinds.size() == 8, "eight kinds on the board: " + str(kinds.keys()))

	# Tutorial: only Lio is on the map at the start.
	check(JobBoard.pin("night_window", state, catalog, 0) == JobBoard.Status.AVAILABLE, "Lio is available")
	check(JobBoard.pin("tide_pier", state, catalog, 0) == -1, "pier hidden until you meet Lio")
	check(run.start("tut_meet", 100) == "", "meet Lio")
	check(not run.settle(_uid(state, "tut_meet"), 100).is_empty(), "instant meeting settles")
	check(run.start("tut_pickup", 101) == "" and not run.settle(_uid(state, "tut_pickup"), 101).is_empty(), "fronted pickup")
	check(state.cash == 0 and state.count("baggie") == 1, "Lio fronted one baggie")
	check(run.start("tut_sale", 102) == "" and not run.settle(_uid(state, "tut_sale"), 102).is_empty(), "first sale")
	check(state.cash == 45 and state.count("baggie") == 0 and state.level() == 1, "first sale pays $45")
	check(JobBoard.pin("night_window", state, catalog, 102) == JobBoard.Status.AVAILABLE, "tutorial meet gone, catch-up open")

	# Level 1: pickups cost cash and pay out stock.
	var pier := JobBoard.at("tide_pier", state, catalog, 200)
	check(pier.size() == 2 and pier[0].job.id == "pier_pickup" and pier[1].status == JobBoard.Status.LOCKED,
		"pier offers the pickup and teases the level 2 ten-pack")
	check(run.start("pier_pickup", 200) == "" and state.cash == 15, "pickup costs $30 up front")
	check(run.start("arcade_sale", 201) == "You're already on a job", "one street job at a time")
	var pickup := _uid(state, "pier_pickup")
	check(run.settle(pickup, 219).is_empty(), "not ready before 20 s")
	check(not run.settle(pickup, 220).is_empty() and state.count("baggie") == 3, "pickup delivers 3 baggies")
	check(run.settle(pickup, 999).is_empty() and state.count("baggie") == 3, "collect only once")
	for i in 3:
		check(run.start("arcade_sale", 300 + i * 20) == "", "corner sale %d" % (i + 1))
		run.settle(_uid(state, "arcade_sale"), 320 + i * 20)
	check(state.cash == 75 and state.count("baggie") == 0, "three sales at $20")
	check(state.level() == 2 and heard.has("level 2"), "level 2 after the first loop")
	check(run.start("arcade_sale", 400) == "Needs 1 baggie", "sale says what's missing")

	# Street jobs: the odds are frozen at the start and the roll comes from the stored seed.
	check(run.start("violet_stash", 500) == "", "steal job starts")
	var steal: Dictionary = state.contracts[0]
	var job: Job = catalog["violet_stash"]
	var first := job.resolve(steal, _rng(int(steal.seed)))
	check(first.result == job.resolve(steal, _rng(int(steal.seed))).result, "same seed, same outcome")
	var outcome := run.settle(steal.uid, 545)
	check(outcome.result == first.result, "settle uses the stored seed: " + str(outcome.result))
	var clean := 0
	for seed_value in 2000:
		if job.resolve({"odds": 0.6, "reward": {}, "rep": 0}, _rng(seed_value)).result == "clean":
			clean += 1
	check(absf(clean / 2000.0 - 0.6) < 0.04, "clean rate matches the quoted odds")

	# Attack X: a rattled crew pays you more on their turf.
	var sale_job: Job = catalog["arcade_sale"]
	state.clock = 1000
	(catalog["violet_lookout"] as AttackJob).after_settle(state, {}, {"result": "clean"})
	check(sale_job.reward(state).cash == 25, "turf bonus while the Violet crew is rattled")
	state.clock = 1000 + 3601
	check(sale_job.reward(state).cash == 20, "bonus wears off after an hour")

	# Level 4: bricks and a den. A den runs as many jobs as it has slots.
	state.rep = 200
	state.cash = 5000
	state.stock["baggie"] = 0
	check(run.start("marco_brick", 2000) == "Meet Marco at the wharf", "Marco's bricks need the meeting")
	check(JobBoard.at("marco_wharf", state, catalog, 2000).size() == 1, "brick deal hidden until met")
	run.start("meet_marco", 2000)
	run.settle(_uid(state, "meet_marco"), 2030)
	check(run.start("marco_brick", 2030) == "" and state.cash == 4860, "a brick costs $140")
	run.settle(_uid(state, "marco_brick"), 2210)
	check(state.count("brick") == 1, "brick delivered")
	var den_rows := JobBoard.at("stash_flat", state, catalog, 2210)
	check(den_rows.any(func(r: Dictionary) -> bool: return r.status == JobBoard.Status.LOCKED and r.reason == "Own this den first"),
		"den work teased before you own the den")
	check(run.start("buy_stash_flat", 2210) == "", "buying the den starts the paperwork")
	check(run.start("pier_pickup", 2211) == "", "purchases don't take your street slot")
	run.settle(_uid(state, "buy_stash_flat"), 2270)
	run.settle(_uid(state, "pier_pickup"), 2270)
	check(state.capacity(Job.Slot.DEN, "stash_flat") == 1, "den has one slot")
	check(run.start("buy_stash_flat", 2270) == "Owned", "a den is bought once")
	state.stock["brick"] = 2
	check(run.start("split_flat", 2300) == "", "split a brick in the den")
	check(run.start("split_flat", 2301) == "Every slot in this den is busy", "one den slot, one job")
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
	run.settle(_uid(state, "buy_car"), 3150)
	check(bridge.is_open(state.level(), state.owns_vehicle("car")), "collecting the car opens MacArthur")
	check(run.start("buy_car", 3150) == "Needs a free garage bay", "one bay, one vehicle")
	run.settle(_uid(state, "arcade_sale"), 3150)
	state.street_slots = 2
	check(run.start("club_supply", 3200) == "", "the car opens club supply on the beach")
	check(run.start("violet_van", 3201) == "Your car is out on a job", "a vehicle does one job at a time")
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
	bag.street_slots = 2
	check(pier_job.blocked_reason(bag) == "No room · needs 1 more block", "a full grid stops another pickup and says why")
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

	# Taffy joins the catalogue at level 3, after the sugar tutorial.
	var sweets := GameState.new()
	sweets.cash = 100
	sweets.rep = GameState.LEVELS[2]
	var sweets_run := JobRunner.new(sweets, catalog, events, _store)
	check(not sweets_run.start("pier_taffy", 10000).is_empty(), "taffy waits for the sugar tutorial")
	sweets.flags["done:tut_sale"] = true
	sweets.rep = GameState.LEVELS[1]
	check(sweets_run.start("pier_taffy", 10000) == "Reach level 3", "taffy waits for level 3")
	sweets.rep = GameState.LEVELS[2]
	sweets.stock["baggie"] = 2
	check(sweets_run.start("halo_taffy", 10000) == "Needs 1 taffy pack", "sugar cannot fill a taffy order")
	check(sweets_run.start("pier_taffy", 10000) == "" and sweets.cash == 52 and inv.reserved(sweets) == 1,
		"taffy costs $48 and reserves one separate block")
	sweets_run.settle(_uid(sweets, "pier_taffy"), 10025)
	check(sweets.count("taffy") == 3 and inv.stack_limit(sweets, "taffy") == 4, "taffy collection fills the reserved block")
	check(sweets_run.start("halo_taffy", 10025) == "", "Halo Lobby buys taffy")
	sweets_run.settle(_uid(sweets, "halo_taffy"), 10043)
	check(sweets.cash == 76 and sweets.count("taffy") == 2 and sweets.count("baggie") == 2,
		"the sale pays $24 and consumes one taffy pack")

	print("%d checks, %d failed, %d saves" % [checks, failed, saves])
	events.free()
	quit(1 if failed else 0)


func _store(_state: GameState) -> bool:
	saves += 1
	return save_ok


func _uid(state: GameState, job_id: String) -> String:
	for c in state.contracts:
		if c.job == job_id:
			return c.uid
	return ""


func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng
