extends PhoneApp
## Maps couples the city pins to a single offer. The bottom panel uses
## separate pages for the quote, a place's actions and the active jobs.

const Board = preload("res://game/map_board.gd")
const DRAWER := Color("#21182f")
const TRIM := Color("#aa82d6")
const QUIET_TRIM := Color("#695285")
const ROWS_PER_PAGE := 4
const SHEET_INSET := 6.0
const SHEET_BOTTOM := 6.0
const SHEET_PADDING := 10
const COLLECT_WIDTH := 112

var board: Control
var selected := ""
## The job shown in full on the sheet. Actions lists the other jobs here.
var focus_job := ""
var _focus_uid := ""
var _offer_window_end := -1
var _sheet_revision := -1
var _market_clock: Label
var _market_clock_prefix := ""
## A receipt shown at the top of the sheet right after a collection.
var notice := ""
var sheet: PanelContainer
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
var _heading_row: HBoxContainer
var _panel_title: Label
var _handle: Button
var _details_glyph: Painted
var actions_button: Button
var _actions_label: Label
var _menu_open := false
var _page := 0
var _drawer_skin: StyleBoxTexture
var _ticket_skin: StyleBoxTexture
var _ticket_panel: PanelContainer
var _ticket_summary: Button
var _ticket_title: HBoxContainer
var _ticket_uid := ""
var _expanded_ticket_uid := ""
var _offer_details := false
var _compact_quote := false
var _place_status: Dictionary = {}
## Job id -> the option the player last tapped on its cards.
var _choices := {}
## Where a link from the sheet came from, so Back can return to it.
var _trail: Array[Dictionary] = []
var _last_start := {}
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
	board.place_pressed.connect(_select_marker)
	board.ground_pressed.connect(_dismiss_panel)
	sheet = PanelContainer.new()
	sheet.name = "JobSheet"
	_drawer_skin = StreetStyle.box(DRAWER, 8, QUIET_TRIM, 1)
	_ticket_skin = StreetStyle.box(DRAWER, 8, DRAWER.lerp(StreetStyle.MINT, 0.40), 1)
	sheet.add_theme_stylebox_override("panel", _drawer_skin)
	_stage.add_child(sheet)
	sheet.minimum_size_changed.connect(_size_sheet)
	var column := StreetStyle.column(6)
	sheet.add_child(StreetStyle.margin(column, SHEET_PADDING, 7, SHEET_PADDING, 8))
	_heading_row = StreetStyle.row(6)
	column.add_child(_heading_row)
	_panel_title = StreetStyle.kicker("", StreetStyle.MUTED)
	_panel_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_panel_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_panel_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_heading_row.add_child(_panel_title)
	_handle = StreetStyle.button("", StreetStyle.SURFACE, StreetStyle.PAPER)
	_handle.name = "SheetHandle"
	_handle.custom_minimum_size = Vector2(44, 44)
	_handle.pressed.connect(func() -> void: fold(sheet_content.visible and not _compact_quote))
	_heading_row.add_child(_handle)
	_details_glyph = Painted.new(func(ci: Control) -> void:
		var center := (ci.size * 0.5).floor()
		var direction := 1 if sheet_content.visible and not _compact_quote else -1
		for k in 5:
			ci.draw_rect(Rect2(center.x - 5 + k, center.y + direction * (k - 2), 11 - k * 2, 2), StreetStyle.PAPER))
	StreetStyle.button_content(_handle, _details_glyph, 0, 0, 0, 2)
	actions_button = StreetStyle.button("", StreetStyle.SURFACE, StreetStyle.PAPER)
	actions_button.name = "PlaceActions"
	actions_button.custom_minimum_size = Vector2(84, 44)
	actions_button.pressed.connect(_toggle_actions)
	_heading_row.add_child(actions_button)
	var glyph := Painted.new(func(ci: Control) -> void:
		var at := (ci.size * 0.5).floor() - Vector2(8, 8)
		for x in [0, 9]:
			for y in [0, 9]:
				ci.draw_rect(Rect2(at + Vector2(x, y), Vector2(7, 7)), StreetStyle.VIOLET)
				ci.draw_rect(Rect2(at + Vector2(x + 1, y + 1), Vector2(5, 2)), StreetStyle.PAPER), Vector2(16, 16))
	var menu := StreetStyle.row(5)
	menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu.alignment = BoxContainer.ALIGNMENT_CENTER
	glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	menu.add_child(glyph)
	_actions_label = StreetStyle.kicker("Actions", StreetStyle.PAPER)
	_actions_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	menu.add_child(_actions_label)
	StreetStyle.button_content(actions_button, menu, 8, 0, 8, 2)
	sheet_content = StreetStyle.column(6)
	sheet_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(sheet_content)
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
	var back := _floating_button("MapBack", Vector2(10, 10), func(ci: Control) -> void:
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
	board.guide_controls.append_array([back, locate, _jobs_button])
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
	_fit_sheet()
	# A deep link can arrive before the final quote height is available.
	if not board.is_visible_on_map(selected):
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


## Maps opens where the player left it. On first opening, resume an accepted
## job or start on the city so the tutorial pin can lead into the first job.
func opened(payload: Dictionary) -> void:
	_trail.clear()
	_jobs_open = false
	_menu_open = false
	_page = 0
	var place: String = payload.get("place", "")
	var job: String = payload.get("job", "")
	var deal := _contract(str(payload.get("uid", "")))
	if place.is_empty() and deal.is_empty() and selected.is_empty() and not _opened_once:
		var next: Dictionary = phone.next_step(phone.now())
		deal = _contract(str(next.get("uid", "")))
		if deal.is_empty() and phone.tutorial_lead().is_empty():
			place = str(next.place)
	if not deal.is_empty():
		place = str(deal.place)
		job = str(deal.job)
	if not place.is_empty() or not deal.is_empty():
		select(place, job, not _opened_once, str(deal.get("uid", "")))
	_opened_once = true


func reset() -> void:
	selected = ""
	focus_job = ""
	_focus_uid = ""
	_jobs_open = false
	_menu_open = false
	_page = 0
	notice = ""
	_opened_once = false
	collapsed = false
	_ticket_uid = ""
	_expanded_ticket_uid = ""
	_offer_details = false
	_choices.clear()
	_trail.clear()
	_last_start = {}


## Back returns to the offer a supplier or vehicle link was followed from,
## until the player picks a place by hand.
func handle_back() -> bool:
	if _menu_open:
		_toggle_actions()
		return true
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
		_page = int(last.get("page", 0))
		refresh(phone.now())
		return true
	_show_place(last.place, last.job, false, str(last.get("uid", "")))
	return true


## Selects a place: the map glides so its pin sits in the open part of the
## map, and the sheet shows its jobs.
func select(id: String, job := "", instant := false, uid := "") -> void:
	# Choosing a place by hand starts a new path for Back.
	_trail.clear()
	_show_place(id, job, instant, uid)


func _select_marker(id: String) -> void:
	var lead: Dictionary = phone.tutorial_lead()
	if id == lead.get("place", ""):
		select(id, str(lead.job), false, str(lead.get("uid", "")))
	else:
		select(id)


func _show_place(id: String, job := "", instant := false, uid := "") -> void:
	var mapped: bool = board.city.place(id) != null
	if not mapped and not phone.state.contracts.any(func(deal: Dictionary) -> bool: return deal.place == id):
		return
	selected = id
	focus_job = job
	_focus_uid = uid
	_jobs_open = false
	_menu_open = false
	_page = 0
	notice = ""
	collapsed = false
	_expanded_ticket_uid = ""
	_offer_details = false
	phone.buzz(8)
	if mapped:
		phone.saw_place(id)
	refresh(phone.now())
	if mapped:
		board.focus(id, instant)


func _dismiss_panel() -> void:
	if not sheet.visible or phone.store.locked:
		return
	selected = ""
	focus_job = ""
	_focus_uid = ""
	_jobs_open = false
	_menu_open = false
	_page = 0
	_trail.clear()
	notice = ""
	collapsed = false
	_offer_details = false
	_expanded_ticket_uid = ""
	refresh(phone.now())


func refresh(now: int) -> void:
	_offer_window_end = phone.runner.market.window_end(selected, now)
	_sheet_revision = phone.state.revision
	_update_jobs_button(now)
	_show_pins(now)
	_build_sheet(now)
	_fit_sheet()
	call_deferred("_fit_sheet")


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
	var guide: Dictionary = phone.tutorial_lead()
	board.guide_place = str(guide.get("place", ""))
	board.suggested = board.guide_place if not board.guide_place.is_empty() else phone.next_step(now).place
	board.view.has_car = state.owns_vehicle("car")
	board.show_state(_place_status, progress, selected, state.level(), related, boosted)


func _locate() -> void:
	if not board.guide_place.is_empty():
		_select_marker(board.guide_place)
		return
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
	_menu_open = false
	_page = 0
	if _jobs_open:
		_trail.clear()
	refresh(phone.now())


func _toggle_actions() -> void:
	_menu_open = not _menu_open
	_page = 0
	refresh(phone.now())


func _active_jobs(now: int) -> void:
	_panel_title.text = "ACTIVE JOBS"
	var deals := _active_deals()
	deals.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.due) < int(b.due))
	var bounds := _page_bounds(deals.size())
	for index in range(bounds.x, bounds.y):
		sheet_content.add_child(_active_job_row(deals[index], now))
	_pager(deals.size())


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
			var page := _page
			select(deal.place, deal.job, false, deal.uid)
			_trail.append({"jobs": true, "page": page}))
	return key


