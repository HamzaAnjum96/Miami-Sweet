extends Control
## The phone. The game is played from it: the home screen lists the apps,
## Maps is the city, Messages carries tips and new work, Real Estate sells
## property, Stash holds what you carry, Calendar lists events and Settings
## holds the settings. Game rules live in the Job classes and JobRunner; the
## phone shows the state, turns taps into start and collect, and links the
## apps to each other.

const StreetStyle = preload("res://game/skin.gd")
const TUTORIAL := ["tut_meet", "tut_pickup", "tut_sale"]
const APP_SCRIPTS := {
	"maps": preload("res://game/phone/maps_app.gd"),
	"messages": preload("res://game/phone/messages_app.gd"),
	"estate": preload("res://game/phone/estate_app.gd"),
	"stash": preload("res://game/phone/stash_app.gd"),
	"calendar": preload("res://game/phone/calendar_app.gd"),
	"settings": preload("res://game/phone/settings_app.gd"),
}
const APP_TITLES := {"maps": "Maps", "messages": "Messages", "estate": "Real Estate", "stash": "Stash",
	"calendar": "Calendar", "settings": "Settings"}

## Folder for the save slots and settings. Tests point this somewhere temporary.
var save_dir := "user://"
## A fixed unix time for tests; -1 uses the device clock.
var now_override := -1

var store: SaveStore
var state: GameState
var catalog: Dictionary
var runner: JobRunner
var events: GameEvents
var calendar: EventCalendar
var settings := {"reduce_motion": false, "haptics": true, "banners": true}

var wallpaper: Wallpaper
var home: HomeScreen
## App id -> PhoneApp.
var apps: Dictionary = {}
## Apps opened since the home screen, oldest first. Back walks it.
var stack: Array[String] = []
## "home" or the id of the app on screen.
var current := "home"
## The last notification banner's text, for tests.
var banner_text := ""

var _safe := MarginContainer.new()
var _screens := Control.new()
var _status_bar := PanelContainer.new()
var _status_time: Label
var _status_wallet: Label
var _overlay := Control.new()
var _banner: PanelContainer
var _banner_title: Label
var _banner_body: Label
var _banner_link := ""
var _banner_tween: Tween
var _banner_badge: Painted
var _banner_tint := Color.WHITE
var _banner_initial := ""
var _shown_cash := 0
var _wallet_tween: Tween
var _last_second := -1
var _announced: Dictionary = {}
var _next_tick := 0
var _next_calendar_change := 0


func _ready() -> void:
	get_tree().quit_on_go_back = false
	catalog = Catalog.load_jobs()
	calendar = EventCalendar.shared()
	store = SaveStore.new(save_dir)
	state = store.load_state()
	_load_settings()
	events = GameEvents.new()
	add_child(events)
	runner = JobRunner.new(state, catalog, events, store.save)
	events.cash_changed.connect(_on_cash)
	events.job_settled.connect(_on_settled)
	events.level_up.connect(_on_level)
	events.messages_arrived.connect(_on_texts)
	_shown_cash = state.cash

	wallpaper = Wallpaper.new()
	add_child(wallpaper)
	wallpaper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_safe)
	_safe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := StreetStyle.column(0)
	_safe.add_child(column)
	_build_status(column)
	_screens.name = "Screens"
	_screens.clip_contents = true
	_screens.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_screens)
	_build_indicator(column)
	home = HomeScreen.new()
	home.setup(self)
	_screens.add_child(home)
	home.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for id: String in APP_SCRIPTS:
		var app: PhoneApp = APP_SCRIPTS[id].new()
		_screens.add_child(app)
		app.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		app.setup(self, id, APP_TITLES[id])
		app.visible = false
		apps[id] = app
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_banner()
	resized.connect(_safe_area)
	_safe_area()
	_apply_settings()
	state.clock = now()
	runner.tick(now())
	refresh()


func now() -> int:
	return now_override if now_override >= 0 else floori(Time.get_unix_time_from_system())


func tutorial_step() -> int:
	for k in TUTORIAL.size():
		if not state.flags.get("done:" + TUTORIAL[k], false):
			return k
	return -1


