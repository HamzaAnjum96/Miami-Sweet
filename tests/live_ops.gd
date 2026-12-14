extends SceneTree
## Events and texts on fixed clocks: when events run, what they boost, that a
## started job keeps its deal, and that each text arrives once.
##   godot --headless --script res://tests/live_ops.gd

var failed := 0
var checks := 0


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failed += 1
		printerr("FAIL: " + message)


func at(iso: String) -> int:
	return Time.get_unix_time_from_datetime_string(iso)


func _initialize() -> void:
	var cal := EventCalendar.shared()
	cal.enabled = true
	cal.utc_offset = 0
	var catalog := Catalog.load_jobs()
	check(cal.events.size() == 6, "six events in data/events")

	# When events run.
	var names := func(t: int) -> Array: return cal.active(t).map(func(o: Dictionary) -> String: return o.event.id)
	check("halloween" in names.call(at("2026-10-30T12:00:00")), "Halloween runs on 30 October")
	check(not "halloween" in names.call(at("2026-11-02T00:00:00")), "and is over on 2 November")
	check("winter_holidays" in names.call(at("2026-12-31T23:00:00")), "the holidays run over New Year's Eve")
	check("winter_holidays" in names.call(at("2027-01-02T23:00:00")), "until the end of 2 January")
	check(not "winter_holidays" in names.call(at("2027-01-03T00:00:00")), "and stop on 3 January")
	check("bake_sale" in names.call(at("2026-12-12T12:00:00")), "the bake sale runs on Saturday at noon")
	check(not "bake_sale" in names.call(at("2026-12-12T09:59:00")) and not "bake_sale" in names.call(at("2026-12-12T20:00:00")),
		"from 10:00 until 20:00")
	var weeks := {}
	for k in 6:
		var occ: Dictionary = cal.active(at("2026-12-12T12:00:00") + k * 7 * EventCalendar.DAY).filter(
			func(o: Dictionary) -> bool: return o.event.id == "bake_sale")[0]
		weeks[str(occ.districts)] = true
	check(weeks.size() >= 3, "the bake sale moves around town week to week")
	var friday := at("2026-12-11T21:00:00")
	var next: Array[Dictionary] = cal.occurrences(friday, 2 * EventCalendar.DAY)
	check(not next.is_empty() and next[0].event.id == "bake_sale" and int(next[0].start) == at("2026-12-12T10:00:00"),
		"on Friday night the next event is Saturday's bake sale")
	check(cal.until(cal.active(at("2026-12-25T12:00:00")).filter(func(o: Dictionary) -> bool:
		return o.event.id == "winter_holidays")[0], friday) == "Sat 2 Jan", "the holidays read as ending on Saturday 2 January")

	# Boosts on the quote.
	var state := GameState.new()
	state.flags["done:tut_sale"] = true
	state.stock["baggie"] = 10
	state.clock = at("2026-10-30T12:00:00")
	var sale: Dictionary = catalog["arcade_sale"].quote(state)
	check(int(sale.reward.cash) == 25 and int(sale.seconds) == 11, "Halloween: the arcade sale pays $25 and takes 11 sec")
	check(sale.get("events", []) == ["halloween"] and int(sale.usual.cash) == 20 and int(sale.usual.seconds) == 15,
		"the quote names the event and keeps the usual figures")
	var pickup: Dictionary = catalog["pier_pickup"].quote(state)
	check(int(pickup.cost.cash) == 30 and int(pickup.seconds) == 15, "a pickup still costs $30 but is quicker")
	check(int(catalog["buy_stash_flat"].quote(state).seconds) == catalog["buy_stash_flat"].seconds, "buying property is never boosted")
	var run_quote: Dictionary = catalog["lio_catch_up"].quote(state)
	check(int(run_quote.reward.cash) == 30 and int(run_quote.seconds) == 60 and not run_quote.has("events"),
		"recovery work is never boosted: Lio's sale stays $30 a minute")
	state.clock = at("2026-11-10T12:00:00")
	check(not catalog["arcade_sale"].quote(state).has("events"), "no event, no boost")

	# A started job keeps its deal after the event ends and the game restarts.
	var saves := func(_s: GameState) -> bool: return true
	var events := GameEvents.new()
	var sale_folder := "user://event-sale-%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(sale_folder))
	_check_sale_restart(sale_folder, catalog, events)
	_remove_save(sale_folder)

	# The bake sale only boosts its own neighbourhood.
	var saturday := 0
	for k in 52:
		var t := at("2026-12-12T12:00:00") + k * 7 * EventCalendar.DAY
		var occ: Array = cal.active(t).filter(func(o: Dictionary) -> bool: return o.event.id == "bake_sale")
		if not occ.is_empty() and occ[0].districts == PackedStringArray(["downtown"]) and cal.active(t).size() == 1:
			saturday = t
			break
	check(saturday > 0, "a Saturday with the bake sale downtown")
	state.clock = saturday
	check(catalog["arcade_sale"].quote(state).get("events", []) == ["bake_sale"], "downtown, the arcade is boosted")
	state.stock["baggie"] = 10
	check(not catalog["halo_bundle"].quote(state).has("events"), "Brickell's Halo Lobby is not")
	var both := 0
	for k in 52:
		var t := at("2026-12-19T12:00:00") + k * 7 * EventCalendar.DAY
		var on := cal.active(t)
		if on.size() == 2 and on.any(func(o: Dictionary) -> bool: return o.event.id == "bake_sale" and o.districts == PackedStringArray(["downtown"])):
			both = t
			break
	if both > 0:
		state.clock = both
		check(is_equal_approx(float(cal.boost(catalog["arcade_sale"], state).price), EventCalendar.MAX_PRICE),
			"overlapping events add up to the cap")

	# Texts.
	var fresh := GameState.new()
	var phone := JobRunner.new(fresh, catalog, events, saves)
	var first := phone.tick(friday)
	check(first.size() == 1 and first[0].contact == "lio" and first[0].link == "maps:night_window:tut_meet",
		"a new game starts with one text from Lio pointing at the Night Window")
	check(phone.tick(friday + 60).is_empty(), "and it arrives once")
	var step_at := friday + 100
	for id in ["tut_meet", "lio_catch_up", "pier_pickup", "arcade_sale"]:
		phone.start(id, step_at)
		step_at = int(fresh.contracts[0].due)
		phone.settle(fresh.contracts[0].uid, step_at)
		step_at += 1
	var ids := fresh.flags.keys().filter(func(f: String) -> bool: return f.begins_with("msg:"))
	check("msg:lead:first_run" in ids and "msg:lead:own_stock" in ids and "msg:tut_sale" in ids and "msg:tut_done" in ids
		and "msg:stash_tip" in ids, "each opening step sends the next hint")
	check(fresh.inbox.any(func(m: Dictionary) -> bool: return m.link == "maps:tide_pier:pier_pickup"),
		"after the first sale, Lio recommends the pier pickup")
	check(fresh.inbox.any(func(m: Dictionary) -> bool: return m.contact == "rosa" and str(m.text).begins_with("Bake sale")),
		"Tía Rosa texts about tomorrow's bake sale")
	check(fresh.contracts.is_empty(), "texts never start a job")
	fresh.rep = 30
	fresh.cash += 30
	check(phone.start("pier_pickup", friday + 200) == "", "a second pickup starts")
	check(fresh.inbox.any(func(m: Dictionary) -> bool: return m.link == "maps:tide_pier:pier_ten" and m.contact == "lio"),
		"level 2 brings Lio's ten-pack recommendation")
	check(fresh.flags.get("msg:perk_tip", false) and fresh.flags.get("msg:job:violet_counter", false), "and the perk tip and Nico's counter offer")
	fresh.rep = 200
	phone.settle(fresh.contracts[0].uid, friday + 300)
	check(fresh.inbox.any(func(m: Dictionary) -> bool: return m.contact == "dina" and m.link == "estate:buy_stash_flat"),
		"at level 4, Dina sends the Stash Flat listing")
	var on_text := phone.tick(at("2026-12-12T10:05:00"))
	check(on_text.size() == 1 and on_text[0].contact == "rosa", "when the bake sale opens, Rosa says so once")
	check(phone.tick(at("2026-12-12T11:00:00")).is_empty(), "with no repeat")
	var count := fresh.inbox.size()
	var unread := Messenger.unread(fresh, "lio")
	phone.mark_read("lio")
	check(unread > 0 and Messenger.unread(fresh, "lio") == 0 and fresh.inbox.size() == count, "reading a chat clears its unread count")

	# Saved with the game.
	var folder := "user://live-ops-%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var store := SaveStore.new(folder)
	check(store.save(fresh), "a save with texts writes")
	var back := SaveStore.new(folder).load_state()
	check(back.inbox.size() == fresh.inbox.size() and back.inbox[0].text == fresh.inbox[0].text, "texts survive a restart")

	# A save from before the phone gets one text, not a flood.
	var older := GameState.new()
	older.rep = 420
	older.cash = 900
	for flag in ["done:tut_meet", "done:tut_pickup", "done:tut_sale", "met_lio", "met_marco"]:
		older.flags[flag] = true
	var catch_up := JobRunner.new(older, catalog, events, saves).tick(at("2026-11-20T12:00:00"))
	var catch_up_texts := catch_up.filter(func(m: Dictionary) -> bool: return m.contact != "rosa")
	check(catch_up_texts.size() == 1 and str(catch_up_texts[0].text).begins_with("New phone"),
		"an older save gets one catch-up text (plus any event news)")
	_remove_save(folder)
	events.free()
	print("%d checks, %d failed" % [checks, failed])
	quit(1 if failed else 0)


