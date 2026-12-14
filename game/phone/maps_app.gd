extends PhoneApp
## Maps: the city with its pins, and a sheet for the selected place. The
## sheet leads with one job in a fixed order (what you pay, what you get,
## how long it takes), keeps its action in reach at the bottom and scrolls
## anything longer. A job that can't start says why and offers a way to
## sort it out, without ever starting anything itself. A den or garage you
## don't own opens its listing in Real Estate.

const Board = preload("res://game/map_board.gd")
const KINDS := {"MEETING": "MEET", "WORK": "WORK", "PICKUP": "PICKUP", "SALE": "SALE", "DROP": "DROP", "DEN": "DEN", "BUY": "BUY"}
const STARTER_STOPS: Array[String] = ["tide_pier", "palm_arcade", "night_window"]
const DRAWER := Color("#21182f")
const TRIM := Color("#aa82d6")
const QUIET_TRIM := Color("#695285")
## The sheet never covers more than this share of the map.
const SHEET_SHARE := 0.5
## A choice between offers may cover a little more, so both cards show at once.
const CHOICE_SHARE := 0.66
const OFFER_SHARE := 0.36
const SHEET_INSET := 6.0
const SHEET_BOTTOM := 6.0
const SHEET_PADDING := 10
const COLLECT_WIDTH := 112

var board: Control
var selected := ""
## The job shown in full on the sheet; others at the place are listed below it.
var focus_job := ""
var _focus_uid := ""
var _offer_window_end := -1
var _sheet_revision := -1
var _market_clock: Label
var _market_clock_prefix := ""
## A receipt shown at the top of the sheet right after a collection.
var notice := ""
var sheet: PanelContainer
var sheet_scroll: ScrollContainer
var sheet_content: VBoxContainer
var action_box: VBoxContainer
## The sheet's main button, when it does something.
var action_button: Button
## A button that leads to whatever unblocks the job.
var route_button: Button
## Contract uid -> its countdown label.
var clock_labels: Dictionary = {}
var _progress: Dictionary = {}
var _jobs_open := false
var _jobs_button: Button
var _jobs_caption: Label
var _jobs_status: Label
var _handle: Button
var _drawer_skin: StyleBoxTexture
var _ticket_skin: StyleBoxTexture
var _ticket_panel: PanelContainer
var _ticket_summary: Button
var _ticket_title: HBoxContainer
var _ticket_uid := ""
var _expanded_ticket_uid := ""
var _offer_details := false
var _place_status: Dictionary = {}
## Job id -> the option the player last tapped on its cards.
var _choices := {}
## Where a link from the sheet came from, so Back can return to it.
var _trail: Array[Dictionary] = []
var _last_start := {}
## Lio's next stop, offered after the player finishes the step she pointed at.
var _next_stop := {}
var _choice_open := false
## Folded down to its title and button, to give the map more room.
var collapsed := false
var _stage := Control.new()
var _opened_once := false


func wants_header() -> bool:
	return false


func build() -> void:
	_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stage.clip_contents = true
	_stage.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	body.add_child(_stage)
	board = Board.new()
	_stage.add_child(board)
	board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	board.camera.zoom_level = 0.68
	board.place_pressed.connect(func(id: String) -> void: select(id))
	sheet = PanelContainer.new()
	sheet.name = "JobSheet"
	_drawer_skin = StreetStyle.box(DRAWER, 8, QUIET_TRIM, 1)
	_ticket_skin = StreetStyle.box(DRAWER, 8, DRAWER.lerp(StreetStyle.MINT, 0.40), 1)
	sheet.add_theme_stylebox_override("panel", _drawer_skin)
	_stage.add_child(sheet)
	sheet.minimum_size_changed.connect(_size_sheet)
	var column := StreetStyle.column(6)
	sheet.add_child(StreetStyle.margin(column, SHEET_PADDING, 2, SHEET_PADDING, 8))
	_handle = Button.new()
	_handle.name = "SheetHandle"
	_handle.custom_minimum_size.y = 12
	_handle.focus_mode = Control.FOCUS_NONE
	_handle.accessibility_name = "Fold or unfold the job details"
	for state_name in ["normal", "hover", "pressed", "hover_pressed"]:
		_handle.add_theme_stylebox_override(state_name, StyleBoxEmpty.new())
	_handle.pressed.connect(func() -> void: fold(sheet_scroll.visible))
	_handle.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventScreenDrag and absf(event.relative.y) > 4.0:
			fold(event.relative.y > 0.0))
	column.add_child(_handle)
	var bar := Painted.new(func(ci: Control) -> void:
		var x := floorf(ci.size.x * 0.5) - 15
		var y := 4 + int(_handle.is_pressed())
		ci.draw_rect(Rect2(x, y + 1, 30, 2), QUIET_TRIM)
		ci.draw_rect(Rect2(x + 2, y, 26, 1), TRIM))
	_handle.add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_handle.button_down.connect(bar.queue_redraw)
	_handle.button_up.connect(bar.queue_redraw)
	sheet_scroll = ScrollContainer.new()
	sheet_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(sheet_scroll)
	sheet_content = StreetStyle.column(6)
	sheet_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sheet_scroll.add_child(sheet_content)
	var footer := StreetStyle.row(8)
	column.add_child(footer)
	_ticket_panel = PanelContainer.new()
	_ticket_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_ticket_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(_ticket_panel)
	_ticket_summary = Button.new()
	_ticket_summary.name = "TicketDetails"
	_ticket_summary.custom_minimum_size.y = 44
	StreetStyle.style_row(_ticket_summary, DRAWER.lightened(0.02))
	_ticket_summary.pressed.connect(func() -> void: fold(false))
	_ticket_panel.add_child(_ticket_summary)
	_ticket_title = StreetStyle.row(4)
	_ticket_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var summary_pad := StreetStyle.margin(_ticket_title, 5, 3, 4, 3)
	summary_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ticket_panel.add_child(summary_pad)
	_ticket_panel.hide()
	action_box = StreetStyle.column(8)
	action_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(action_box)
	_floating_button("MapBack", Vector2(10, 10), func(ci: Control) -> void:
		var c := (ci.size * 0.5).floor()
		for k in 7:
			ci.draw_rect(Rect2(c.x - 1 + absf(k - 3.0) * 2 - 3, c.y - 7 + k * 2, 4, 3), StreetStyle.PAPER),
		func() -> void: phone.back(), "Back")
	var locate := _floating_button("Locate", Vector2(-54, 10), func(ci: Control) -> void:
		var m := (ci.size * 0.5).floor()
		PinLayer.ring(ci, m, 8, StreetStyle.MINT)
		PinLayer.ring(ci, m, 7, StreetStyle.MINT)
		PinLayer.disc(ci, m, 2, StreetStyle.MINT)
		for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			for k in range(9, 14):
				ci.draw_rect(Rect2(m + d * k - Vector2.ONE, Vector2(2, 2)), StreetStyle.MINT),
		func() -> void: _locate(), "Show the next stop")
	locate.anchor_left = 1.0
	locate.anchor_right = 1.0
	_build_jobs_button()
	# A deep link builds the sheet while the app is still hidden behind the
	# screen transition, before its controls have widths. Fit it again once
	# it shows and has been laid out.
	visibility_changed.connect(func() -> void:
		if is_visible_in_tree() and not selected.is_empty():
			_fit_when_laid_out())
	# Sizes are only known once the app has been laid out on screen.
	_stage.resized.connect(func() -> void:
		if not selected.is_empty() or is_visible_in_tree():
			_build_sheet(phone.now())
			_fit_sheet()
			# A deep link can arrive before the hidden board has a size.
			# Wait for its camera and the sheet to finish the new layout.
			call_deferred("_focus_after_resize"))


func _fit_when_laid_out() -> void:
	await get_tree().process_frame
	if not is_visible_in_tree() or selected.is_empty():
		return
	var covered: float = board.inset_bottom
	_fit_sheet()
	# If the sheet grew over the pin, glide it back into the open part of the map.
	if board.inset_bottom > covered + 1.0:
		board.focus(selected, true)


func _focus_after_resize() -> void:
	if not selected.is_empty():
		_fit_sheet()
		board.focus(selected, true)


func _floating_button(id: String, at: Vector2, glyph: Callable, action: Callable, spoken: String) -> Button:
	var b := Button.new()
	b.name = id
	b.custom_minimum_size = Vector2(44, 44)
	b.size = b.custom_minimum_size
	b.position = at
	b.accessibility_name = spoken
	StreetStyle.style_button(b, DRAWER, TRIM)
	b.pressed.connect(action)
	_stage.add_child(b)
	var art := Painted.new(glyph)
	StreetStyle.button_content(b, art, 0, 0, 0, 2)
	return b


