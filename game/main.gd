extends Control
## The phone. The game is played from it: the home screen lists the apps,
## Maps is the city, Messages carries tips and new work, Real Estate sells
## property, Stash holds what you carry, Calendar lists events and Settings
## holds the settings. Game rules live in the Job classes and JobRunner; the
## phone shows the state, turns taps into start and collect, and links the
## apps to each other.

const StreetStyle = preload("res://game/skin.gd")
## The opening: meet Lio, run her sale, buy your own sugar, sell it.
const TUTORIAL := ["tut_meet", "lio_catch_up", "pier_pickup", "arcade_sale"]
## What the testing jump to the endgame leaves in the wallet and Stash.
const ENDGAME_CASH := 50000
const ENDGAME_STOCK := {"baggie": 18, "taffy": 8, "brick": 2}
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
var settings := {"reduce_motion": false, "haptics": true, "banners": true, "large_text": false}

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
var _indicator: Button
var _status_time: Label
var _status_wallet: Label
var _overlay := Control.new()
var _dissolve := ColorRect.new()
var _dissolve_tween: Tween
var _pending_swap := Callable()
var _banner: PanelContainer
var _banner_title: Label
var _banner_body: Label
var _banner_link := ""
var _banner_tween: Tween
var _banner_badge: Painted
var _banner_tint := Color.WHITE
var _banner_initial := ""
var _banner_face: Texture2D
var _shown_cash := 0
var _wallet_tween: Tween
var _last_second := -1
var _announced: Dictionary = {}
var _next_tick := 0
var _next_calendar_change := 0


func _enter_tree() -> void:
	# Everything, dialogs and previews included, uses the kit's body font,
	# scroll bars and dialog look. Set here so it applies before any child is built.
	StreetStyle.dress(ThemeDB.get_default_theme())


func _ready() -> void:
	get_tree().quit_on_go_back = false
	catalog = Catalog.load_jobs()
	calendar = EventCalendar.shared()
	store = SaveStore.new(save_dir)
	state = store.load_state()
	_load_settings()
	events = GameEvents.new()
	add_child(events)
	runner = JobRunner.new(state, catalog, events, store.save, Catalog.load_targets())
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
	_dissolve.name = "Dissolve"
	_dissolve.visible = false
	_dissolve.mouse_filter = Control.MOUSE_FILTER_STOP
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://game/phone/dissolve.gdshader")
	mat.set_shader_parameter("tint", StreetStyle.NIGHT)
	_dissolve.material = mat
	_screens.add_child(_dissolve)
	_dissolve.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_banner()
	resized.connect(_safe_area)
	resized.connect(_fit_banner)
	_safe_area()
	_apply_settings()
	state.clock = now()
	runner.tick(now())
	refresh()


func now() -> int:
	return now_override if now_override >= 0 else floori(Time.get_unix_time_from_system())


func tutorial_step() -> int:
	if state.rep >= GameState.LEVELS[1] or state.flags.get("done:tut_sale", false):
		return -1
	for k in TUTORIAL.size():
		if not state.flags.get("done:" + TUTORIAL[k], false) and not state.flags.get("did:" + TUTORIAL[k], false):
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
		_display_wallet(state.cash)
	# Refresh offers and the launcher at boundaries, without rebuilding controls
	# every second. Also wake at local midnight and when the preview strip opens.
	_next_calendar_change = t + EventCalendar.DAY - posmod(t + calendar.utc_offset, EventCalendar.DAY)
	for occ in calendar.occurrences(t, HomeScreen.PREVIEW + EventCalendar.DAY):
		for boundary: int in [int(occ.start) - HomeScreen.PREVIEW, int(occ.start), int(occ.end)]:
			if boundary > t:
				_next_calendar_change = mini(_next_calendar_change, boundary)
	var on := calendar.active(t)
	wallpaper.season = str(on[0].event.id) if not on.is_empty() and state.events_available() else ""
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
	if id == "maps" and _banner_link == "messages:lio" and _is_tutorial_prompt(banner_text):
		_banner.hide()
	var app: PhoneApp = apps[id]
	if current != id:
		stack.erase(id)
		stack.append(id)
		var previous: Control = home if current == "home" else apps[current]
		current = id
		_log_screen()
		_transition(func() -> void:
			app.visible = true
			app.move_to_front()
			if previous != _screen(current):
				previous.visible = false)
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
## "maps:<place>:<job>[:<uid>]", "estate:<job>", "messages:<contact>", "stash",
## "calendar".
func follow(link: String) -> void:
	var parts := link.split(":")
	match parts[0]:
		"maps":
			var place := parts[1] if parts.size() > 1 else ""
			var job_id := parts[2] if parts.size() > 2 else ""
			var uid := parts[3] if parts.size() > 3 else ""
			var job: Job = catalog.get(job_id)
			# Texts can outlive a move. The job ID identifies the current place.
			if job:
				place = job.place
			open_app("maps", {"place": place, "job": job_id, "uid": uid})
		"estate":
			open_app("estate", {"listing": parts[1] if parts.size() > 1 else ""})
		"messages":
			open_app("messages", {"contact": parts[1] if parts.size() > 1 else ""})
		"stash":
			open_app("stash", {"targets": parts.size() > 1 and parts[1] == "targets"})
		"calendar", "settings":
			open_app(parts[0])


