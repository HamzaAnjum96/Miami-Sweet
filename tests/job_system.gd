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
	check(JobBoard.at("sunset_motors", state, catalog, 3000).any(
		func(r: Dictionary) -> bool: return r.reason == "Needs a garage"), "car dealer teases until you have a garage")
	run.start("buy_lockup", 3000)
	run.settle(_uid(state, "buy_lockup"), 3090)
	check(run.start("buy_car", 3090) == "", "buy a car with a free bay")
	run.settle(_uid(state, "buy_car"), 3150)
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