## Maps opens where the player left it. Only the first opening, with nothing
## to show yet, starts at the next step; links and the locate button move the
## map because the player asked.
func opened(payload: Dictionary) -> void:
	_trail.clear()
	_jobs_open = false
	var place: String = payload.get("place", "")
	var job: String = payload.get("job", "")
	var deal := _contract(str(payload.get("uid", "")))
	if not deal.is_empty():
		place = str(deal.place)
		job = str(deal.job)
	if place.is_empty() and selected.is_empty() and not _opened_once:
		place = phone.next_step(phone.now()).place
	if not place.is_empty() or not deal.is_empty():
		select(place, job, not _opened_once, str(deal.get("uid", "")))
	_opened_once = true


func reset() -> void:
	selected = ""
	focus_job = ""
	_focus_uid = ""
	_jobs_open = false
	notice = ""
	_opened_once = false
	collapsed = false
	_ticket_uid = ""
	_expanded_ticket_uid = ""
	_offer_details = false
	_choices.clear()
	_trail.clear()
	_last_start = {}
	_next_stop = {}


## Back returns to the offer a supplier or vehicle link was followed from,
## until the player picks a place by hand.
func handle_back() -> bool:
	if _jobs_open:
		_toggle_jobs()
		return true
	if _trail.is_empty():
		return false
	var last: Dictionary = _trail.pop_back()
	if last.get("jobs", false):
		if not _jobs_button.visible:
			return false
		_toggle_jobs()
		return true
	_show_place(last.place, last.job, false, str(last.get("uid", "")))
	return true


## Selects a place: the map glides so its pin sits in the open part of the
## map, and the sheet shows its jobs.
func select(id: String, job := "", instant := false, uid := "") -> void:
	# Choosing a place by hand starts a new path for Back.
	_trail.clear()
	_show_place(id, job, instant, uid)


func _show_place(id: String, job := "", instant := false, uid := "") -> void:
	var mapped: bool = board.city.place(id) != null
	if not mapped and not phone.state.contracts.any(func(deal: Dictionary) -> bool: return deal.place == id):
		return
	selected = id
	focus_job = job
	_focus_uid = uid
	_jobs_open = false
	notice = ""
	collapsed = false
	_expanded_ticket_uid = ""
	_offer_details = false
	_next_stop = {}
	phone.buzz(8)
	if mapped:
		phone.saw_place(id)
	refresh(phone.now())
	sheet_scroll.scroll_vertical = 0
	if mapped:
		board.focus(id, instant)


func refresh(now: int) -> void:
	_offer_window_end = phone.runner.market.window_end(selected, now)
	_sheet_revision = phone.state.revision
	var scroll := sheet_scroll.scroll_vertical
	_show_pins(now)
	_update_jobs_button(now)
	_build_sheet(now)
	_fit_sheet()
	call_deferred("_fit_sheet")
	if _jobs_open:
		sheet_scroll.set_deferred("scroll_vertical", scroll)


func tick(now: int) -> void:
	var end: int = phone.runner.market.window_end(selected, now)
	if not _jobs_open and (end != _offer_window_end or _sheet_revision != phone.state.revision):
		refresh(now)
		return
	_show_pins(now)
	if is_instance_valid(_market_clock):
		_market_clock.text = (_market_clock_prefix + Ledger.duration(maxi(0, _offer_window_end - now))).to_upper()
	for uid: String in clock_labels:
		var deal := _contract(uid)
		var clock: Label = clock_labels[uid]
		if deal.is_empty() or not is_instance_valid(clock):
			continue
		var remaining := Ledger.duration(maxi(0, int(deal.due) - now))
		clock.text = remaining if _jobs_open else "Ready in " + remaining
		var bar: Painted = _progress.get(uid)
		if is_instance_valid(bar):
			bar.queue_redraw()


func _contract(uid: String) -> Dictionary:
	if uid.is_empty():
		return {}
	for deal in phone.state.contracts:
		if deal.uid == uid:
			return deal
	return {}


func showing_contract(uid: String) -> bool:
	return not _jobs_open and (_ticket_uid == uid or clock_labels.has(uid))


func _show_pins(now: int) -> void:
	var state: GameState = phone.state
	_place_status.clear()
	var progress := {}
	var related := {}
	for p in board.city.places:
		_place_status[p.id] = JobBoard.pin(p.id, state, phone.catalog, now, phone.runner.market)
		if int(_place_status[p.id]) == JobBoard.Status.READY:
			related[p.district] = true
	for deal in state.contracts:
		progress[deal.place] = clampf(float(now - int(deal.started)) / maxf(1.0, float(deal.seconds)), 0.0, 1.0)
	var shown: PlaceDef = board.city.place(selected)
	if shown:
		related[shown.district] = true
	var boosted := {}
	var cal: EventCalendar = phone.calendar
	if not cal.active(now).is_empty():
		for job: Job in phone.catalog.values():
			if not boosted.has(job.place) and job.lock(state).is_empty() and not cal.boost(job, state).is_empty():
				boosted[job.place] = true
	board.suggested = phone.next_step(now).place
	board.view.has_car = state.owns_vehicle("car")
	board.show_state(_place_status, progress, selected, state.level(), related, boosted)


func _locate() -> void:
	var step: Dictionary = phone.next_step(phone.now())
	if not str(step.place).is_empty():
		phone.follow(step.link)
	elif not selected.is_empty():
		select(selected)


# ---------------------------------------------------------------- active jobs

func _build_jobs_button() -> void:
	_jobs_button = Button.new()
	_jobs_button.name = "ActiveJobs"
	_jobs_button.custom_minimum_size = Vector2(112, 44)
	StreetStyle.style_button(_jobs_button, DRAWER, TRIM)
	_jobs_button.pressed.connect(_toggle_jobs)
	_stage.add_child(_jobs_button)
	_jobs_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_jobs_button.offset_left = -122
	_jobs_button.offset_right = -10
	_jobs_button.offset_top = 62
	_jobs_button.offset_bottom = 106
	var contents := StreetStyle.row(7)
	contents.mouse_filter = Control.MOUSE_FILTER_IGNORE
	contents.add_child(StreetStyle.icon("clock", 22, StreetStyle.VIOLET, 1))
	var labels := StreetStyle.column(2)
	labels.mouse_filter = Control.MOUSE_FILTER_IGNORE
	labels.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_jobs_caption = StreetStyle.label("Jobs", 16, StreetStyle.PAPER, StreetStyle.PIXEL)
	_jobs_status = StreetStyle.kicker("")
	labels.add_child(_jobs_caption)
	labels.add_child(_jobs_status)
	contents.add_child(labels)
	StreetStyle.button_content(_jobs_button, contents, 8, 1, 8, 2)
	_jobs_button.hide()


func _active_deals() -> Array[Dictionary]:
	return phone.state.contracts.duplicate()


func _update_jobs_button(now: int) -> void:
	var deals := _active_deals()
	_jobs_button.visible = not deals.is_empty()
	if deals.is_empty():
		_jobs_open = false
		return
	var ready := 0
	for deal in deals:
		if int(deal.due) <= now:
			ready += 1
	var running := deals.size() - ready
	_jobs_caption.text = "Close" if _jobs_open else "Jobs"
	_jobs_status.text = "%d ready" % ready if ready > 0 else "%d running" % running
	_jobs_status.add_theme_color_override("font_color", StreetStyle.MINT if ready > 0 else StreetStyle.GOLD)
	_jobs_button.accessibility_name = "%s jobs, %d ready, %d running" % ["Close" if _jobs_open else "View", ready, running]


func _toggle_jobs() -> void:
	_jobs_open = not _jobs_open
	if _jobs_open:
		_trail.clear()
	refresh(phone.now())
	sheet_scroll.set_deferred("scroll_vertical", 0)


func _active_jobs(now: int) -> void:
	var heading := StreetStyle.label("Active jobs", 16, StreetStyle.PAPER, StreetStyle.PIXEL)
	var title := StreetStyle.margin(heading, 1, 5, 1, 3)
	title.name = "ActiveJobsTitle"
	sheet_content.add_child(title)
	var deals := _active_deals()
	deals.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.due) < int(b.due))
	for deal in deals:
		sheet_content.add_child(_active_job_row(deal, now))


