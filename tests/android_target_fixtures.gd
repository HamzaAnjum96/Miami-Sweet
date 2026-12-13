extends SceneTree
## Prepare ready jobs with the game's save writer for the Android target test.

var catalog: Dictionary
var targets: Array[MissionDef]
var events := GameEvents.new()
var clock := int(Time.get_unix_time_from_system()) - 3600
var failed := false


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		printerr("Pass a fixture output directory after --")
		events.free()
		quit(1)
		return
	EventCalendar.shared().enabled = false
	catalog = Catalog.load_jobs()
	targets = Catalog.load_targets()
	_stockpile(args[0].path_join("stockpile"))
	_cross_buyer(args[0].path_join("cross-buyer"))
	events.free()
	quit(1 if failed else 0)


func _stockpile(folder: String) -> void:
	var store := _make_store(folder)
	var runner := JobRunner.new(GameState.new(), catalog, events, store.save, targets)
	# Fund both purchases through ordinary work. Leave the second pickup ready
	# for Android to collect and complete the six-baggie target.
	for work in 6:
		_finish(runner, "lio_catch_up")
	_finish(runner, "window_stock")
	_finish(runner, "tut_pickup")
	_start(runner, "pier_pickup")


func _cross_buyer(folder: String) -> void:
	var state := GameState.new()
	state.rep = GameState.LEVELS[9]
	state.stock["baggie"] = 2
	state.target_progress = {
		"across_bay": {"baggie": 16},
		"hotel_round": {"baggie": 10, "taffy": 6},
		"big_table": {"baggie": 9, "taffy": 5},
	}
	# Set up two accepted orders so the test can restart between collections.
	state.street_slots = 2
	var store := _make_store(folder)
	var runner := JobRunner.new(state, catalog, events, store.save, targets)
	_start(runner, "arcade_sale")
	_start(runner, "pier_counter_sale")


func _make_store(folder: String) -> SaveStore:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	return SaveStore.new(folder)


func _start(runner: JobRunner, id: String) -> bool:
	var reason := runner.start(id, clock)
	if reason.is_empty():
		return true
	printerr(id, " fixture start failed. ", reason)
	failed = true
	return false


func _finish(runner: JobRunner, id: String) -> void:
	if not _start(runner, id):
		return
	var deal: Dictionary = runner.state.contracts[-1]
	clock = int(deal.due)
	if runner.settle(deal.uid, clock).is_empty():
		printerr(id, " fixture collection failed")
		failed = true