func _page_bounds(total: int) -> Vector2i:
	_page = clampi(_page, 0, maxi(0, ceili(float(total) / ROWS_PER_PAGE) - 1))
	var first := _page * ROWS_PER_PAGE
	return Vector2i(first, mini(total, first + ROWS_PER_PAGE))


func _pager(total: int) -> void:
	var pages := ceili(float(total) / ROWS_PER_PAGE)
	if pages <= 1:
		return
	var nav := StreetStyle.row(6)
	var previous := StreetStyle.button("‹", StreetStyle.SURFACE, StreetStyle.PAPER, 16)
	previous.name = "PreviousPage"
	previous.accessibility_name = "Previous page"
	previous.custom_minimum_size = Vector2(44, 44)
	previous.disabled = _page == 0
	previous.pressed.connect(func() -> void:
		_page -= 1
		refresh(phone.now()))
	nav.add_child(previous)
	var count := StreetStyle.kicker("%d / %d" % [_page + 1, pages], StreetStyle.MUTED)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nav.add_child(count)
	var following := StreetStyle.button("›", StreetStyle.SURFACE, StreetStyle.PAPER, 16)
	following.name = "NextPage"
	following.accessibility_name = "Next page"
	following.custom_minimum_size = Vector2(44, 44)
	following.disabled = _page + 1 >= pages
	following.pressed.connect(func() -> void:
		_page += 1
		refresh(phone.now()))
	nav.add_child(following)
	sheet_content.add_child(nav)