func _active_job_row(deal: Dictionary, now: int) -> Button:
	var job := SavedJob.for_display(phone.catalog, deal)
	var place := _display_place(str(deal.place))
	var ready := int(deal.due) <= now
	var tone := StreetStyle.MINT if ready else StreetStyle.GOLD
	var key := Button.new()
	key.name = "ActiveJob_" + str(deal.uid)
	key.custom_minimum_size.y = 50
	key.accessibility_name = "View %s at %s" % [job.title, place.title]
	StreetStyle.style_row(key, DRAWER.lerp(StreetStyle.MINT, 0.10) if ready else StreetStyle.WIDGET)
	var row := StreetStyle.row(7)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_portrait(place, 32))
	var labels := StreetStyle.column(2)
	labels.mouse_filter = Control.MOUSE_FILTER_IGNORE
	labels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	labels.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var title := StreetStyle.label(job.title, 16, StreetStyle.PAPER, StreetStyle.PIXEL)
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	labels.add_child(title)
	var location := place.title
	if ready:
		var payout := Ledger.describe(ActionContract.payout(deal), "", "  /  ")
		if not payout.is_empty():
			location += "  ·  " + payout
	var where := StreetStyle.kicker(location, StreetStyle.MUTED)
	where.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	labels.add_child(where)
	row.add_child(labels)
	var status := StreetStyle.kicker("Ready" if ready else Ledger.duration(int(deal.due) - now), tone)
	status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(status)
	if not ready:
		clock_labels[deal.uid] = status
	var arrow := StreetStyle.kicker("→", tone)
	arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(arrow)
	StreetStyle.button_content(key, row, 8, 3, 8, 4)
	key.pressed.connect(func() -> void:
		if not _contract(str(deal.uid)).is_empty():
			select(deal.place, deal.job, false, deal.uid)
			_trail.append({"jobs": true}))
	return key


# ------------------------------------------------------------------ the sheet

func _build_sheet(now: int) -> void:
	StreetStyle.clear(sheet_content)
	_market_clock = null
	StreetStyle.clear(action_box)
	StreetStyle.clear(_ticket_title)
	_ticket_uid = ""
	_choice_open = false
	clock_labels.clear()
	_progress.clear()
	action_button = null
	route_button = null
	var width := maxf(_stage.size.x - SHEET_INSET * 2.0 - SHEET_PADDING * 2.0, 200.0)
	if phone.store.locked:
		_heading("SAVE", "Progress unavailable", phone.store.error, width)
		return
	if _jobs_open:
		_active_jobs(now)
		return
	if selected.is_empty() and _contract(_focus_uid).is_empty():
		_heading("MIAMI", "Pick a place", "Tap a pin to see its jobs.", width)
		return
	var mapped: bool = board.city.place(selected) != null
	var place := _display_place(selected)
	if not notice.is_empty():
		var ink := StreetStyle.MINT if notice.begins_with("Collected") else StreetStyle.GOLD
		sheet_content.add_child(StreetStyle.wrap(StreetStyle.label(notice, 12, ink), width))
	if not _next_stop.is_empty():
		_next_sheet(now, width)
		return
	var rows := JobBoard.at(selected, phone.state, phone.catalog, now, phone.runner.market)
	if not mapped:
		rows = rows.filter(func(row: Dictionary) -> bool: return row.has("contract"))
	if rows.is_empty():
		if mapped:
			sheet_content.add_child(_place_rail(place))
		var visit: Dictionary = phone.runner.market.visit(selected, phone.state) if mapped else {}
		if visit.is_empty():
			_heading(place.title.to_upper(), "Nothing here right now", "Check nearby locations for offers.", width)
		else:
			sheet_content.add_child(StreetStyle.wrap(StreetStyle.label(visit.greeting, 14), width))
			if visit.open and _offer_window_end > now:
				_show_market_clock("Next offer in ", now)
		return
	var lead := -1
	if not _focus_uid.is_empty():
		lead = rows.find_custom(func(info: Dictionary) -> bool: return info.get("contract", {}).get("uid", "") == _focus_uid)
	if lead < 0 and not focus_job.is_empty():
		lead = rows.find_custom(func(info: Dictionary) -> bool: return info.job.id == focus_job)
	lead = maxi(lead, 0)
	var row: Dictionary = rows[lead]
	if int(row.status) == JobBoard.Status.READY:
		_build_ticket(row, place, width)
	if _shows_choice(row):
		_choice(row, place, width)
		for k in rows.size():
			if k != lead:
				_compact(rows[k])
		if not phone.store.error.is_empty():
			sheet_content.add_child(StreetStyle.wrap(StreetStyle.label(phone.store.error, 12, StreetStyle.GOLD), width))
		return
	var deal: Dictionary = row.get("contract", {})
	if deal.is_empty() and int(row.status) != JobBoard.Status.LOCKED:
		deal = row.job.quote(phone.state)
	var rotating := deal.has("market_window") and not deal.has("uid")
	if rotating:
		_show_market_clock("Offer ends in ", now)
	var summary := _offer_summary(row.job, deal, width) if int(row.status) == JobBoard.Status.AVAILABLE else null
	var switch_to := {}
	for candidate in rows:
		var other: Job = candidate.job
		if other.id != row.job.id and (other is RouteUpgradeJob
				or (row.job is RouteUpgradeJob and not other.market_window.is_empty())):
			switch_to = candidate
			break
	var rail: Control = _place_rail(place, switch_to) if mapped and _ticket_uid.is_empty() else null
	# On short screens with long terms, fit the quote first. The same place shortcuts are just below it.
	var rail_first := summary != null or not switch_to.is_empty() or _stage.size.y >= 630.0 or deal.is_empty()
	if rail and rail_first:
		sheet_content.add_child(rail)
	if summary:
		# The short quote is the detail affordance, so the primary action can stay full width.
		summary.name = "OfferSummary" if _offer_details else "JobQuote"
		sheet_content.add_child(summary)
	if summary == null or _offer_details:
		_lead(row, place, deal, now, width, summary != null)
		if rotating:
			var visit: Dictionary = phone.runner.market.visit(selected, phone.state)
			sheet_content.add_child(StreetStyle.wrap(StreetStyle.label(visit.greeting, 14, StreetStyle.MUTED), width))
		if rail and not rail_first:
			sheet_content.add_child(rail)
		for k in rows.size():
			if k != lead and rows[k] != switch_to:
				_compact(rows[k])
	_actions(row, now, deal)
	if not phone.store.error.is_empty():
		sheet_content.add_child(StreetStyle.wrap(StreetStyle.label(phone.store.error, 12, StreetStyle.GOLD), width))


func _show_market_clock(prefix: String, now: int) -> void:
	_market_clock_prefix = prefix
	_market_clock = StreetStyle.kicker(prefix + Ledger.duration(maxi(0, _offer_window_end - now)), StreetStyle.GOLD)
	_market_clock.name = "MarketClock"
	sheet_content.add_child(_market_clock)


## After the player finishes the step Lio pointed at: her next stop is the main
## action, with this place's other offers under it.
func _next_sheet(now: int, width: float) -> void:
	var stop := _next_stop
	sheet_content.add_child(StreetStyle.kicker("Lio  ·  next stop", StreetStyle.CORAL, 13))
	var title := StreetStyle.wrap(StreetStyle.label(str(stop.title), 16, StreetStyle.PAPER, StreetStyle.PIXEL), width)
	title.name = "NextStopTitle"
	sheet_content.add_child(title)
	for row in JobBoard.at(selected, phone.state, phone.catalog, now, phone.runner.market):
		_compact(row)
	var link: String = stop.link
	var target: PlaceDef = board.city.place(str(stop.place)) if not str(stop.place).is_empty() else null
	var caption := "Go to " + target.title if link.begins_with("maps:") and target else str(stop.link_label)
	_primary(caption, StreetStyle.CORAL, func() -> void: _take_next(link))
	action_button.name = "NextStop"


func _build_ticket(row: Dictionary, place: PlaceDef, width: float) -> void:
	var title: String = row.job.title
	var payout := Ledger.describe(ActionContract.payout(row.contract), "", "  ·  ")
	_ticket_uid = str(row.contract.uid)
	_ticket_summary.accessibility_name = "View details for " + title
	var portrait := _portrait(place, 28)
	portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_ticket_title.add_child(portrait)
	var caption := StreetStyle.column(1)
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_ticket_title.add_child(caption)
	var name_label := StreetStyle.kicker(title, StreetStyle.PAPER)
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	caption.add_child(name_label)
	if not payout.is_empty():
		_ticket_summary.accessibility_name += ", payout " + payout
		var amount := StreetStyle.wrap(StreetStyle.label(payout, 14, StreetStyle.MINT, StreetStyle.BODY_MEDIUM), width * 0.5)
		amount.name = "TicketPayout"
		amount.max_lines_visible = 2
		amount.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		caption.add_child(amount)
	caption.add_child(StreetStyle.kicker("View details", StreetStyle.VIOLET))