## Redraws the phone for the current state.
func refresh() -> void:
	var t := now()
	state.clock = t
	_status_time.text = _clock_text(t)
	_update_map_light(t)
	if not (_wallet_tween and _wallet_tween.is_running()):
		_shown_cash = state.cash
		_status_wallet.text = StreetStyle.money(state.cash)
	# Refresh offers and the launcher at boundaries, without rebuilding controls
	# every second. Also wake at local midnight and when the preview strip opens.
	_next_calendar_change = t + EventCalendar.DAY - posmod(t + calendar.utc_offset, EventCalendar.DAY)
	for occ in calendar.occurrences(t, HomeScreen.PREVIEW + EventCalendar.DAY):
		for boundary: int in [int(occ.start) - HomeScreen.PREVIEW, int(occ.start), int(occ.end)]:
			if boundary > t:
				_next_calendar_change = mini(_next_calendar_change, boundary)
	var on := calendar.active(t)
	wallpaper.season = str(on[0].event.id) if not on.is_empty() and state.flags.get("done:tut_sale", false) else ""
	home.refresh(t)
	if current != "home":
		apps[current].refresh(t)
	_update_chrome()


# ---------------------------------------------------------------- navigation

## Opens an app, or brings it forward, with an optional deep-link payload.
func open_app(id: String, payload: Dictionary = {}) -> void:
	if not apps.has(id):
		return
	buzz(8)
	var app: PhoneApp = apps[id]
	if current != id:
		stack.erase(id)
		stack.append(id)
		var previous: Control = home if current == "home" else apps[current]
		current = id
		_reveal(app, previous)
	app.opened(payload)
	app.refresh(now())
	_update_chrome()


## Back: inside the app first, then to the previous app, then home.
## Returns false when already home.
func back() -> bool:
	if current == "home":
		return false
	var app: PhoneApp = apps[current]
	if app.handle_back():
		return true
	stack.erase(current)
	var previous := stack[-1] if not stack.is_empty() else "home"
	_show(previous)
	return true


func go_home() -> void:
	if current == "home":
		return
	stack.clear()
	_show("home")


## Follows a link from a text, a widget or a button: "maps:<place>",
## "maps:<place>:<job>", "estate:<job>", "messages:<contact>", "stash",
## "calendar".
func follow(link: String) -> void:
	var parts := link.split(":")
	match parts[0]:
		"maps":
			open_app("maps", {"place": parts[1] if parts.size() > 1 else "", "job": parts[2] if parts.size() > 2 else ""})
		"estate":
			open_app("estate", {"listing": parts[1] if parts.size() > 1 else ""})
		"messages":
			open_app("messages", {"contact": parts[1] if parts.size() > 1 else ""})
		"stash", "calendar", "settings":
			open_app(parts[0])


func _reveal(app: Control, previous: Control) -> void:
	app.visible = true
	app.move_to_front()
	if settings.reduce_motion or not is_inside_tree():
		previous.visible = false
		return
	app.pivot_offset = app.size * 0.5
	app.scale = Vector2(0.94, 0.94)
	app.modulate.a = 0.0
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(app, "scale", Vector2.ONE, 0.2)
	t.tween_property(app, "modulate:a", 1.0, 0.16)
	t.chain().tween_callback(func() -> void:
		if previous != _screen(current):
			previous.visible = false)


func _show(id: String) -> void:
	var leaving: Control = home if current == "home" else apps[current]
	var arriving: Control = home if id == "home" else apps[id]
	current = id
	arriving.visible = true
	arriving.modulate.a = 1.0
	arriving.scale = Vector2.ONE
	if id != "home":
		apps[id].refresh(now())
	else:
		home.refresh(now())
	if leaving == arriving:
		return
	if settings.reduce_motion or not is_inside_tree():
		leaving.visible = false
	else:
		leaving.move_to_front()
		leaving.pivot_offset = leaving.size * 0.5
		var t := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		t.tween_property(leaving, "modulate:a", 0.0, 0.14)
		t.tween_property(leaving, "scale", Vector2(0.96, 0.96), 0.14)
		t.chain().tween_callback(func() -> void:
			leaving.visible = leaving == _screen(current)
			leaving.modulate.a = 1.0
			leaving.scale = Vector2.ONE)
	_update_chrome()


func _screen(id: String) -> Control:
	return home if id == "home" else apps[id]


func _update_chrome() -> void:
	_status_bar.add_theme_stylebox_override("panel", StreetStyle.box(StreetStyle.INK if current != "home" else Color.TRANSPARENT))
	wallpaper.animated = current == "home" and not settings.reduce_motion