## Swaps screens behind a pixel dissolve: the old screen dithers out to the
## page colour, the swap happens, the new screen dithers in. Stepped, not
## smooth, like a sprite. Instant with Reduce motion.
func _transition(swap: Callable) -> void:
	if _dissolve_tween and _dissolve_tween.is_valid():
		_dissolve_tween.kill()
		if _pending_swap.is_valid():
			_pending_swap.call()
		_pending_swap = Callable()
	if settings.reduce_motion or not is_inside_tree():
		swap.call()
		_dissolve.visible = false
		return
	_pending_swap = swap
	_dissolve.visible = true
	_dissolve.move_to_front()
	var mat: ShaderMaterial = _dissolve.material
	var steps := 6
	_dissolve_tween = create_tween()
	for k in range(1, steps + 1):
		_dissolve_tween.tween_callback(mat.set_shader_parameter.bind("shown", float(k) / steps)).set_delay(0.016)
	_dissolve_tween.tween_callback(func() -> void:
		_pending_swap = Callable()
		swap.call()
		_dissolve.move_to_front())
	for k in range(steps - 1, -1, -1):
		_dissolve_tween.tween_callback(mat.set_shader_parameter.bind("shown", float(k) / steps)).set_delay(0.02)
	_dissolve_tween.tween_callback(func() -> void: _dissolve.visible = false)


func _show(id: String) -> void:
	var leaving: Control = home if current == "home" else apps[current]
	var arriving: Control = home if id == "home" else apps[id]
	current = id
	_log_screen()
	if id != "home":
		apps[id].refresh(now())
	else:
		home.refresh(now())
	arriving.modulate.a = 1.0
	arriving.scale = Vector2.ONE
	if leaving == arriving:
		arriving.visible = true
		return
	_transition(func() -> void:
		arriving.visible = true
		if leaving != _screen(current):
			leaving.visible = false)

## Debug builds on Android log each screen change, so the emulator run can tell
## an app that opened from a touch the phone never received.
func _log_screen() -> void:
	if OS.is_debug_build() and OS.get_name() == "Android":
		print("screen %s" % current)


func _screen(id: String) -> Control:
	return home if id == "home" else apps[id]


func _update_chrome() -> void:
	_status_bar.add_theme_stylebox_override("panel", StreetStyle.box(StreetStyle.NIGHT if current != "home" else Color.TRANSPARENT))
	# Inside an app the strip under it is plain, so the wallpaper's rail never shows.
	for look in ["normal", "hover", "pressed", "hover_pressed"]:
		_indicator.add_theme_stylebox_override(look, StreetStyle.box(StreetStyle.NIGHT) if current != "home" else StyleBoxEmpty.new())
	if wallpaper:
		wallpaper.animated = current == "home" and not settings.reduce_motion