# ------------------------------------------------------------------ the sheet

func _build_sheet(now: int) -> void:
	StreetStyle.clear(sheet_content)
	StreetStyle.clear(action_box)
	StreetStyle.clear(_ticket_title)
	_market_clock = null
	_ticket_uid = ""
	_compact_quote = false
	clock_labels.clear()
	_progress.clear()
	action_button = null
	route_button = null
	actions_button.hide()
	sheet.visible = phone.store.locked or _jobs_open or not selected.is_empty() or not _contract(_focus_uid).is_empty()
	if not sheet.visible:
		return
	var width := maxf(_stage.size.x - SHEET_INSET * 2.0 - SHEET_PADDING * 2.0, 200.0)
	if phone.store.locked:
		_panel_title.text = "SAVE"
		_heading("Progress unavailable", phone.store.error, width)
		return
	if _jobs_open:
		_active_jobs(now)
		return
	var mapped: bool = board.city.place(selected) != null
	var place := _display_place(selected)
	_panel_title.text = place.title.to_upper()
	var rows := JobBoard.at(selected, phone.state, phone.catalog, now, phone.runner.market)
	if not mapped:
		rows = rows.filter(func(row: Dictionary) -> bool: return row.has("contract"))
	if rows.is_empty():
		_menu_open = false
		_show_notice(width)
		var visit: Dictionary = phone.runner.market.visit(selected, phone.state) if mapped else {}
		if visit.is_empty():
			_heading("No current offers", "", width)
		else:
			sheet_content.add_child(StreetStyle.wrap(StreetStyle.label(visit.greeting, 14, StreetStyle.MUTED), width))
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
	rows.remove_at(lead)
	if _shows_choice(row):
		_choice(row, rows, width)
		_show_store_error(width)
		return
	var job: Job = row.job
	if _show_place_actions(rows, job, str(row.get("reason", ""))):
		return
	_show_notice(width)
	var status := int(row.status)
	if status == JobBoard.Status.READY:
		_build_ticket(row, place, width)
	var deal: Dictionary = row.get("contract", {})
	if deal.is_empty() and status != JobBoard.Status.LOCKED:
		deal = job.quote(phone.state)
	if deal.has("market_window") and not deal.has("uid"):
		_show_market_clock("Offer ends in ", now)
	var summary := _offer_summary(job, deal, width) if status == JobBoard.Status.AVAILABLE and not _offer_details else null
	if summary:
		summary.name = "JobQuote"
		_compact_quote = true
		sheet_content.add_child(summary)
	else:
		_lead(row, deal, width)
	_actions(row, now, deal)
	_show_store_error(width)