## What to do next, for the home widget and the map: {text, link, place}.
func next_step(t: int) -> Dictionary:
	for deal in state.contracts:
		if t >= int(deal.due):
			var job: Job = catalog.get(deal.job)
			return {"text": "Collect %s" % (job.title if job else "your job"), "link": "maps:%s:%s" % [deal.place, deal.job],
				"place": str(deal.place)}
	var step := tutorial_step()
	if step >= 0:
		var job: Job = catalog[TUTORIAL[step]]
		var titles := ["Meet Lio at the Night Window", "Collect your baggie at Tide Pier", "Sell it at Palm Arcade"]
		return {"text": titles[step], "link": "maps:" + job.place, "place": job.place}
	if state.perk_points() > 0:
		return {"text": "Spend your perk point in Stash", "link": "stash", "place": ""}
	if not state.contracts.is_empty():
		var deal: Dictionary = state.contracts[0]
		var job: Job = catalog.get(deal.job)
		return {"text": "%s · ready in %s" % [job.title if job else "Job", Ledger.duration(maxi(0, int(deal.due) - t))],
			"link": "maps:%s:%s" % [deal.place, deal.job], "place": str(deal.place)}
	var best_sale := ""
	var best_pickup := ""
	for job: Job in catalog.values():
		if not job.lock(state).is_empty() or not job.blocked_reason(state).is_empty():
			continue
		if job is SaleJob and best_sale.is_empty():
			best_sale = job.place
		elif job is PickupJob and best_pickup.is_empty():
			best_pickup = job.place
	var places: CityData = apps["maps"].board.city
	if not best_sale.is_empty():
		return {"text": "Sell at %s" % places.place(best_sale).title, "link": "maps:" + best_sale, "place": best_sale}
	if not best_pickup.is_empty():
		return {"text": "Buy stock at %s" % places.place(best_pickup).title, "link": "maps:" + best_pickup,
			"place": best_pickup}
	return {"text": "Open Maps and pick a place", "link": "maps", "place": ""}


# ------------------------------------------------------------------ playing

## Starts a job from any app. Returns "" or why not.
func start_job(id: String, offer: Dictionary = {}) -> String:
	var t := now()
	# A tap can beat the next process frame when an event ends or the app resumes.
	if not offer.is_empty():
		state.clock = t
		var job: Job = catalog[id]
		var current_offer := job.quote(state)
		for field in ["cost", "reward", "seconds", "odds"]:
			if offer[field] != current_offer[field]:
				return "Offer changed. Check the new terms and tap again."
	var why := runner.start(id, t)
	if not why.is_empty():
		return why
	buzz(18)
	var job: Job = catalog[id]
	if job.seconds == 0:
		# Instant jobs, like the tutorial's, collect straight away.
		for deal in state.contracts:
			if deal.job == id:
				runner.settle(deal.uid, t)
				break
	refresh()
	return ""


## Collects a finished job. Returns the outcome, or {} if it wasn't ready.
func collect(uid: String) -> Dictionary:
	var outcome := runner.settle(uid, now())
	if not outcome.is_empty():
		buzz(30)
	refresh()
	return outcome


func learn(perk_id: String) -> String:
	state.clock = now()
	var why := runner.learn(perk_id)
	refresh()
	return why


func buzz(ms: int) -> void:
	if settings.haptics and OS.get_name() == "Android":
		Input.vibrate_handheld(ms, 0.6)


func _process(_delta: float) -> void:
	var t := now()
	if t == _last_second:
		return
	var calendar_changed := t < _last_second or t >= _next_calendar_change
	_last_second = t
	state.clock = t
	_status_time.text = _clock_text(t)
	_update_map_light(t)
	var newly_ready := false
	var just_finished := false
	for deal in state.contracts:
		if t < int(deal.due):
			_announced.erase(deal.uid)
		elif not _announced.has(deal.uid):
			_announced[deal.uid] = true
			newly_ready = true
			events.job_ready.emit(deal)
			just_finished = just_finished or int(deal.due) > t - 3
			var job: Job = catalog.get(deal.job)
			var place: PlaceDef = apps["maps"].board.city.place(deal.place)
			if job and place and int(deal.due) > t - 3:
				banner("MAPS", "%s is ready to collect at %s." % [job.title, place.title], "maps:%s:%s" % [deal.place, deal.job])
	if just_finished:
		buzz(15)
	if calendar_changed or t >= _next_tick:
		_next_tick = t + 20
		runner.tick(t)
	if newly_ready or calendar_changed:
		refresh()
	elif current == "home":
		if not state.contracts.is_empty():
			home.update_step(t)
	else:
		apps[current].tick(t)