# ------------------------------------------------------------------ choices

## A job that offers options shows them as stacked cards until one runs.
## A missing vehicle still allows a comparison before buying one.
func _shows_choice(row: Dictionary) -> bool:
	var job: Job = row.job
	if not job.choosable():
		return false
	var status := int(row.status)
	return status in [JobBoard.Status.AVAILABLE, JobBoard.Status.BLOCKED] \
		or (status == JobBoard.Status.LOCKED and not job.vehicle.is_empty() and row.reason == "Needs a " + job.vehicle)


## The option selected on a job's cards: the player's last tap, else the
## first that can start, else the first.
func _picked(job: Job) -> String:
	var tapped: String = _choices.get(job.id, "")
	if job.find_option(tapped):
		return tapped
	for option in job.options:
		if job.variant(option.id).blocked_reason(phone.state).is_empty():
			return option.id
	return job.options[0].id


## The job whose terms follow this job's choice, e.g. the refill after a delivery.
func _follower(job: Job) -> Job:
	for other: Job in phone.catalog.values():
		if other.follows == job.id:
			return other
	return null


## Stacked cards, one per option: what it needs and what you hold, the
## payout, the time and the regular order it leads to. Tapping a card selects
## it. The action at the bottom starts the selected option on the terms shown.
func _choice(row: Dictionary, place: PlaceDef, width: float) -> void:
	var job: Job = row.job
	var state: GameState = phone.state
	var locked := str(row.reason) if int(row.status) == JobBoard.Status.LOCKED else ""
	var picked := _picked(job)
	_choice_open = true
	# The pin and the place shortcuts below name the place, so the offers get the room.
	sheet_content.add_child(StreetStyle.wrap(StreetStyle.label(job.title, 16, StreetStyle.PAPER, StreetStyle.PIXEL), width))
	var follower := _follower(job)
	var chosen: Job = null
	var chosen_option: JobOption = null
	var chosen_terms := {}
	var chosen_why := ""
	for option in job.options:
		var copy := job.variant(option.id)
		var terms := copy.quote(state)
		var why := locked if not locked.is_empty() else copy.blocked_reason(state)
		var next: Dictionary = follower.variant(option.id).quote(state) if follower and follower.find_option(option.id) else {}
		sheet_content.add_child(_option_card(copy, option, terms, why, option.id == picked, next, width))
		if option.id == picked:
			chosen = copy
			chosen_option = option
			chosen_terms = terms
			chosen_why = why
	if chosen_terms.has("events"):
		sheet_content.add_child(_event_chip(chosen_terms))
	if not chosen.blurb.is_empty():
		var brief := StreetStyle.wrap(StreetStyle.label(chosen.blurb, 13, StreetStyle.MUTED), width)
		brief.name = "JobBrief"
		sheet_content.add_child(brief)
	# The offers come first. The place shortcuts follow them.
	sheet_content.add_child(_place_rail(place))
	if chosen_why.is_empty():
		var verb := job.verb if not job.verb.is_empty() else job.action()
		_primary("%s · %s" % [verb, chosen_option.label], StreetStyle.CORAL,
			func() -> void: _start(job.id, chosen_terms))
		return
	var route := _route(chosen, chosen_why)
	if not route.is_empty():
		route_button = _button(route.label, StreetStyle.SURFACE, StreetStyle.PAPER)
		route_button.name = "Route"
		var link: String = route.link
		route_button.pressed.connect(func() -> void: _follow_route(chosen, chosen_why, link))
	else:
		var b := _button(_why(chosen_why), StreetStyle.SURFACE, StreetStyle.MUTED)
		b.disabled = true


func _option_card(copy: Job, option: JobOption, terms: Dictionary, why: String, chosen: bool,
		next: Dictionary, width: float) -> Control:
	var state: GameState = phone.state
	var card := PanelContainer.new()
	card.name = "JobQuote" if chosen else "Option_" + option.id
	card.set_meta("option", option.id)
	card.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var inner := width - 22.0
	var column := StreetStyle.column(1)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Name, state and payout on one line.
	var top := StreetStyle.row(6)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var name_label := StreetStyle.label(option.label, 16, StreetStyle.PAPER, StreetStyle.PIXEL)
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(name_label)
	var mark_text := "Selected" if chosen else ("Ready" if why.is_empty() else _short(why))
	var mark := StreetStyle.kicker(mark_text, StreetStyle.CORAL if chosen or not why.is_empty() else StreetStyle.MINT)
	mark.name = "Mark"
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(mark)
	var pay := Ledger.describe(terms.reward, "")
	var cash := StreetStyle.label(pay, 17, StreetStyle.MINT, StreetStyle.DISPLAY)
	cash.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(cash)
	column.add_child(top)
	# What it takes: the goods, and how long the car is out.
	var need := Ledger.describe(terms.cost, "", ", ")
	var duration := Ledger.duration(int(terms.seconds))
	var takes := duration + (" by " + copy.vehicle if not copy.vehicle.is_empty() else "")
	var deal_line := HFlowContainer.new()
	deal_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	deal_line.add_theme_constant_override("h_separation", 12)
	deal_line.add_theme_constant_override("v_separation", 0)
	var timer_icon := "car" if StreetStyle.ICONS.has(copy.vehicle) else "clock"
	for part in [["bag", need, StreetStyle.VIOLET, terms.cost], [timer_icon, takes, StreetStyle.GOLD, {}]]:
		var group := StreetStyle.row(4)
		group.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var glyph := _bundle_icon(part[3], part[0], part[2])
		glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		group.add_child(glyph)
		group.add_child(StreetStyle.label(part[1], 13, StreetStyle.PAPER, StreetStyle.BODY_MEDIUM))
		deal_line.add_child(group)
	column.add_child(deal_line)
	var held := PackedStringArray()
	for item: String in terms.cost.get("items", {}):
		held.append(Ledger.label(item, state.count(item)))
	var have := "You have " + ", ".join(held)
	column.add_child(StreetStyle.wrap(StreetStyle.label(have, 12, StreetStyle.MUTED), inner))
	var regular := ""
	if not next.is_empty():
		regular = "Refill: %s for %s" % [Ledger.describe(next.cost, "", ", "), Ledger.describe(next.reward, "")]
		column.add_child(StreetStyle.wrap(StreetStyle.label(regular, 12, StreetStyle.MUTED), inner))
	if chosen and not why.is_empty():
		var missing := StreetStyle.wrap(StreetStyle.label(_why(why), 12, StreetStyle.CORAL, StreetStyle.BODY_MEDIUM), inner)
		missing.name = "Missing"
		column.add_child(missing)
	var pad := StreetStyle.margin(column, 9, 2, 9, 5)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hit := Button.new()
	hit.name = "Pick"
	StreetStyle.style_row(hit, DRAWER.lerp(StreetStyle.CORAL, 0.12) if chosen else StreetStyle.WIDGET)
	hit.accessibility_name = "%s%s. Hand over %s for %s, %s. %s.%s%s" % ["Selected: " if chosen else "", option.label, need,
		pay, takes, have, (" Then the regular order: " + regular.trim_prefix("Refill: ") + ".") if not regular.is_empty() else "",
		(" " + why + ".") if not why.is_empty() else ""]
	var job_id := copy.id
	hit.pressed.connect(func() -> void:
		if chosen:
			return
		_choices[job_id] = option.id
		phone.buzz(6)
		refresh(phone.now())
		var shown := sheet_content.get_node_or_null("JobQuote")
		if shown:
			sheet_scroll.ensure_control_visible.call_deferred(shown))
	card.add_child(hit)
	card.add_child(pad)
	return card