func _show_notice(width: float) -> void:
	if not notice.is_empty():
		var ink := StreetStyle.MINT if notice.begins_with("Collected") else StreetStyle.GOLD
		sheet_content.add_child(StreetStyle.wrap(StreetStyle.label(notice, 12, ink), width))


func _show_store_error(width: float) -> void:
	if not phone.store.error.is_empty() and not _menu_open:
		sheet_content.add_child(StreetStyle.wrap(StreetStyle.label(phone.store.error, 12, StreetStyle.GOLD), width))


func _show_market_clock(prefix: String, now: int) -> void:
	_market_clock_prefix = prefix
	_market_clock = StreetStyle.kicker(prefix + Ledger.duration(maxi(0, _offer_window_end - now)), StreetStyle.GOLD)
	_market_clock.name = "MarketClock"
	sheet_content.add_child(_market_clock)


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

## Keep both options available for comparison when the player needs a vehicle.
func _shows_choice(row: Dictionary) -> bool:
	var job: Job = row.job
	if not job.choosable():
		return false
	var status := int(row.status)
	return status in [JobBoard.Status.AVAILABLE, JobBoard.Status.BLOCKED] \
		or (status == JobBoard.Status.LOCKED and not job.vehicle.is_empty() and row.reason == "Needs a " + job.vehicle)


## The option shown in the quote: the player's last tap, else the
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