# --------------------------------------------------------------- chrome

func _build_status(column: VBoxContainer) -> void:
	_status_bar.name = "StatusBar"
	column.add_child(_status_bar)
	var row := StreetStyle.row(8)
	_status_bar.add_child(StreetStyle.margin(row, 18, 4, 16, 4))
	_status_time = StreetStyle.label("", 13, StreetStyle.PAPER)
	_status_time.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_status_time)
	_status_wallet = StreetStyle.label("", 15, StreetStyle.MINT, StreetStyle.DISPLAY)
	_status_wallet.name = "Wallet"
	row.add_child(_status_wallet)
	row.add_child(Painted.new(func(ci: Control) -> void:
		for k in 4:
			var h := 3.0 + k * 2.5
			ci.draw_rect(Rect2(k * 4.0, 13.0 - h, 3.0, h), StreetStyle.PAPER), Vector2(16, 14)))
	row.add_child(Painted.new(func(ci: Control) -> void:
		ci.draw_rect(Rect2(0, 2, 20, 10), StreetStyle.PAPER, false, 1.2)
		ci.draw_rect(Rect2(2, 4, 13, 6), StreetStyle.PAPER)
		ci.draw_rect(Rect2(20.5, 5, 2, 4), StreetStyle.PAPER), Vector2(24, 14)))


func _build_indicator(column: VBoxContainer) -> void:
	var bar := Button.new()
	bar.name = "HomeIndicator"
	bar.flat = true
	bar.custom_minimum_size.y = 24
	bar.accessibility_name = "Home"
	bar.focus_mode = Control.FOCUS_NONE
	for look in ["normal", "hover", "pressed"]:
		bar.add_theme_stylebox_override(look, StyleBoxEmpty.new())
	bar.pressed.connect(go_home)
	bar.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventScreenDrag and event.relative.y < -6.0:
			go_home())
	column.add_child(bar)
	var line := Painted.new(func(ci: Control) -> void:
		var w := 118.0
		ci.draw_rect(Rect2((ci.size.x - w) * 0.5, ci.size.y * 0.5 - 2.5, w, 5), Color(StreetStyle.PAPER, 0.75)))
	bar.add_child(line)
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _clock_text(t: int) -> String:
	var d := Time.get_datetime_dict_from_unix_time(t + calendar.utc_offset)
	return "%02d:%02d" % [d.hour, d.minute]


func _update_map_light(t: int) -> void:
	apps["maps"].board.view.local_hour = floori(posmod(t + calendar.utc_offset, EventCalendar.DAY) / 3600.0)


func _safe_area() -> void:
	if OS.get_name() != "Android" or get_window().size.x <= 0:
		return
	var rect := DisplayServer.get_display_safe_area()
	var win := get_window().size
	var ratio := size / Vector2(win)
	_safe.add_theme_constant_override("margin_left", roundi(maxi(rect.position.x, 0) * ratio.x))
	_safe.add_theme_constant_override("margin_top", roundi(maxi(rect.position.y, 0) * ratio.y))
	_safe.add_theme_constant_override("margin_right", roundi(maxi(win.x - rect.end.x, 0) * ratio.x))
	_safe.add_theme_constant_override("margin_bottom", roundi(maxi(win.y - rect.end.y, 0) * ratio.y))


# ------------------------------------------------- banners and celebrations