## Stable shortcuts for the three first stops. Elsewhere use the nearest places with offers.
func _place_rail(place: PlaceDef, switch_to: Dictionary = {}) -> Control:
	var stops: Array[String] = STARTER_STOPS.duplicate()
	if not stops.has(place.id):
		var nearby: Array[PlaceDef] = []
		for candidate: PlaceDef in board.city.places:
			var status := int(_place_status.get(candidate.id, -1))
			if candidate != place and status >= 0 and status != JobBoard.Status.LOCKED:
				nearby.append(candidate)
		nearby.sort_custom(func(a: PlaceDef, b: PlaceDef) -> bool:
			return place.position.distance_squared_to(a.position) < place.position.distance_squared_to(b.position))
		stops = [place.id]
		if not nearby.is_empty():
			stops.push_front(nearby[0].id)
		if nearby.size() > 1:
			stops.append(nearby[1].id)
	if not switch_to.is_empty() and stops.size() >= 3:
		stops.remove_at(0 if stops.back() == place.id else stops.size() - 1)
	var rail := StreetStyle.row(0)
	rail.name = "PlaceRail"
	for id in stops:
		var stop: PlaceDef = board.city.place(id)
		var chosen := id == selected
		var divided := rail.get_child_count() > 0
		var key := Button.new()
		StreetStyle.style_row(key, DRAWER.lerp(StreetStyle.CORAL, 0.12) if chosen else StreetStyle.WIDGET)
		key.name = "Place_" + id
		key.accessibility_name = ("Selected place, " if chosen else "Show ") + stop.title
		key.custom_minimum_size.y = 44
		key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cells := StreetStyle.column(2)
		cells.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cells.alignment = BoxContainer.ALIGNMENT_CENTER
		var picture := _portrait(stop, 24)
		picture.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		cells.add_child(picture)
		var title := StreetStyle.label(stop.title, 8, StreetStyle.PAPER if chosen else StreetStyle.MUTED, StreetStyle.PIXEL)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		cells.add_child(title)
		StreetStyle.button_content(key, cells, 3, 1, 3, 3)
		var edge := Painted.new(func(ci: Control) -> void:
			if divided:
				ci.draw_rect(Rect2(0, 0, 1, ci.size.y), QUIET_TRIM.darkened(0.34))
			if chosen:
				ci.draw_rect(Rect2(0, ci.size.y - 2, ci.size.x, 2), StreetStyle.CORAL))
		key.add_child(edge)
		edge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		key.pressed.connect(func() -> void:
			if id == selected:
				board.focus(id)
			else:
				select(id))
		rail.add_child(key)
	if not switch_to.is_empty():
		var caption := "Route" if switch_to.job is RouteUpgradeJob else "Stock"
		var shortcut := StreetStyle.button(caption, StreetStyle.WIDGET, StreetStyle.PAPER, 13)
		shortcut.name = "TradeSwitch"
		shortcut.accessibility_name = "View " + str(switch_to.job.title)
		shortcut.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		shortcut.custom_minimum_size.y = 44
		shortcut.pressed.connect(func() -> void: _focus_row(switch_to))
		rail.add_child(shortcut)
	return rail


func _display_place(id: String) -> PlaceDef:
	var place: PlaceDef = board.city.place(id)
	if place:
		return place
	var previous := PlaceDef.new()
	previous.id = id
	previous.title = id.capitalize() if not id.is_empty() else "Previous location"
	previous.icon = "map"
	return previous


## The place's lot cut from the map by tools/iso/pictures.js: the same building in the same
## colours. Its pixels are map pixels, drawn at half a unit like the map at its usual zoom.
func _portrait(place: PlaceDef, extent: int) -> Control:
	var path := "res://assets/pixel/map_places/%s.png" % place.id
	if ResourceLoader.exists(path, "Texture2D"):
		var picture := _pixel_picture(load(path), extent, 0.5)
		# Smaller than half size on a narrow phone: blend rather than drop pixels.
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		return picture
	var key := place.icon if StreetStyle.ICONS.has(place.icon) else "map"
	return StreetStyle.icon(key, extent, StreetStyle.VIOLET, 2)


## Pixel art fitted into a square: whole steps of unit (units per art pixel) when it fits.
func _pixel_picture(portrait: Texture2D, extent: int, unit := 1.0) -> Control:
	var scale := float(extent) / maxf(portrait.get_width(), portrait.get_height())
	var drawn := portrait.get_size() * (scale if scale < unit else floorf(scale / unit) * unit)
	return Painted.new(func(ci: Control) -> void:
		ci.draw_texture_rect(portrait, Rect2(((ci.size - drawn) * 0.5).floor(), drawn), false), Vector2(extent, extent))


func _lead(row: Dictionary, place: PlaceDef, deal: Dictionary, now: int, width: float, compact := false) -> void:
	var job: Job = row.job
	var status: int = row.status
	var state: GameState = phone.state
	var district: DistrictDef = board.city.district(place.district)
	var where := "%s  ·  %s" % [place.title, district.title] if district else place.title
	var caption := StreetStyle.column(1)
	if not compact:
		var title := StreetStyle.label(job.title, 16, StreetStyle.MUTED if status == JobBoard.Status.LOCKED else StreetStyle.PAPER, StreetStyle.PIXEL)
		caption.add_child(StreetStyle.wrap(title, width))
	caption.add_child(StreetStyle.wrap(StreetStyle.label(where, 8, StreetStyle.MUTED, StreetStyle.PIXEL), width))
	sheet_content.add_child(caption)
	var den_site := ActionContract.site(deal) if not deal.is_empty() else job.work_site(state)
	var den := state.den_at(den_site)
	if not den.is_empty():
		var busy := state.active_at(den_site)
		var equipment: String = ProductionCatalog.STATIONS.get(den.get("station", ""), "Production site")
		if int(den.get("batches", 1)) > 1:
			equipment += "  ·  %d× batches" % int(den.batches)
		var slots := StreetStyle.label(equipment + "  ·  " + ("%d active" % busy if busy > 0 else "Free"), 8,
			StreetStyle.MUTED, StreetStyle.PIXEL)
		slots.name = "DenSlots"
		sheet_content.add_child(StreetStyle.wrap(slots, width))
	if status == JobBoard.Status.LOCKED:
		sheet_content.add_child(StreetStyle.wrap(StreetStyle.label(str(row.reason), 13, StreetStyle.MUTED), width))
		if not job.blurb.is_empty():
			sheet_content.add_child(StreetStyle.wrap(StreetStyle.label(job.blurb, 13, StreetStyle.MUTED), width))
		return
	var quote := _facts(deal, width)
	quote.name = "JobQuote"
	sheet_content.add_child(quote)
	if deal.has("events"):
		sheet_content.add_child(_event_chip(deal))
	if status == JobBoard.Status.BLOCKED:
		sheet_content.add_child(StreetStyle.wrap(StreetStyle.label(_why(str(row.reason)), 13, StreetStyle.CORAL), width))
	if not job.blurb.is_empty():
		var brief := StreetStyle.wrap(StreetStyle.label(job.blurb, 13, StreetStyle.MUTED), width)
		brief.name = "JobBrief"
		sheet_content.add_child(brief)


## Simple trades fit in a compact, tappable quote. Mixed and event quotes keep their labels.
func _offer_summary(job: Job, deal: Dictionary, width: float) -> Button:
	if not (job is SaleJob or job is PickupJob) or deal.has("events"):
		return null
	var paid := Ledger.describe(deal.cost, "")
	var received := Ledger.describe(deal.reward, "")
	if paid.is_empty() or received.is_empty() or deal.cost.get("items", {}).size() > 1:
		return null
	var takes := Ledger.duration(int(deal.seconds)) if int(deal.seconds) > 0 else "Now"
	const GAP := 9
	const PAD := 8
	const TERM_GAP := 6
	var line := StreetStyle.row(GAP)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var words := StreetStyle.column(3)
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var title := StreetStyle.label(job.title, 16, StreetStyle.PAPER, StreetStyle.PIXEL)
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	words.add_child(title)
	line.add_child(words)
	var terms := StreetStyle.row(TERM_GAP)
	terms.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var face := StreetStyle.face(StreetStyle.BODY_MEDIUM, 13)
	var font: Font = face[0]
	var terms_width := 0.0
	for term in [[paid, StreetStyle.MUTED], ["·", StreetStyle.DIM], [received, StreetStyle.MINT],
			["·", StreetStyle.DIM], [takes, StreetStyle.MUTED]]:
		var label := StreetStyle.label(term[0], 13, term[1], StreetStyle.BODY_MEDIUM)
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		terms.add_child(label)
		terms_width += ceilf(font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, face[1]).x)
	words.add_child(terms)
	var caret := Painted.new(func(ci: Control) -> void:
		var y := floorf(ci.size.y * 0.5)
		var direction := -1 if _offer_details else 1
		for k in 3:
			ci.draw_rect(Rect2(1 + k, y + k * direction - 1, 7 - k * 2, 1), StreetStyle.VIOLET), Vector2(9, 9))
	line.add_child(caret)
	var gutter := sheet_scroll.get_v_scroll_bar().get_combined_minimum_size().x
	terms_width += (terms.get_child_count() - 1) * TERM_GAP
	var art_room := width - gutter - PAD * 2 - GAP * 2 - caret.custom_minimum_size.x - terms_width
	if art_room < 16.0:
		line.free()
		return null
	var pickup := job is PickupJob
	var art := _bundle_icon(deal.reward if pickup else deal.cost, "pickup" if pickup else "sale",
		StreetStyle.VIOLET, 32 if art_room >= 32.0 else 16)
	line.add_child(art)
	line.move_child(art, 0)
	var key := Button.new()
	StreetStyle.style_row(key, DRAWER.lightened(0.025))
	key.custom_minimum_size.y = 54
	key.accessibility_name = "%s. Pay %s, get %s, takes %s. %s details." % [job.title, paid, received, takes,
		"Hide" if _offer_details else "Show"]
	StreetStyle.button_content(key, line, PAD, 3, PAD, 3)
	key.pressed.connect(_toggle_offer_details)
	return key