## An option has one complete quote. Switch options in the same place's menu.
func _choice(row: Dictionary, others: Array[Dictionary], width: float) -> void:
	var base: Job = row.job
	var state: GameState = phone.state
	var option := base.find_option(_picked(base))
	var job := base.variant(option.id)
	var terms := job.quote(state)
	var why := str(row.reason) if int(row.status) == JobBoard.Status.LOCKED else job.blocked_reason(state)
	if _show_place_actions(others, job, why, base):
		return
	_show_notice(width)
	var quote := StreetStyle.column(4)
	quote.name = "JobQuote"
	quote.set_meta("option", option.id)
	_compact_quote = not _offer_details
	quote.add_child(StreetStyle.kicker(base.title, StreetStyle.VIOLET))
	quote.add_child(StreetStyle.wrap(StreetStyle.label(option.label, 16, StreetStyle.PAPER, StreetStyle.PIXEL), width))
	quote.add_child(_facts(terms, width))
	if _offer_details:
		var held := PackedStringArray()
		for item: String in terms.cost.get("items", {}):
			held.append(Ledger.label(item, state.count(item)))
		if not held.is_empty():
			quote.add_child(StreetStyle.wrap(StreetStyle.label("You have " + ", ".join(held), 12, StreetStyle.MUTED), width))
		var follower := _follower(base)
		if follower and follower.find_option(option.id):
			var next := follower.variant(option.id).quote(state)
			var refill := "Refill: %s for %s" % [Ledger.describe(next.cost, "", ", "), Ledger.describe(next.reward, "")]
			quote.add_child(StreetStyle.wrap(StreetStyle.label(refill, 12, StreetStyle.MUTED), width))
	if not why.is_empty():
		var missing := StreetStyle.wrap(StreetStyle.label(_why(why), 13, StreetStyle.CORAL), width)
		missing.name = "Missing"
		quote.add_child(missing)
	sheet_content.add_child(quote)
	if terms.has("events"):
		sheet_content.add_child(_event_chip(terms, width))
	if _offer_details:
		_add_job_brief(job, width)
	if why.is_empty():
		var verb := base.verb if not base.verb.is_empty() else base.action()
		_primary("%s · %s" % [verb, option.label], StreetStyle.CORAL,
			func() -> void: _start(base.id, terms))


## The menu lists work at this place, and one help action if this offer is blocked.
func _show_place_actions(rows: Array[Dictionary], job: Job, reason: String, choice: Job = null) -> bool:
	var route := _route(job, reason) if not reason.is_empty() else {}
	actions_button.visible = not rows.is_empty() or not route.is_empty() or choice != null
	if not actions_button.visible:
		_menu_open = false
	if not _menu_open:
		return false
	_panel_title.text = "ACTIONS"
	var entries: Array[Dictionary] = []
	if not route.is_empty():
		var link: String = route.link
		entries.append({"name": "Route", "title": route.label, "icon": "map",
			"select": func() -> void: _follow_route(job, reason, link)})
	if choice:
		var state: GameState = phone.state
		var picked := _picked(choice)
		for option in choice.options:
			var variant := choice.variant(option.id)
			var terms := variant.quote(state)
			var blocked := variant.blocked_reason(state)
			var detail := "Selected" if option.id == picked else (Ledger.describe(terms.reward, "") if blocked.is_empty() else _short(blocked))
			entries.append({"name": "Option_" + option.id, "title": option.label, "icon": _job_icon(variant),
				"detail": detail, "select": func() -> void:
					_choices[choice.id] = option.id
					_menu_open = false
					_page = 0
					phone.buzz(6)
					refresh(phone.now())})
	var arranged := rows.duplicate()
	# Keep the shop's stock and its upgrade at the front of its menu.
	for row in rows:
		var listed: Job = row.job
		if listed is RouteUpgradeJob or not listed.market_window.is_empty():
			arranged.erase(row)
			arranged.push_front(row)
	for row in arranged:
		var other: Job = row.job
		var status: int = row.status
		var detail: String = {JobBoard.Status.READY: "Ready", JobBoard.Status.RUNNING: "Running",
			JobBoard.Status.AVAILABLE: "Available"}.get(status, _short(str(row.get("reason", ""))))
		entries.append({"name": "Row_" + other.id, "title": other.title, "icon": _job_icon(other),
			"detail": detail, "tone": _tone(status), "select": func() -> void: _focus_row(row)})
	var bounds := _page_bounds(entries.size())
	for index in range(bounds.x, bounds.y):
		var entry := entries[index]
		if entry.name == "Route":
			route_button = StreetStyle.button(entry.title, StreetStyle.SURFACE, StreetStyle.PAPER, 15)
			route_button.name = "Route"
			route_button.custom_minimum_size.y = 58
			route_button.icon = StreetStyle.ICONS.map
			route_button.expand_icon = true
			route_button.add_theme_constant_override("icon_max_width", 24)
			route_button.add_theme_constant_override("h_separation", 8)
			route_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			route_button.pressed.connect(entry.select)
			sheet_content.add_child(route_button)
		else:
			sheet_content.add_child(_menu_row(entry))
	_pager(entries.size())
	return true