func _build_banner() -> void:
	_banner = PanelContainer.new()
	_banner.name = "Banner"
	_banner.add_theme_stylebox_override("panel", StreetStyle.box(Color(StreetStyle.SURFACE, 0.97), 16, Color(StreetStyle.PAPER, 0.18), 1))
	_banner.mouse_filter = Control.MOUSE_FILTER_STOP
	_banner.visible = false
	_overlay.add_child(_banner)
	var row := StreetStyle.row(12)
	_banner.add_child(StreetStyle.margin(row, 12, 10, 14, 10))
	_banner_badge = Painted.new(func(ci: Control) -> void:
		var c := ci.size * 0.5
		ci.draw_circle(c, 16.0, _banner_tint, true, -1.0, true)
		if _banner_initial.is_empty():
			ci.draw_polyline(PackedVector2Array([c + Vector2(-6, 0), c + Vector2(-1.5, 5), c + Vector2(7, -5)]), StreetStyle.INK, 2.5, true)
		else:
			var f := StreetStyle.DISPLAY
			var w := f.get_string_size(_banner_initial, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
			ci.draw_string(f, Vector2(c.x - w * 0.5, c.y + 6), _banner_initial, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, StreetStyle.INK),
		Vector2(34, 34))
	_banner_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_banner_badge)
	var text := StreetStyle.column(2)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)
	_banner_title = StreetStyle.kicker("", StreetStyle.CORAL, 12)
	text.add_child(_banner_title)
	_banner_body = StreetStyle.label("", 14, StreetStyle.PAPER)
	_banner_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_banner_body.max_lines_visible = 2
	text.add_child(_banner_body)
	_banner.gui_input.connect(func(event: InputEvent) -> void:
		if (event is InputEventMouseButton or event is InputEventScreenTouch) and not event.pressed:
			_banner.visible = false
			if not _banner_link.is_empty():
				follow(_banner_link))


## A notification sliding down from the top. Tap it to follow its link.
func banner(title: String, body: String, link := "", tint: Color = StreetStyle.MINT, initial := "") -> void:
	banner_text = body
	if not settings.banners:
		return
	_banner_tint = tint
	_banner_initial = initial
	_banner_badge.queue_redraw()
	_banner_title.text = title.to_upper()
	_banner_body.text = body
	_banner_link = link
	var width := minf(size.x - 20.0, 420.0)
	_banner.custom_minimum_size.x = width
	_banner_body.custom_minimum_size.x = width - 74.0
	_banner_body.size.x = width - 74.0
	_banner.reset_size()
	_banner.position = Vector2((size.x - width) * 0.5, -_banner.size.y - 10.0)
	_banner.visible = true
	if _banner_tween and _banner_tween.is_valid():
		_banner_tween.kill()
	var shown_y := float(_safe.get_theme_constant("margin_top")) + 30.0
	if settings.reduce_motion:
		_banner.position.y = shown_y
		_banner_tween = create_tween()
		_banner_tween.tween_interval(4.0)
	else:
		_banner_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_banner_tween.tween_property(_banner, "position:y", shown_y, 0.35)
		_banner_tween.tween_interval(3.8)
		_banner_tween.tween_property(_banner, "position:y", -_banner.size.y - 10.0, 0.25).set_trans(Tween.TRANS_CUBIC)
	_banner_tween.tween_callback(func() -> void: _banner.visible = false)