func _toggle_offer_details() -> void:
	_offer_details = not _offer_details
	refresh(phone.now())
	if _offer_details:
		var quote := sheet_content.get_node_or_null("JobQuote")
		if quote:
			sheet_scroll.ensure_control_visible.call_deferred(quote)
	else:
		sheet_scroll.set_deferred("scroll_vertical", 0)


## A single stock type gets its own art. Mixed bundles keep their category glyph.
func _bundle_icon(bundle: Dictionary, fallback: String, tint: Color, extent := 16) -> Control:
	var items: Dictionary = bundle.get("items", {})
	if items.size() == 1 and int(bundle.get("cash", 0)) == 0 and not bundle.has("asset"):
		var item: String = items.keys()[0]
		if int(items[item]) != 0:
			return StreetStyle.product_icon(item, extent)
	return StreetStyle.icon(fallback, extent, tint)


## You pay / You get / Takes, always in that order.
func _facts(deal: Dictionary, width: float) -> Control:
	var strip := PanelContainer.new()
	strip.add_theme_stylebox_override("panel", StreetStyle.box(StreetStyle.WIDGET))
	var usual: Dictionary = deal.get("usual", {})
	var reward := ActionContract.payout(deal)
	var stock: Dictionary = deal.cost.get("items", {})
	var mixed := stock.size() > 1
	var cell_width := (width - 6.0) / (3.45 if mixed else 3.2)
	var pay := Ledger.describe(deal.cost, "", "\n" if mixed else "  /  ")
	var got := Ledger.describe(reward, "")
	var takes := Ledger.duration(int(deal.seconds)) if int(deal.seconds) > 0 else "Now"
	var got_note := ""
	var takes_note := ""
	if not usual.is_empty():
		if int(usual.cash) > 0 and int(reward.get("cash", 0)) != int(usual.cash):
			got_note = "usually " + Ledger.money(int(usual.cash))
		if int(usual.seconds) != int(deal.seconds):
			takes_note = "usually " + Ledger.duration(int(usual.seconds))
	var pay_icon := "banknote" if deal.cost.has("cash") else "bag"
	var get_icon := "banknote" if reward.has("cash") else ("house" if reward.has("asset") else "pickup")
	var fields := [
		["PAY", pay_icon, pay if not pay.is_empty() else "Nothing", "", StreetStyle.VIOLET, StreetStyle.PAPER, deal.cost, 1.45 if mixed else 1.0],
		["GET", get_icon, got if not got.is_empty() else "—", got_note, StreetStyle.MINT, StreetStyle.MINT, reward, 1.0 if mixed else 1.20],
		["TIME", "clock", takes, takes_note, StreetStyle.GOLD, StreetStyle.PAPER, {}, 1.0],
	]
	var action := int(deal.action)
	var stacked := (mixed and action == ActionContract.Kind.PRODUCTION) or action == ActionContract.Kind.DEN_CONFIGURATION
	var face := StreetStyle.face(StreetStyle.BODY, 16)
	var font: Font = face[0]
	# Use full-width rows when a column would break a product name or an amount.
	for fact: Array in fields:
		var column_width: float = cell_width * fact[7] - 16.0
		for word in str(fact[2]).replace("\n", " ").split(" ", false):
			if font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, face[1]).x > column_width:
				stacked = true
				break
	var facts: BoxContainer = StreetStyle.column(0) if stacked else StreetStyle.row(0)
	strip.add_child(StreetStyle.margin(facts, 2, 5, 2, 5))
	for fact: Array in fields:
		if facts.get_child_count() > 0:
			var divider := ColorRect.new()
			divider.color = StreetStyle.LINE
			divider.custom_minimum_size = Vector2(0, 1) if stacked else Vector2(1, 0)
			divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
			facts.add_child(divider)
		var cell: BoxContainer = StreetStyle.row(8) if stacked else StreetStyle.column(2)
		var label_row := StreetStyle.row(4)
		label_row.add_child(_bundle_icon(fact[6], fact[1], fact[4]))
		label_row.add_child(StreetStyle.kicker(fact[0], StreetStyle.MUTED))
		if stacked:
			label_row.custom_minimum_size.x = 52
			label_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		cell.add_child(label_row)
		var value := StreetStyle.label(fact[2], 16, fact[5])
		value.name = str(fact[0]).capitalize() + "Value"
		var ratio: float = fact[7]
		StreetStyle.wrap(value, width - 80.0 if stacked else cell_width * ratio - 16.0)
		var values := StreetStyle.column(1)
		values.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		values.add_child(value)
		if not str(fact[3]).is_empty():
			values.add_child(StreetStyle.wrap(StreetStyle.label(fact[3], 10, StreetStyle.GOLD), value.size.x))
		cell.add_child(values)
		var v_pad := 3 if stacked else 1
		var padded := StreetStyle.margin(cell, 8, v_pad, 8, v_pad)
		padded.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		padded.size_flags_stretch_ratio = ratio
		facts.add_child(padded)
	return strip


func _event_chip(deal: Dictionary) -> Control:
	var names := PackedStringArray()
	var tint := StreetStyle.GOLD
	for id: String in deal.events:
		var e: EventDef = phone.calendar.event(id)
		if e:
			names.append(e.title.to_upper())
			tint = e.color
	var chip := PanelContainer.new()
	chip.name = "EventChip"
	chip.add_theme_stylebox_override("panel", StreetStyle.box(Color(tint, 0.18), 4, Color(tint, 0.7), 1))
	var effects := PackedStringArray()
	if int(deal.reward.get("cash", 0)) > int(deal.usual.cash):
		effects.append("better price")
	if int(deal.seconds) < int(deal.usual.seconds):
		effects.append("shorter wait")
	var caption := " + ".join(names)
	if not effects.is_empty():
		caption += "  ·  " + ", ".join(effects)
	var line := StreetStyle.wrap(StreetStyle.label(caption, 12, tint), text_width(52))
	chip.add_child(StreetStyle.margin(line, 8, 5, 8, 5))
	chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return chip


func _running(deal: Dictionary, now: int) -> void:
	var uid: String = deal.uid
	var panel := PanelContainer.new()
	panel.name = "RunningJobStatus"
	panel.custom_minimum_size.y = 40
	panel.add_theme_stylebox_override("panel", StreetStyle.box(StreetStyle.WIDGET, 4))
	var content := StreetStyle.column(5)
	panel.add_child(StreetStyle.margin(content, 10, 8, 10, 8))
	var header := StreetStyle.row(8)
	var title := StreetStyle.kicker("In progress", StreetStyle.MUTED)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var clock := StreetStyle.kicker("Ready in " + Ledger.duration(maxi(0, int(deal.due) - now)), StreetStyle.GOLD)
	header.add_child(clock)
	content.add_child(header)
	var bar := Painted.new(func(ci: Control) -> void:
		var d := _contract(uid)
		var share := 1.0 if d.is_empty() else clampf(float(phone.now() - int(d.started)) / maxf(1.0, float(d.seconds)), 0.0, 1.0)
		ci.draw_rect(Rect2(0, 0, ci.size.x, ci.size.y), Color(StreetStyle.PAPER, 0.1))
		ci.draw_rect(Rect2(0, 0, floorf(ci.size.x * share), ci.size.y), StreetStyle.GOLD), Vector2(0, 4))
	content.add_child(bar)
	action_box.add_child(panel)
	_progress[uid] = bar
	clock_labels[uid] = clock