func _menu_row(entry: Dictionary) -> Button:
	var key := Button.new()
	key.name = entry.name
	key.custom_minimum_size.y = 58
	key.accessibility_name = "%s, %s" % [entry.title, entry.detail]
	StreetStyle.style_button(key, StreetStyle.WIDGET, QUIET_TRIM)
	var row := StreetStyle.row(8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var tint: Color = entry.get("tone", StreetStyle.VIOLET)
	row.add_child(StreetStyle.icon(entry.icon, 24, tint))
	var words := StreetStyle.column(1)
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title := StreetStyle.label(entry.title, 16, StreetStyle.PAPER, StreetStyle.PIXEL)
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.max_lines_visible = 2
	words.add_child(title)
	var state := StreetStyle.kicker(entry.detail, tint)
	state.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	words.add_child(state)
	row.add_child(words)
	row.add_child(StreetStyle.kicker(">", StreetStyle.MUTED))
	StreetStyle.button_content(key, row, 8, 3, 8, 4)
	key.pressed.connect(entry.select)
	return key


func _job_icon(job: Job) -> String:
	match job.kind():
		"PICKUP": return "pickup"
		"SALE": return "sale"
		"DROP": return "drop"
		"SETUP": return "gear"
		"DEN": return "den"
		"BUY": return "house"
		"ROUTE": return "map"
		"WORK": return "banknote"
	return "chat"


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


func _lead(row: Dictionary, deal: Dictionary, width: float) -> void:
	var job: Job = row.job
	var status: int = row.status
	var state: GameState = phone.state
	var title := StreetStyle.label(job.title, 16, StreetStyle.MUTED if status == JobBoard.Status.LOCKED else StreetStyle.PAPER, StreetStyle.PIXEL)
	sheet_content.add_child(StreetStyle.wrap(title, width))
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
		_add_job_brief(job, width)
		return
	var quote := _facts(deal, width)
	quote.name = "JobQuote"
	sheet_content.add_child(quote)
	if deal.has("events"):
		sheet_content.add_child(_event_chip(deal, width))
	if status == JobBoard.Status.BLOCKED:
		var reason := StreetStyle.wrap(StreetStyle.label(_why(str(row.reason)), 13, StreetStyle.CORAL), width)
		reason.name = "Missing"
		sheet_content.add_child(reason)
	_add_job_brief(job, width)


func _add_job_brief(job: Job, width: float) -> void:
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
	terms_width += (terms.get_child_count() - 1) * TERM_GAP
	var art_room := width - PAD * 2 - GAP * 2 - caret.custom_minimum_size.x - terms_width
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
	key.pressed.connect(func() -> void: fold(false))
	return key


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
	var vehicle := str(deal.get("vehicle_type", ""))
	if not vehicle.is_empty():
		takes += " by " + vehicle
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
		["TIME", vehicle if StreetStyle.ICONS.has(vehicle) else "clock", takes, takes_note, StreetStyle.GOLD, StreetStyle.PAPER, {}, 1.0],
	]
	var action := int(deal.action)
	var stacked: bool = action == ActionContract.Kind.DEN_CONFIGURATION \
		or (mixed and (action == ActionContract.Kind.PRODUCTION or phone.settings.large_text))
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