func _check_sale_restart(folder: String, catalog: Dictionary, events: GameEvents) -> void:
	var expiry := at("2026-11-02T00:00:00")
	var started := expiry - 1
	var original := GameState.new()
	original.flags["done:tut_sale"] = true
	original.stock["baggie"] = 2
	var store := SaveStore.new(folder)
	var runner := JobRunner.new(original, catalog, events, store.save)
	var error := runner.start("arcade_sale", started)
	check(error.is_empty() and original.contracts.size() == 1, "the Halloween sale starts and saves: " + error)
	if original.contracts.size() != 1:
		return
	var uid: String = original.contracts[0].uid
	check(int(original.contracts[0].reward.cash) == 25, "the started sale promises a boosted $25")

	var reopened := SaveStore.new(folder)
	var loaded := reopened.load_state()
	check(loaded.contracts.size() == 1, "the sale is present on restart after expiry")
	if loaded.contracts.size() != 1:
		return
	var deal: Dictionary = loaded.contracts[0]
	check(deal.uid == uid and int(deal.started) == started, "restart preserves the original contract")
	check(int(deal.reward.cash) == 25 and int(deal.seconds) == 11 and int(deal.due) == started + 11,
		"restart preserves the event payout, duration and due time")
	var resumed := JobRunner.new(loaded, catalog, events, reopened.save)
	check(resumed.settle(uid, expiry).is_empty() and loaded.cash == 0,
		"the event ending does not finish the original contract early")
	var outcome := resumed.settle(uid, started + 11)
	check(not outcome.is_empty() and loaded.cash == 25, "collection at the saved due time pays the promised $25")

	var collected_store := SaveStore.new(folder)
	var collected := collected_store.load_state()
	var next_run := JobRunner.new(collected, catalog, events, collected_store.save)
	check(collected.contracts.is_empty() and collected.cash == 25, "the payout survives another restart")
	check(next_run.settle(uid, started + 12).is_empty() and collected.cash == 25,
		"the original contract cannot be collected twice")
	error = next_run.start("arcade_sale", started + 12)
	check(error.is_empty() and collected.contracts.size() == 1, "a new sale starts after expiry: " + error)
	if collected.contracts.size() == 1:
		var regular: Dictionary = collected.contracts[0]
		check(int(regular.reward.cash) == 20 and int(regular.seconds) == 15 and not regular.has("events"),
			"the next sale uses the regular $20 and 15 seconds")


func _remove_save(folder: String) -> void:
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(folder.path_join(file)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(folder))