## A short, confident moment in the middle of the screen: JOB DONE, LEVEL 3.
func celebrate(title: String, line: String, color: Color) -> void:
	var card := StreetStyle.column(0)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.name = "Celebration"
	var big := StreetStyle.label(title, 46, color, StreetStyle.DISPLAY)
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	big.add_theme_color_override("font_outline_color", Color(StreetStyle.INK, 0.9))
	big.add_theme_constant_override("outline_size", 10)
	card.add_child(big)
	var small := StreetStyle.label(line, 15, StreetStyle.PAPER)
	small.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	small.add_theme_color_override("font_outline_color", Color(StreetStyle.INK, 0.9))
	small.add_theme_constant_override("outline_size", 6)
	StreetStyle.wrap(small, size.x - 40.0)
	card.add_child(small)
	_overlay.add_child(card)
	card.size = Vector2(size.x - 40.0, 0)
	card.reset_size()
	card.position = Vector2(20, size.y * 0.36)
	card.pivot_offset = card.size * 0.5
	var t := create_tween()
	if not settings.reduce_motion:
		card.scale = Vector2(1.25, 1.25)
		card.modulate.a = 0.0
		t.set_parallel().tween_property(card, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_property(card, "modulate:a", 1.0, 0.12)
		t = t.chain()
	t.tween_interval(1.1)
	t.tween_property(card, "modulate:a", 0.0, 0.3)
	t.tween_callback(card.queue_free)


func _on_cash(from: int, to: int) -> void:
	var delta := to - from
	var float_label := StreetStyle.label(("+" if delta > 0 else "−") + StreetStyle.money(absi(delta)), 15,
		StreetStyle.MINT if delta > 0 else StreetStyle.CORAL, StreetStyle.DISPLAY)
	float_label.add_theme_color_override("font_outline_color", StreetStyle.INK)
	float_label.add_theme_constant_override("outline_size", 5)
	_overlay.add_child(float_label)
	var anchor := _status_wallet.get_global_rect()
	float_label.position = Vector2(anchor.position.x - 8.0, anchor.end.y + 2.0)
	if _wallet_tween and _wallet_tween.is_valid():
		_wallet_tween.kill()
	if settings.reduce_motion:
		_shown_cash = to
		_status_wallet.text = StreetStyle.money(to)
		var hold := create_tween()
		hold.tween_interval(1.0)
		hold.tween_callback(float_label.queue_free)
		return
	_wallet_tween = create_tween()
	_wallet_tween.tween_method(func(v: float) -> void:
		_shown_cash = roundi(v)
		_status_wallet.text = StreetStyle.money(_shown_cash), float(from), float(to), 0.6)
	var drift := create_tween().set_parallel()
	drift.tween_property(float_label, "position:y", float_label.position.y + 18.0, 0.9)
	drift.tween_property(float_label, "modulate:a", 0.0, 0.9).set_delay(0.3)
	drift.chain().tween_callback(float_label.queue_free)


func _on_settled(contract: Dictionary, outcome: Dictionary) -> void:
	var job: Job = catalog.get(contract.job)
	var title := "JOB DONE"
	match str(outcome.get("result", "clean")):
		"messy":
			title = "MESSY"
		"busted":
			title = "BUSTED"
	var color := StreetStyle.MINT if title == "JOB DONE" else (StreetStyle.GOLD if title == "MESSY" else StreetStyle.CORAL)
	var gained := Ledger.describe(outcome.gain)
	celebrate(title, "%s%s" % [job.title if job else "", ("  ·  " + gained) if not gained.is_empty() else ""], color)


func _on_level(level: int) -> void:
	var t := create_tween()
	t.tween_interval(1.5)
	t.tween_callback(func() -> void: celebrate("LEVEL %d" % level, "A perk point is waiting in Stash.", StreetStyle.CORAL))


func _on_texts(texts: Array) -> void:
	home.refresh(now())
	var last: Dictionary = texts[-1]
	var who: ContactDef = Messenger.shared().contacts.get(last.contact)
	if current == "messages":
		var chat: PhoneApp = apps["messages"]
		if chat.thread.is_empty() or Messenger.unread(state, chat.thread) > 0:
			chat.refresh(now())
		if chat.thread == last.contact:
			return
	banner(who.title if who else "Messages", last.text, "messages:" + str(last.contact),
		who.color if who else StreetStyle.PINK, who.title.left(1) if who else "")


# ---------------------------------------------------------------- settings

func set_setting(key: String, value: bool) -> void:
	settings[key] = value
	_apply_settings()
	var file := ConfigFile.new()
	for k: String in settings:
		file.set_value("phone", k, settings[k])
	file.save(save_dir.path_join("settings.cfg"))


func _load_settings() -> void:
	var file := ConfigFile.new()
	if file.load(save_dir.path_join("settings.cfg")) == OK:
		for k: String in settings:
			settings[k] = bool(file.get_value("phone", k, settings[k]))


func _apply_settings() -> void:
	wallpaper.animated = current == "home" and not settings.reduce_motion
	if apps.has("maps"):
		apps["maps"].board.view.reduce_motion = settings.reduce_motion
		apps["maps"].board.camera.reduce_motion = settings.reduce_motion


## Deletes both save slots and starts a new game. Settings are kept.
func reset_progress() -> void:
	for k in 2:
		var path := save_dir.path_join("street-%d.save" % k)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	store = SaveStore.new(save_dir)
	state = store.load_state()
	runner.state = state
	runner.store = store.save
	_shown_cash = state.cash
	_announced.clear()
	for app: PhoneApp in apps.values():
		app.reset()
	stack.clear()
	_show("home")
	runner.tick(now())
	refresh()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree():
		for app: PhoneApp in apps.values():
			if app.has_method("close_dialogs") and app.close_dialogs():
				return
		if not back():
			get_tree().quit()