## What to do next, for the home widget and the map. Includes the UID for a saved job.
func next_step(t: int) -> Dictionary:
	for deal in state.contracts:
		if t >= int(deal.due):
			var job := Job.of(catalog, deal)
			return {"text": "Collect %s" % (job.title if job else "your job"), "link": contract_link(deal),
				"place": str(deal.place), "uid": str(deal.uid)}
	if state.perk_points() > 0 and tutorial_step() < 0:
		return {"text": "Spend your perk point in Stash", "link": "stash", "place": ""}
	# Lio's lead, or its countdown once the player has started that step.
	var lead := guide_lead()
	var running := state.contracts.filter(func(deal: Dictionary) -> bool:
		return lead.is_empty() or deal.job == lead.job)
	if not running.is_empty():
		var deal: Dictionary = running[0]
		var job := Job.of(catalog, deal)
		return {"text": "%s · ready in %s" % [job.title if job else "Job", Ledger.duration(maxi(0, int(deal.due) - t))],
			"link": contract_link(deal), "place": str(deal.place), "uid": str(deal.uid)}
	if not lead.is_empty():
		return {"text": lead.title, "link": lead.link, "place": lead.place, "lead": lead.id}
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


## Lio's current lead (see Guide), or {}.
func guide_lead() -> Dictionary:
	return Guide.current(state, catalog)


## The opening's current stop, including an accepted job at that stop.
func tutorial_lead() -> Dictionary:
	if tutorial_step() < 0:
		return {}
	var lead := guide_lead()
	if str(lead.get("job", "")) not in TUTORIAL:
		return {}
	for deal in state.contracts:
		if deal.job == lead.job:
			lead["place"] = str(deal.place)
			lead["uid"] = str(deal.uid)
			break
	return lead


func _is_tutorial_prompt(text: String) -> bool:
	return not text.is_empty() and text == tutorial_lead().get("text", "")


## The player looked at a place in Maps. Lio's "take a look" leads finish on
## it; if that brings her next lead, she texts it and the game saves.
func saw_place(id: String) -> void:
	var flag := Guide.seen_flag(id)
	if id.is_empty() or state.flags.get(flag, false):
		return
	var before := guide_lead()
	state.flags[flag] = true
	if guide_lead().get("id", "") != before.get("id", ""):
		runner.tick(now())


func contract_link(deal: Dictionary) -> String:
	return "maps:%s:%s:%s" % [deal.place, deal.job, deal.uid]


# ------------------------------------------------------------------ playing

## Starts a job from any app. Returns "" or why not. With the offer the
## player saw, it starts only if those terms still hold. A tap can beat the
## next process frame when an event ends or the app resumes, so the runner
## checks them in the same save as the start.
func start_job(id: String, offer: Dictionary = {}) -> String:
	var t := now()
	var why := runner.start(id, t, str(offer.get("option", "")), offer)
	if not why.is_empty():
		return why
	buzz(18)
	var deal: Dictionary = state.contracts.back()
	if deal.job == id and int(deal.seconds) == 0:
		# Instant jobs, like the tutorial's, collect straight away.
		runner.settle(deal.uid, t)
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
	# Debug builds on Android log the frame rate and the open screen, for the emulator run.
	if OS.is_debug_build() and OS.get_name() == "Android" and t % 5 == 0:
		print("fps %s %d" % [current, Engine.get_frames_per_second()])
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
			var job := Job.of(catalog, deal)
			var maps = apps["maps"]
			var place: PlaceDef = maps.board.city.place(deal.place)
			var in_view: bool = current == "maps" and maps.showing_contract(str(deal.uid))
			if job and place and not in_view and int(deal.due) > t - 3:
				banner("MAPS", "%s is ready to collect at %s." % [job.title, place.title], contract_link(deal))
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
	_status_bar.add_child(StreetStyle.margin(row, 16, 6, 14, 4))
	_status_time = StreetStyle.label("", 16, StreetStyle.PAPER, StreetStyle.PIXEL)
	_status_time.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_status_time)
	_status_wallet = StreetStyle.label("", 16, StreetStyle.MINT, StreetStyle.PIXEL)
	_status_wallet.name = "Wallet"
	row.add_child(_status_wallet)
	var signal_bars := Painted.new(func(ci: Control) -> void:
		var base := floorf(ci.size.y * 0.5) + 5
		for k in 4:
			var h := 4 + k * 2
			ci.draw_rect(Rect2(k * 4, base - h, 3, h), StreetStyle.PAPER), Vector2(15, 18))
	row.add_child(signal_bars)
	var battery := Painted.new(func(ci: Control) -> void:
		var top := floorf(ci.size.y * 0.5) - 5
		ci.draw_rect(Rect2(0, top, 20, 10), StreetStyle.PAPER)
		ci.draw_rect(Rect2(1, top + 1, 18, 8), StreetStyle.INK)
		ci.draw_rect(Rect2(2, top + 2, 15, 6), StreetStyle.PAPER)
		ci.draw_rect(Rect2(20, top + 3, 2, 4), StreetStyle.PAPER), Vector2(22, 18))
	row.add_child(battery)
	row.resized.connect(_fit_wallet)