## The button in reach at the bottom of the sheet.
func _actions(row: Dictionary, now: int, offer: Dictionary = {}) -> void:
	var job: Job = row.job
	var status: int = row.status
	var property := job is AcquireJob and (job as AcquireJob).asset.kind != AssetDef.Kind.VEHICLE
	match status:
		JobBoard.Status.READY:
			var deal: Dictionary = row.contract
			_primary("Collect", StreetStyle.MINT,
				func() -> void: _collect(str(deal.uid)))
			action_button.custom_minimum_size.x = COLLECT_WIDTH
			action_button.autowrap_mode = TextServer.AUTOWRAP_OFF
		JobBoard.Status.AVAILABLE:
			if property:
				_primary("View listing", StreetStyle.GOLD, func() -> void: phone.follow("estate:" + job.id))
			else:
				_primary(job.action(), StreetStyle.CORAL, func() -> void: _start(job.id, offer))
		JobBoard.Status.RUNNING:
			_running(row.contract, now)
		JobBoard.Status.BLOCKED, JobBoard.Status.LOCKED:
			var route := _route(job, str(row.reason))
			if not route.is_empty():
				route_button = _button(route.label, StreetStyle.SURFACE, StreetStyle.PAPER)
				route_button.name = "Route"
				var link: String = route.link
				var why := str(row.reason)
				route_button.pressed.connect(func() -> void: _follow_route(job, why, link))
			else:
				var b := _button(_why(str(row.reason)), StreetStyle.SURFACE, StreetStyle.MUTED)
				b.disabled = true


func _primary(caption: String, fill: Color, handler: Callable) -> void:
	action_button = _button(caption, fill, StreetStyle.INK)
	action_button.name = "JobAction"
	action_button.custom_minimum_size.y = 46
	action_button.pressed.connect(handler)


func _button(caption: String, fill: Color, fg: Color) -> Button:
	var b := StreetStyle.button(caption, fill, fg, 16)
	if caption.length() > 24:
		StreetStyle.set_type(b, StreetStyle.BODY_MEDIUM, 14)
	action_box.add_child(b)
	return b


func _compact(row: Dictionary) -> void:
	var job: Job = row.job
	var status: int = row.status
	var b := Button.new()
	b.custom_minimum_size.y = 44
	b.name = "Row_" + job.id
	StreetStyle.style_row(b, StreetStyle.WIDGET)
	var line := StreetStyle.row(8)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	StreetStyle.button_content(b, line, 10, 0, 10, 4)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	var tone := _tone(status)
	line.add_child(StreetStyle.kicker(KINDS.get(job.kind(), job.kind()), tone, 11))
	var name_label := StreetStyle.label(job.title, 16, StreetStyle.MUTED if status == JobBoard.Status.LOCKED else StreetStyle.PAPER)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.add_child(name_label)
	var state_text: String = {JobBoard.Status.READY: "Ready", JobBoard.Status.RUNNING: "Running",
		JobBoard.Status.AVAILABLE: "Open"}.get(status, _short(str(row.get("reason", ""))))
	line.add_child(StreetStyle.label(state_text, 11, tone if status != JobBoard.Status.LOCKED else StreetStyle.MUTED))
	b.accessibility_name = "%s, %s" % [job.title, state_text]
	b.pressed.connect(func() -> void: _focus_row(row))
	sheet_content.add_child(b)


func _focus_row(row: Dictionary) -> void:
	focus_job = row.job.id
	_focus_uid = str(row.get("contract", {}).get("uid", ""))
	notice = ""
	_next_stop = {}
	refresh(phone.now())


func _tone(status: int) -> Color:
	match status:
		JobBoard.Status.READY:
			return StreetStyle.MINT
		JobBoard.Status.AVAILABLE:
			return StreetStyle.CORAL
		JobBoard.Status.RUNNING:
			return StreetStyle.GOLD
	return StreetStyle.MUTED


func _heading(kicker: String, heading: String, copy: String, width: float) -> void:
	sheet_content.add_child(StreetStyle.kicker(kicker, StreetStyle.CORAL, 13))
	sheet_content.add_child(StreetStyle.wrap(StreetStyle.label(heading, 16, StreetStyle.PAPER, StreetStyle.PIXEL), width))
	sheet_content.add_child(StreetStyle.wrap(StreetStyle.label(copy, 14, StreetStyle.MUTED), width))


## Folds the sheet down to its button, or opens it again.
func fold(down: bool) -> void:
	if down == (not sheet_scroll.visible):
		return
	collapsed = down and _ticket_uid.is_empty()
	_expanded_ticket_uid = "" if down else _ticket_uid
	phone.buzz(6)
	_fit_sheet()
	if not selected.is_empty():
		board.focus(selected)


## Keeps the sheet to the bottom part of the map, scrolling what doesn't fit
## while the action stays in reach, and tells the map how much it covers.
func _fit_sheet() -> void:
	if not is_instance_valid(sheet) or _stage.size.y <= 0.0:
		return
	var limit := _stage.size.y * (CHOICE_SHARE if _choice_open else SHEET_SHARE) - SHEET_BOTTOM
	var wanted := sheet_content.get_combined_minimum_size().y
	var ticket := not _ticket_uid.is_empty() and _ticket_uid != _expanded_ticket_uid
	var details := _jobs_open or (not collapsed and not ticket)
	_ticket_panel.visible = ticket
	action_box.size_flags_horizontal = Control.SIZE_SHRINK_END if ticket else Control.SIZE_EXPAND_FILL
	action_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER if ticket else Control.SIZE_FILL
	_handle.visible = not ticket and not _jobs_open
	action_box.get_parent().visible = not _jobs_open
	var skin := _ticket_skin if ticket else _drawer_skin
	if sheet.get_theme_stylebox("panel") != skin:
		sheet.add_theme_stylebox_override("panel", skin)
	sheet_scroll.visible = details
	sheet_scroll.custom_minimum_size.y = 0.0
	# Everything but the scrolling part: handle, button, margins and gaps.
	var fixed := sheet.get_combined_minimum_size().y + (6.0 if details else 0.0)
	var quote := sheet_content.get_node_or_null("JobQuote")
	if details and quote and _ticket_uid.is_empty() and not _offer_details and not _choice_open:
		# Keep the whole quote in view on short phones. The rest of the offer
		# and other jobs can scroll below it.
		var core_height := fixed
		for i in quote.get_index() + 1:
			var part: Control = sheet_content.get_child(i)
			core_height += part.get_combined_minimum_size().y
			if i > 0:
				core_height += sheet_content.get_theme_constant("separation")
		limit = minf(limit, maxf(_stage.size.y * OFFER_SHARE - SHEET_BOTTOM, core_height))
	sheet_scroll.custom_minimum_size.y = clampf(wanted, 40.0, maxf(40.0, limit - fixed)) if details else 0.0
	_size_sheet()


## A hidden app can receive its final font and control sizes after it opens.
func _size_sheet() -> void:
	if _stage.size.x <= SHEET_INSET * 2.0 or _stage.size.y <= 0.0:
		return
	sheet.size = Vector2(_stage.size.x - SHEET_INSET * 2.0, 0.0)
	var covered := sheet.size.y + SHEET_BOTTOM
	sheet.position = Vector2(SHEET_INSET, _stage.size.y - covered)
	board.inset_bottom = covered


# --------------------------------------------------------------- unblocking

## "Needs 1 baggie" -> "Needs 1 baggie to sell".
func _why(reason: String) -> String:
	return reason


func _short(reason: String) -> String:
	return reason.split(" · ")[0]