func _event_chip(deal: Dictionary, width: float) -> Control:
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
	var line := StreetStyle.wrap(StreetStyle.label(caption, 12, tint), width - 16.0)
	chip.add_child(StreetStyle.margin(line, 8, 5, 8, 5))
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


func _focus_row(row: Dictionary) -> void:
	focus_job = row.job.id
	_focus_uid = str(row.get("contract", {}).get("uid", ""))
	_menu_open = false
	_page = 0
	_offer_details = false
	_expanded_ticket_uid = ""
	collapsed = false
	notice = ""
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


func _heading(heading: String, copy: String, width: float) -> void:
	sheet_content.add_child(StreetStyle.wrap(StreetStyle.label(heading, 16, StreetStyle.PAPER, StreetStyle.PIXEL), width))
	if not copy.is_empty():
		sheet_content.add_child(StreetStyle.wrap(StreetStyle.label(copy, 14, StreetStyle.MUTED), width))


## Fold back to the base offer or show its complete details.
func fold(down: bool) -> void:
	collapsed = down and _ticket_uid.is_empty() and not _offer_details
	_expanded_ticket_uid = "" if down else _ticket_uid
	_offer_details = not down
	_menu_open = false
	_page = 0
	phone.buzz(6)
	refresh(phone.now())
	if not down and not selected.is_empty():
		board.focus(selected)
		_fit_when_laid_out()


func _fit_sheet() -> void:
	if not is_instance_valid(sheet) or _stage.size.y <= 0.0:
		return
	if not sheet.visible:
		board.inset_bottom = 0.0
		return
	var browsing := _jobs_open or _menu_open
	var ticket := not browsing and not _ticket_uid.is_empty() and _ticket_uid != _expanded_ticket_uid
	_ticket_panel.visible = ticket
	action_box.size_flags_horizontal = Control.SIZE_SHRINK_END if ticket else Control.SIZE_EXPAND_FILL
	action_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER if ticket else Control.SIZE_FILL
	_heading_row.visible = not ticket
	_handle.visible = not browsing and not phone.store.locked
	_handle.accessibility_name = "Fold details" if not collapsed and not _compact_quote else "Expand details"
	actions_button.accessibility_name = "Back to offer" if _menu_open else "Place actions"
	actions_button.tooltip_text = actions_button.accessibility_name
	_actions_label.text = "OFFER" if _menu_open else "ACTIONS"
	action_box.get_parent().visible = not browsing and (ticket or action_box.get_child_count() > 0)
	var skin := _ticket_skin if ticket else _drawer_skin
	if sheet.get_theme_stylebox("panel") != skin:
		sheet.add_theme_stylebox_override("panel", skin)
	sheet_content.visible = browsing or (not collapsed and not ticket)
	_details_glyph.queue_redraw()
	_size_sheet()


## Allocate the content's height rather than hiding part of it in a scroll view.
func _size_sheet() -> void:
	if _stage.size.x <= SHEET_INSET * 2.0 or _stage.size.y <= 0.0:
		return
	if not sheet.visible:
		board.inset_bottom = 0.0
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
	_menu_open = false
	_page = 0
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
	var on_guide: bool = phone.tutorial_lead().get("job", "") == id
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
	if _focus_uid.is_empty() and on_guide:
		var guide: Dictionary = phone.tutorial_lead()
		if guide.get("place", "") == selected:
			focus_job = str(guide.job)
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
	var outcome: Dictionary = phone.collect(uid)
	if not outcome.is_empty():
		notice = "Collected  ·  " + phone.state.receipt
	refresh(phone.now())