func _display_wallet(amount: int) -> void:
	_status_wallet.text = Ledger.compact_money(amount)
	_status_wallet.accessibility_name = "Cash balance " + Ledger.money(amount)
	_fit_wallet()


func _fit_wallet() -> void:
	var row := _status_wallet.get_parent() as HBoxContainer
	var pad := row.get_parent() as MarginContainer
	var room := minf(_status_bar.size.x, size.x)
	room -= pad.get_theme_constant("margin_left") + pad.get_theme_constant("margin_right")
	room -= row.get_theme_constant("separation") * (row.get_child_count() - 1)
	for sibling: Control in row.get_children():
		if sibling != _status_wallet:
			room -= sibling.get_combined_minimum_size().x
	StreetStyle.fit_pixel(_status_wallet, 16, room)


func _build_indicator(column: VBoxContainer) -> void:
	var bar := Button.new()
	_indicator = bar
	bar.name = "HomeIndicator"
	bar.custom_minimum_size.y = 20
	bar.accessibility_name = "Home"
	bar.focus_mode = Control.FOCUS_NONE
	for look in ["normal", "hover", "pressed", "hover_pressed"]:
		bar.add_theme_stylebox_override(look, StyleBoxEmpty.new())
	bar.pressed.connect(go_home)
	bar.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventScreenDrag and event.relative.y < -6.0:
			go_home())
	column.add_child(bar)
	var line := Painted.new(func(ci: Control) -> void:
		var w := 120.0
		var r := Rect2(floorf((ci.size.x - w) * 0.5), floorf(ci.size.y * 0.5) - 2, w, 4)
		ci.draw_rect(r.grow_individual(-1, 0, -1, 0), StreetStyle.HOME_BAR)
		ci.draw_rect(Rect2(r.position.x, r.position.y + 1, w, 2), StreetStyle.HOME_BAR))
	bar.add_child(line)
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _clock_text(t: int) -> String:
	var d := Time.get_datetime_dict_from_unix_time(t + calendar.utc_offset)
	return "%02d:%02d" % [d.hour, d.minute]


func _update_map_light(t: int) -> void:
	apps["maps"].board.view.local_hour = local_hour(t)


## The hour in Miami at t, with minutes as a fraction: 19.5 is half past seven in the evening.
func local_hour(t: int) -> float:
	return posmod(t + calendar.utc_offset, EventCalendar.DAY) / 3600.0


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
	_banner.add_theme_stylebox_override("panel", StreetStyle.box(StreetStyle.SURFACE, 8, StreetStyle.FRAME, 1))
	_banner.mouse_filter = Control.MOUSE_FILTER_STOP
	_banner.visible = false
	_overlay.add_child(_banner)
	var row := StreetStyle.row(10)
	_banner.add_child(StreetStyle.margin(row, 10, 8, 12, 8))
	_banner_badge = Painted.new(func(ci: Control) -> void:
		var c := (ci.size * 0.5).floor()
		if _banner_face:
			ci.draw_texture_rect(_banner_face, Rect2(c - Vector2(16, 16), Vector2(32, 32)), false)
			return
		PinLayer.disc(ci, c, 15, _banner_tint)
		if _banner_initial.is_empty():
			ci.draw_texture_rect(StreetStyle.ICONS["check"], Rect2(c - Vector2(7, 6), Vector2(14, 12)), false, StreetStyle.INK)
		else:
			var f: Font = StreetStyle.PIXEL
			var w := f.get_string_size(_banner_initial, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
			ci.draw_string(f, Vector2(floorf(c.x - w * 0.5) + 2, c.y + 8), _banner_initial, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, StreetStyle.INK),
		Vector2(32, 32))
	_banner_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_banner_badge)
	var text := StreetStyle.column(3)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)
	_banner_title = StreetStyle.kicker("", StreetStyle.CORAL)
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
func banner(title: String, body: String, link := "", tint: Color = StreetStyle.MINT, initial := "", face: Texture2D = null) -> void:
	banner_text = body
	if not settings.banners:
		return
	_banner_tint = tint
	_banner_initial = initial
	_banner_face = face
	_banner_badge.queue_redraw()
	_banner_title.text = title.to_upper()
	_banner_body.text = body
	_banner_link = link
	_fit_banner()
	_banner.position.y = -_banner.size.y - 10.0
	_banner.visible = true
	if _banner_tween and _banner_tween.is_valid():
		_banner_tween.kill()
	var shown_y := float(_safe.get_theme_constant("margin_top")) + 16.0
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