## A way to sort out what blocks a job: {label, link}, or {} if none.
func _route(job: Job, reason: String) -> Dictionary:
	var state: GameState = phone.state
	var catalog: Dictionary = phone.catalog
	var city: CityData = board.city
	if reason == "Own this den first" or reason == "Needs a free garage bay" or reason == "Needs a garage":
		var production := job as ProcessJob
		for other: AcquireJob in phone.apps["estate"].listings():
			var matches := other.place == job.place if reason == "Own this den first" else other.asset.kind == AssetDef.Kind.GARAGE
			if reason == "Own this den first" and production and production.den_asset:
				matches = other.asset.id == production.den_asset.id
			if matches and other.lock(state).is_empty():
				return {"label": "View listing in Real Estate", "link": "estate:" + other.id}
		return {}
	var vehicle := job.vehicle
	if not vehicle.is_empty() and reason == "Needs a %s" % vehicle:
		for other: Job in catalog.values():
			if other is AcquireJob and (other as AcquireJob).asset.vehicle_type == vehicle:
				return {"label": "Find a %s at %s" % [vehicle, city.place(other.place).title],
					"link": "maps:%s:%s" % [other.place, other.id]}
		return {}
	if not vehicle.is_empty() and reason == "Your %s is out on a job" % vehicle:
		for deal in state.contracts:
			var active: Job = catalog.get(deal.job)
			if active and active.vehicle == vehicle and not str(deal.vehicle).is_empty():
				return {"label": "Go to your %s" % vehicle, "link": phone.contract_link(deal)}
		return {}
	if reason.begins_with("No room"):
		return {"label": "Make room in Stash", "link": "stash"}
	if reason == Job.LOCATION_BUSY:
		for deal in state.contracts:
			if ActionContract.site(deal) == job.work_site(state):
				return {"label": "View active job", "link": phone.contract_link(deal)}
		return {}
	if reason.begins_with("Needs $"):
		for other: Job in catalog.values():
			if other is ContactJob and not other.once and int(other.reward(state).get("cash", 0)) > 0 \
					and other.lock(state).is_empty() and other.blocked_reason(state).is_empty():
				return {"label": "Earn cash at %s" % city.place(other.place).title,
					"link": "maps:%s:%s" % [other.place, other.id]}
		for other: Job in catalog.values():
			if other is SaleJob and other.place != job.place and other.lock(state).is_empty() \
					and other.blocked_reason(state).is_empty():
				return {"label": "Raise cash: sell at %s" % city.place(other.place).title, "link": "maps:" + other.place}
		return {}
	if reason.begins_with("Needs "):
		var items: Dictionary = job.cost(state).get("items", {})
		var production_route := {}
		for item: String in items:
			var shortage := int(items[item]) - state.count(item)
			if shortage <= 0:
				continue
			var incoming := _incoming_stock(item, shortage)
			if not incoming.is_empty():
				var where := _display_place(str(incoming.place)).title
				var text := "Ready at %s" if int(incoming.due) <= phone.now() else "View stock at %s"
				return {"label": text % where, "link": phone.contract_link(incoming)}
			var supplier := _stock_source(job, item)
			if supplier:
				return {"label": "Get %s at %s" % [Ledger.item_name(item, 2), city.place(supplier.place).title],
					"link": "maps:%s:%s" % [supplier.place, supplier.id]}
			if production_route.is_empty():
				production_route = _production_route(item)
		return production_route
	return {}


## Open the first stock due when accepted jobs cover the remaining quantity.
func _incoming_stock(item: String, shortage: int) -> Dictionary:
	var next := {}
	var quantity := 0
	for deal: Dictionary in phone.state.contracts:
		var items: Dictionary = ActionContract.payout(deal).get("items", {})
		var amount := int(items.get(item, 0))
		if amount <= 0:
			continue
		quantity += amount
		if next.is_empty() or int(deal.due) < int(next.due):
			next = deal
	return next if quantity >= shortage else {}


## Preview a suitable station or den when no supplier can already provide the product.
func _production_route(item: String) -> Dictionary:
	var state: GameState = phone.state
	var production: ProductionCatalog = phone.runner.production
	var stations := production.stations_for_product(item, state)
	if stations.is_empty():
		return {}
	for deal in state.contracts:
		var configuration: Dictionary = deal.reward.get("den_configuration", {})
		if not configuration.is_empty() and str(configuration.station) in stations and board.city.place(deal.place):
			return {"label": "View station installation", "link": phone.contract_link(deal)}
	var best: DenConfigurationJob
	var best_priority := -1
	for asset in state.assets:
		if int(asset.kind) != AssetDef.Kind.DEN or not board.city.place(asset.place):
			continue
		# Prefer an idle den, then a bench with no existing station to replace.
		var priority := 2 if state.active_at(asset.place) == 0 else 0
		if str(asset.get("station", "")).is_empty():
			priority += 1
		if priority <= best_priority:
			continue
		for offer in production.offers_at(asset.place, state):
			var setup := offer as DenConfigurationJob
			if setup and setup.batches == 1 and setup.station in stations:
				best = setup
				best_priority = priority
				break
	if best:
		return {"label": "View " + best.station_title.to_lower(), "link": "maps:%s:%s" % [best.place, best.id]}
	for deal in state.contracts:
		var purchase: Dictionary = deal.get("purchase", {})
		if int(purchase.get("kind", -1)) == AssetDef.Kind.DEN and phone.catalog.has(deal.job):
			return {"label": "View den closing", "link": "estate:" + str(deal.job)}
	for listing: AcquireJob in phone.apps["estate"].listings():
		if listing.asset.kind == AssetDef.Kind.DEN and board.city.place(listing.place) and listing.lock(state).is_empty():
			return {"label": "Find a den", "link": "estate:" + listing.id}
	return {}


func _stock_source(for_job: Job, item: String) -> Job:
	var state: GameState = phone.state
	var suppliers: Array[Job] = []
	for listed: Job in phone.catalog.values():
		suppliers.append(listed.current(state))
	var market: TradeMarket = phone.runner.market
	var now: int = phone.now()
	for place: String in market.locations:
		var pickup := market.offer_at(place, state, now) as PickupJob
		if pickup:
			suppliers.append(pickup)
	for asset in state.assets:
		if int(asset.kind) == AssetDef.Kind.DEN:
			suppliers.append_array(phone.runner.production.offers_at(asset.place, state))
	var fallback: Job
	for supplier in suppliers:
		if supplier.id == for_job.id or supplier.once or not board.city.place(supplier.place):
			continue
		if not supplier.lock(state).is_empty() or int(supplier.reward(state).get("items", {}).get(item, 0)) <= 0:
			continue
		if supplier.blocked_reason(state).is_empty():
			return supplier
		if fallback == null:
			fallback = supplier
	return fallback


func _follow_route(job: Job, reason: String, link: String) -> void:
	# A pickup can rotate while the buyer's drawer is still open.
	if _route(job, reason).get("link", "") != link:
		refresh(phone.now())
		return
	_follow(link)


# ------------------------------------------------------------------ playing

func _start(id: String, offer: Dictionary) -> void:
	# A second tap that lands before the sheet rebuilds starts nothing more.
	var tapped := Time.get_ticks_msec()
	if _last_start.get("job", "") == id and tapped - int(_last_start.get("at", 0)) < 800:
		return
	if is_instance_valid(action_button):
		action_button.disabled = true
	var level_before: int = phone.state.level()
	var lead_before: Dictionary = phone.guide_lead()
	notice = ""
	var why: String = phone.start_job(id, offer)
	if not why.is_empty():
		_last_start = {}
		notice = why
		refresh(phone.now())
		return
	_last_start = {"job": id, "at": tapped}
	focus_job = id
	var deals: Array[Dictionary] = phone.state.contracts
	_focus_uid = str(deals[-1].uid) if not deals.is_empty() and deals[-1].job == id else ""
	_offer_next(lead_before, id)
	refresh(phone.now())
	if phone.state.level() > level_before:
		notice = "Level %d! A perk point is waiting in Stash." % phone.state.level()


## Follows a link from the sheet. Back from a place it opens in Maps returns here.
func _follow(link: String) -> void:
	if not link.begins_with("maps:") or selected.is_empty():
		phone.follow(link)
		return
	var trail: Array[Dictionary] = _trail.duplicate()
	trail.append({"place": selected, "job": focus_job, "uid": _focus_uid})
	if trail.size() > 8:
		trail.pop_front()
	phone.follow(link)
	_trail = trail


func _collect(uid: String) -> void:
	var job_id := str(_contract(uid).get("job", ""))
	var lead_before: Dictionary = phone.guide_lead()
	var outcome: Dictionary = phone.collect(uid)
	if not outcome.is_empty():
		notice = "Collected  ·  " + phone.state.receipt
		_offer_next(lead_before, job_id)
	refresh(phone.now())


## When the player's action finishes the step Lio pointed at, the sheet offers
## her next stop. Nothing moves until they take it; a next step at this same
## place just comes to the front.
func _offer_next(before: Dictionary, job_id: String) -> void:
	_next_stop = {}
	if before.is_empty() or str(before.get("job", "")) != job_id:
		return
	var after: Dictionary = phone.guide_lead()
	if after.is_empty() or (after.id == before.id and after.job == before.job):
		return
	if after.place == selected and str(after.link).begins_with("maps:"):
		focus_job = str(after.job)
		return
	_next_stop = after


func _take_next(link: String) -> void:
	_next_stop = {}
	_follow(link)