## Sizes the banner to the screen, when it shows and whenever the screen changes.
func _fit_banner() -> void:
	var width := minf(size.x - 16.0, 380.0)
	_banner.custom_minimum_size.x = width
	_banner_body.custom_minimum_size.x = width - 64.0
	_banner_body.size.x = width - 64.0
	_banner.reset_size()
	_banner.position.x = floorf((size.x - width) * 0.5)


## A short, confident moment in the middle of the screen: JOB DONE, LEVEL 3.
func celebrate(title: String, line: String, color: Color) -> void:
	var card := StreetStyle.column(0)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.name = "Celebration"
	var big := StreetStyle.outlined(StreetStyle.label(title, 30, color, StreetStyle.HERO))
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	big.add_theme_constant_override("outline_size", 4)
	card.add_child(big)
	var small := StreetStyle.outlined(StreetStyle.label(line, 16, StreetStyle.PAPER))
	small.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	StreetStyle.wrap(small, size.x - 20.0)
	card.add_child(small)
	card.size = Vector2(size.x - 20.0, 0)
	card.reset_size()
	card.position = Vector2(10, floorf(size.y * 0.36))
	card.pivot_offset = card.size * 0.5
	# A pixel burst behind the title, four frames: a bright star, a ring of
	# rays, scattered sparks, then the last few sparks.
	var frame := {"n": 0}
	var centre := Vector2(floorf(size.x * 0.5), card.position.y + floorf(big.get_combined_minimum_size().y * 0.5))
	var burst := Painted.new(func(ci: Control) -> void:
		var n: int = frame.n
		var reach: float = [20.0, 48.0, 76.0, 96.0][n]
		for k in 20:
			var a := TAU * k / 20.0 + (0.16 if n % 2 else 0.0)
			# Wide like the title, so the burst shows round its ends.
			var dir := Vector2(cos(a) * 1.9, sin(a) * 0.9)
			for d in (3 if n < 2 else 2):
				var r := reach - d * 12.0
				if r <= 4.0:
					continue
				var side := 6.0 if d == 0 and n < 2 else (4.0 if n < 3 else 2.0)
				var p := (centre + dir * r).floor() - Vector2(side, side) * 0.5
				if n < 3 or (k + d) % 3 == 0:
					ci.draw_rect(Rect2(p, Vector2(side, side)), color if (k + d) % 2 == 0 else StreetStyle.PAPER))
	burst.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(burst)
	burst.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(card)
	var t := create_tween()
	if not settings.reduce_motion:
		# Stepped like a sprite: 2x, 1.5x, then rest, with no smoothing between.
		card.scale = Vector2(2, 2)
		for n in range(1, 4):
			t.tween_callback(func() -> void:
				frame.n = n
				burst.queue_redraw()
				if n == 1:
					card.scale = Vector2(1.5, 1.5)
				elif n == 2:
					card.scale = Vector2.ONE).set_delay(0.06)
		t.tween_callback(burst.queue_free).set_delay(0.08)
	else:
		burst.queue_free()
	t.tween_interval(1.0)
	# Fades in two steps rather than smoothly.
	t.tween_callback(func() -> void: card.modulate.a = 0.5).set_delay(0.12)
	t.tween_callback(card.queue_free).set_delay(0.12)


func _on_cash(from: int, to: int) -> void:
	var delta := to - from
	var float_label := StreetStyle.outlined(StreetStyle.label(("+" if delta > 0 else "") + Ledger.money(delta), 8,
		StreetStyle.MINT if delta > 0 else StreetStyle.CORAL, StreetStyle.SMALL))
	_overlay.add_child(float_label)
	float_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	var anchor := _status_wallet.get_global_rect()
	float_label.position = Vector2(anchor.end.x - float_label.get_combined_minimum_size().x, anchor.end.y + 2.0).round()
	if _wallet_tween and _wallet_tween.is_valid():
		_wallet_tween.kill()
	if settings.reduce_motion:
		_shown_cash = to
		_display_wallet(to)
		var hold := create_tween()
		hold.tween_interval(1.0)
		hold.tween_callback(float_label.queue_free)
		return
	_wallet_tween = create_tween()
	_wallet_tween.tween_method(func(v: float) -> void:
		_shown_cash = roundi(v)
		_display_wallet(_shown_cash), float(from), float(to), 0.6)
	_wallet_tween.tween_callback(func() -> void:
		_shown_cash = to
		_display_wallet(to))
	var drift := create_tween().set_parallel()
	drift.tween_property(float_label, "position:y", float_label.position.y + 10.0, 0.9)
	drift.tween_property(float_label, "modulate:a", 0.0, 0.9).set_delay(0.3)
	drift.chain().tween_callback(float_label.queue_free)


func _on_settled(contract: Dictionary, outcome: Dictionary) -> void:
	# Maps puts the receipt in its drawer, clear of the landmark and pin.
	if current == "maps":
		return
	var job := Job.of(catalog, contract)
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
	if current == "maps" and last.contact == "lio" and _is_tutorial_prompt(last.text):
		return
	var who: ContactDef = Messenger.shared().contacts.get(last.contact)
	if current == "messages":
		var chat: PhoneApp = apps["messages"]
		if chat.thread.is_empty() or Messenger.unread(state, chat.thread) > 0:
			chat.refresh(now())
		if chat.thread == last.contact:
			return
	banner(who.title if who else "Messages", last.text, "messages:" + str(last.contact),
		who.color if who else StreetStyle.PINK, who.title.left(1) if who else "",
		who.portrait if who else null)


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
	var text_scale := StreetStyle.LARGE_TEXT if settings.large_text else 1.0
	if not is_equal_approx(text_scale, StreetStyle.text_scale):
		StreetStyle.set_text_scale(text_scale, self, ThemeDB.get_default_theme())
	if apps.has("maps"):
		apps["maps"].board.view.reduce_motion = settings.reduce_motion
		apps["maps"].board.camera.reduce_motion = settings.reduce_motion
	if wallpaper:
		wallpaper.reduce_motion = settings.reduce_motion
		wallpaper.animated = current == "home" and not settings.reduce_motion
		wallpaper.queue_redraw()


## Deletes both save slots and starts a new game. Settings are kept.
## For testing: moves this save to the endgame. Level 10, with the earlier
## missions, choices and targets done, every den, garage and vehicle from
## before level 10, $50,000 and stock that fits. Level 10's own work and the
## Port Warehouse are left to play. Settings offers it in debug builds only.
func jump_to_endgame() -> void:
	var top := GameState.LEVELS.size()
	state.rep = maxi(state.rep, GameState.LEVELS[top - 1])
	state.cash = maxi(state.cash, ENDGAME_CASH)
	for job: Job in catalog.values():
		if job.min_level >= top:
			continue
		if job is AcquireJob:
			var asset := (job as AcquireJob).asset
			if not state.owns_def(asset.id):
				state.add_asset(asset, job.place)
			continue
		if job.once:
			state.flags["done:" + job.id] = true
			if not job.options.is_empty() and job.follows.is_empty():
				state.flags[Job.choice_flag(job.id, job.options[0].id)] = true
		if job is ContactJob and not (job as ContactJob).sets_flag.is_empty():
			state.flags[(job as ContactJob).sets_flag] = true
	for target: MissionDef in Catalog.load_targets():
		if target.min_level < top:
			state.flags[target.completion_flag()] = true
	for item: String in ENDGAME_STOCK:
		state.stock[item] = maxi(state.count(item), int(ENDGAME_STOCK[item]))
	var inventory := Inventory.shared()
	while inventory.blocks(state, state.stock) > inventory.capacity(state) and state.count("baggie") > 0:
		state.stock["baggie"] -= 1
	Messenger.shared().catch_up(state, catalog)
	# Lio's lead for the endgame arrives, and the save is written either way.
	runner.tick(now())
	state.revision += 1
	store.save(state)
	_shown_cash = state.cash
	for app: PhoneApp in apps.values():
		app.reset()
	stack.clear()
	_show("home")
	refresh()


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
