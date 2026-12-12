extends PhoneApp
## Maps: the city with its pins, and a sheet for the selected place. The
## sheet leads with one job in a fixed order (what you pay, what you get,
## how long it takes), keeps its action in reach at the bottom and scrolls
## anything longer. A job that can't start says why and offers a way to
## sort it out, without ever starting anything itself. A den or garage you
## don't own opens its listing in Real Estate.

const Board = preload("res://game/map_board.gd")
const TUTORIAL := ["tut_meet", "tut_pickup", "tut_sale"]
const KINDS := {"MEETING": "MEET", "PICKUP": "PICKUP", "SALE": "SALE", "DROP": "DROP", "STEAL": "STEAL",
	"ATTACK": "STREET", "DEN": "DEN", "BUY": "BUY"}
## The sheet never covers more than this share of the map.
const SHEET_SHARE := 0.5

var board: Control
var selected := ""
## The job shown in full on the sheet; others at the place are listed below it.
var focus_job := ""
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
var _running_button: Button
## Folded down to its title and button, to give the map more room.
var collapsed := false
var _stage := Control.new()
var _opened_once := false


func wants_header() -> bool:
	return false


func build() -> void:
	_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stage.clip_contents = true
	body.add_child(_stage)
	board = Board.new()
	_stage.add_child(board)
	board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	board.place_pressed.connect(func(id: String) -> void: select(id))
	sheet = PanelContainer.new()
	sheet.name = "JobSheet"
	var look := StreetStyle.box(StreetStyle.PANEL, 8, StreetStyle.LINE, 1, 0, Color.TRANSPARENT, 3)
	sheet.add_theme_stylebox_override("panel", look)
	_stage.add_child(sheet)
	sheet.anchor_left = 0.0
	sheet.anchor_right = 1.0
	sheet.anchor_top = 1.0
	sheet.anchor_bottom = 1.0
	sheet.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var column := StreetStyle.column(8)
	sheet.add_child(StreetStyle.margin(column, 14, 2, 14, 12))
	var handle := Button.new()
	handle.name = "SheetHandle"
	handle.custom_minimum_size.y = 18
	handle.focus_mode = Control.FOCUS_NONE
	handle.accessibility_name = "Fold or unfold the job details"
	for state_name in ["normal", "hover", "pressed"]:
		handle.add_theme_stylebox_override(state_name, StyleBoxEmpty.new())
	handle.pressed.connect(func() -> void: fold(not collapsed))
	handle.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventScreenDrag and absf(event.relative.y) > 4.0:
			fold(event.relative.y > 0.0))
	column.add_child(handle)
	var bar := Painted.new(func(ci: Control) -> void:
		ci.draw_rect(Rect2(floorf(ci.size.x * 0.5) - 18, floorf(ci.size.y * 0.5) - 2, 36, 4), Color(StreetStyle.PAPER, 0.35)))
	handle.add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sheet_scroll = ScrollContainer.new()
	sheet_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(sheet_scroll)
	sheet_content = StreetStyle.column(8)
	sheet_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sheet_scroll.add_child(sheet_content)
	action_box = StreetStyle.column(8)
	column.add_child(action_box)
	_floating_button("MapBack", Vector2(10, 10), func(ci: Control) -> void:
		var c := (ci.size * 0.5).floor()
		for k in 7:
			ci.draw_rect(Rect2(c.x - 1 + absf(k - 3.0) * 2 - 3, c.y - 7 + k * 2, 4, 3), StreetStyle.PAPER),
		func() -> void: phone.back(), "Back")
	var locate := _floating_button("Locate", Vector2(-50, 10), func(ci: Control) -> void:
		var c := ci.size * 0.5
		var m := c.floor()
		PinLayer.ring(ci, m, 7, StreetStyle.PAPER)
		PinLayer.ring(ci, m, 6, StreetStyle.PAPER)
		PinLayer.disc(ci, m, 3, StreetStyle.MINT)
		for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			ci.draw_rect(Rect2(m + d * 9.0 - Vector2.ONE, Vector2(2, 2)), StreetStyle.PAPER)
			ci.draw_rect(Rect2(m + d * 11.0 - Vector2.ONE, Vector2(2, 2)), StreetStyle.PAPER),
		func() -> void: _locate(), "Show the next stop")
	locate.anchor_left = 1.0
	locate.anchor_right = 1.0
	# Sizes are only known once the app has been laid out on screen.
	_stage.resized.connect(func() -> void:
		if not selected.is_empty() or is_visible_in_tree():
			_build_sheet(phone.now())
			_fit_sheet()
			# A deep link can arrive before the hidden board has a size.
			# Wait for its camera and the sheet to finish the new layout.
			call_deferred("_focus_after_resize"))


func _focus_after_resize() -> void:
	if not selected.is_empty():
		_fit_sheet()
		board.focus(selected, true)


func _floating_button(id: String, at: Vector2, glyph: Callable, action: Callable, spoken: String) -> Button:
	var b := Button.new()
	b.name = id
	b.custom_minimum_size = Vector2(40, 40)
	b.size = Vector2(40, 40)
	b.position = at
	b.accessibility_name = spoken
	for key in ["normal", "hover", "pressed", "focus"]:
		var round := StreetStyle.box(Color(StreetStyle.INK, 0.9 if key != "pressed" else 0.6), 8,
			StreetStyle.MINT if key == "focus" else Color(StreetStyle.PAPER, 0.16), 2 if key == "focus" else 1)
		b.add_theme_stylebox_override(key, round)
	b.pressed.connect(action)
	_stage.add_child(b)
	var art := Painted.new(glyph)
	b.add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return b


func opened(payload: Dictionary) -> void:
	var place: String = payload.get("place", "")
	var job: String = payload.get("job", "")
	if place.is_empty() and selected.is_empty():
		place = phone.next_step(phone.now()).place
	if not place.is_empty():
		select(place, job, not _opened_once)
	_opened_once = true


func reset() -> void:
	selected = ""
	focus_job = ""
	notice = ""
	_opened_once = false


## Selects a place: the map glides so its pin sits in the open part of the
## map, and the sheet shows its jobs.
func select(id: String, job := "", instant := false) -> void:
	selected = id
	focus_job = job
	notice = ""
	collapsed = false
	phone.buzz(8)
	refresh(phone.now())
	board.focus(id, instant)


func refresh(now: int) -> void:
	_show_pins(now)
	_build_sheet(now)
	_fit_sheet()
	call_deferred("_fit_sheet")


func tick(now: int) -> void:
	_show_pins(now)
	for uid: String in clock_labels:
		var deal := _contract(uid)
		var clock: Label = clock_labels[uid]
		if deal.is_empty() or not is_instance_valid(clock):
			continue
		var remaining := Ledger.duration(maxi(0, int(deal.due) - now))
		clock.text = "Ready in " + remaining
		_running_button.text = "In progress  ·  " + remaining
		var bar: Painted = _progress.get(uid)
		if is_instance_valid(bar):
			bar.queue_redraw()


func _contract(uid: String) -> Dictionary:
	for deal in phone.state.contracts:
		if deal.uid == uid:
			return deal
	return {}


func _show_pins(now: int) -> void:
	var state: GameState = phone.state
	var states := {}
	var progress := {}
	var related := {}
	for p in board.city.places:
		states[p.id] = JobBoard.pin(p.id, state, phone.catalog, now)
		if int(states[p.id]) == JobBoard.Status.READY:
			related[p.district] = true
	for deal in state.contracts:
		progress[deal.place] = clampf(float(now - int(deal.started)) / maxf(1.0, float(deal.seconds)), 0.0, 1.0)
	if not selected.is_empty():
		related[board.city.place(selected).district] = true
	var boosted := {}
	var cal: EventCalendar = phone.calendar
	if not cal.active(now).is_empty():
		for job: Job in phone.catalog.values():
			if not boosted.has(job.place) and job.lock(state).is_empty() and not cal.boost(job, state).is_empty():
				boosted[job.place] = true
	board.suggested = phone.next_step(now).place
	board.view.has_car = state.owns_vehicle("car")
	board.show_state(states, progress, selected, state.level(), related, boosted)


func _locate() -> void:
	var target: String = phone.next_step(phone.now()).place
	if target.is_empty():
		target = selected
	if not target.is_empty():
		select(target)


# ------------------------------------------------------------------ the sheet

func _build_sheet(now: int) -> void:
	StreetStyle.clear(sheet_content)
	StreetStyle.clear(action_box)
	clock_labels.clear()
	_running_button = null
	_progress.clear()
	action_button = null
	route_button = null
	var width := maxf(_stage.size.x - 28.0, 200.0)
	if phone.store.locked:
		_heading("SAVE", "Progress unavailable", phone.store.error, width)
		return
	if selected.is_empty():
		_heading("MIAMI", "Pick a place", "Tap a pin to see its jobs.", width)
		return
	var place: PlaceDef = board.city.place(selected)
	if not notice.is_empty():
		sheet_content.add_child(StreetStyle.wrap(StreetStyle.label(notice, 13, StreetStyle.MINT), width))
	var rows := JobBoard.at(selected, phone.state, phone.catalog, now)
	if rows.is_empty():
		_heading(place.title.to_upper(), "Nothing here right now", "Check back as you level up.", width)
		return
	var lead := 0
	for k in rows.size():
		if rows[k].job.id == focus_job:
			lead = k
	_lead(rows[lead], place, rows.size(), now, width)
	var shown := 0
	for k in rows.size():
		if k != lead and shown < 4:
			_compact(rows[k])
			shown += 1
	if not phone.store.error.is_empty():
		sheet_content.add_child(StreetStyle.wrap(StreetStyle.label(phone.store.error, 12, StreetStyle.GOLD), width))


func _lead(row: Dictionary, place: PlaceDef, count: int, now: int, width: float) -> void:
	var job: Job = row.job
	var status: int = row.status
	var state: GameState = phone.state
	var step: int = phone.tutorial_step()
	var top := StreetStyle.row(6)
	sheet_content.add_child(top)
	var tone := _tone(status)
	top.add_child(Painted.new(func(ci: Control) -> void:
		PinLayer.disc(ci, (ci.size * 0.5).floor(), 3, tone), Vector2(8, 12)))
	var kicker_text: String = {JobBoard.Status.READY: "READY TO COLLECT", JobBoard.Status.RUNNING: "ON THE JOB",
		JobBoard.Status.LOCKED: "LOCKED"}.get(status, KINDS.get(job.kind(), job.kind()))
	if step >= 0 and job.id in TUTORIAL:
		kicker_text = "FIRST JOB"
	var kicker := StreetStyle.kicker(kicker_text, tone, 13)
	kicker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(kicker)
	var count_text := "%02d / 03" % (step + 1) if step >= 0 and job.id in TUTORIAL else \
		("%d JOBS HERE" % count if count > 1 else "")
	if job.mission:
		var mission := job.mission
		var stage_number := mission.step_index(job.id) + 1
		var status_text := "Repeatable" if job.id == mission.follow_up else "%d/%d" % [stage_number, mission.steps.size()]
		var progress := StreetStyle.label("%s  ·  %s" % [mission.title, status_text], 12, StreetStyle.GOLD)
		progress.name = "MissionProgress"
		top.add_child(progress)
	else:
		top.add_child(StreetStyle.kicker(count_text, StreetStyle.MUTED, 12))
	var title := StreetStyle.label(job.title, 20, StreetStyle.MUTED if status == JobBoard.Status.LOCKED else StreetStyle.PAPER, StreetStyle.DISPLAY)
	sheet_content.add_child(StreetStyle.wrap(title, width))
	var where := StreetStyle.row(6)
	where.add_child(Painted.new(func(ci: Control) -> void:
		ci.draw_texture_rect(StreetStyle.ICONS["meet"], Rect2(Vector2(0, floorf(ci.size.y * 0.5) - 7), Vector2(14, 14)), false, StreetStyle.MUTED),
		Vector2(14, 18)))
	var district: DistrictDef = board.city.district(place.district)
	where.add_child(StreetStyle.label("%s  ·  %s" % [place.title, district.title if district else ""], 16, StreetStyle.PAPER))
	sheet_content.add_child(where)
	var mission_brief: Label
	if job.mission and not job.blurb.is_empty():
		mission_brief = StreetStyle.wrap(StreetStyle.label(job.blurb, 13, StreetStyle.MUTED), width)
		mission_brief.name = "MissionBrief"
	var den_site := job.work_site(state) if job.slot == Job.Slot.DEN else place.id
	var den_slots := state.capacity(Job.Slot.DEN, den_site)
	if den_slots > 0:
		var busy := state.used(Job.Slot.DEN, den_site)
		var slots := StreetStyle.label("Den slots  ·  %d busy  ·  %d free" % [busy, maxi(0, den_slots - busy)], 13, StreetStyle.MUTED)
		slots.name = "DenSlots"
		sheet_content.add_child(slots)
	if status == JobBoard.Status.LOCKED:
		sheet_content.add_child(StreetStyle.wrap(StreetStyle.label(_locked_line(str(row.reason)), 13, StreetStyle.MUTED), width))
		if mission_brief:
			sheet_content.add_child(mission_brief)
		_actions(row, now)
		return
	if job.mission == null and status == JobBoard.Status.AVAILABLE and not job.blurb.is_empty():
		sheet_content.add_child(StreetStyle.wrap(StreetStyle.label(job.blurb, 13, StreetStyle.MUTED), width))
	var deal: Dictionary = row.contract if row.has("contract") else job.quote(state)
	var quote := _facts(deal, job, width)
	quote.name = "JobQuote"
	sheet_content.add_child(quote)
	if deal.has("events"):
		sheet_content.add_child(_event_chip(deal))
	if job is StreetJob:
		var fine: int = (job as StreetJob).bust_fine
		var odds := "%d%% clean  ·  messy keeps half%s" % [roundi(float(deal.odds) * 100.0),
			("  ·  busted costs $%d" % fine) if fine > 0 else "  ·  busted pays nothing"]
		sheet_content.add_child(StreetStyle.wrap(StreetStyle.label(odds, 12, StreetStyle.MUTED), width))
	if status == JobBoard.Status.RUNNING:
		_running(deal, now)
	elif status == JobBoard.Status.BLOCKED:
		sheet_content.add_child(StreetStyle.wrap(StreetStyle.label(_why(str(row.reason)), 13, StreetStyle.CORAL), width))
	if mission_brief:
		sheet_content.add_child(mission_brief)
	_actions(row, now, deal)


## You pay / You get / Takes, always in that order.
func _facts(deal: Dictionary, job: Job, width: float) -> Control:
	var facts := StreetStyle.row(6)
	var usual: Dictionary = deal.get("usual", {})
	var stock: Dictionary = deal.cost.get("items", {})
	var mixed := stock.size() > 1
	var pay := Ledger.describe(deal.cost, "", "\n" if mixed else "  /  ")
	var got := Ledger.describe(deal.reward, "")
	var takes := Ledger.duration(int(deal.seconds)) if int(deal.seconds) > 0 else "Now"
	var got_note := ""
	var takes_note := ""
	if not usual.is_empty():
		if int(usual.cash) > 0 and int(deal.reward.get("cash", 0)) != int(usual.cash):
			got_note = "usually $%d" % int(usual.cash)
		if int(usual.seconds) != int(deal.seconds):
			takes_note = "usually " + Ledger.duration(int(usual.seconds))
	for fact in [["YOU PAY", pay if not pay.is_empty() else "Nothing", "", StreetStyle.PAPER],
			["YOU GET", got if not got.is_empty() else "—", got_note, StreetStyle.MINT],
			["TAKES", takes, takes_note, StreetStyle.PAPER]]:
		var cell := StreetStyle.column(3)
		cell.add_child(StreetStyle.kicker(fact[0], StreetStyle.MUTED, 11))
		var value := StreetStyle.label(fact[1], 16, fact[3])
		var ratio := (1.55 if fact[0] == "YOU PAY" else 1.0) if mixed else (1.25 if fact[0] == "YOU GET" else 1.0)
		StreetStyle.wrap(value, (width - 12.0) * ratio / (3.55 if mixed else 3.25) - 16.0)
		cell.add_child(value)
		if not str(fact[2]).is_empty():
			cell.add_child(StreetStyle.label(fact[2], 10, StreetStyle.GOLD))
		var box := PanelContainer.new()
		box.add_theme_stylebox_override("panel", StreetStyle.box(StreetStyle.INK, 4, StreetStyle.LINE, 1))
		box.add_child(StreetStyle.margin(cell, 8, 6, 6, 7))
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.size_flags_stretch_ratio = ratio
		facts.add_child(box)
	return facts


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
	var bar := Painted.new(func(ci: Control) -> void:
		var d := _contract(uid)
		var share := 1.0 if d.is_empty() else clampf(float(phone.now() - int(d.started)) / maxf(1.0, float(d.seconds)), 0.0, 1.0)
		ci.draw_rect(Rect2(0, 0, ci.size.x, ci.size.y), Color(StreetStyle.PAPER, 0.1))
		ci.draw_rect(Rect2(0, 0, floorf(ci.size.x * share), ci.size.y), StreetStyle.MINT), Vector2(0, 4))
	sheet_content.add_child(bar)
	_progress[uid] = bar
	var clock := StreetStyle.label("Ready in " + Ledger.duration(maxi(0, int(deal.due) - now)), 16, StreetStyle.MINT)
	sheet_content.add_child(clock)
	clock_labels[uid] = clock


## The button in reach at the bottom of the sheet.
func _actions(row: Dictionary, now: int, offer: Dictionary = {}) -> void:
	var job: Job = row.job
	var status: int = row.status
	var property := job is AcquireJob and (job as AcquireJob).asset.kind != AssetDef.Kind.VEHICLE
	match status:
		JobBoard.Status.READY:
			var deal: Dictionary = row.contract
			_primary("Collect keys" if property else "Collect", StreetStyle.MINT,
				func() -> void: _collect(str(deal.uid)))
		JobBoard.Status.AVAILABLE:
			if property:
				_primary("View listing", StreetStyle.GOLD, func() -> void: phone.follow("estate:" + job.id))
			else:
				_primary(job.action(), StreetStyle.CORAL, func() -> void: _start(job.id, offer))
		JobBoard.Status.RUNNING:
			var deal: Dictionary = row.contract
			_running_button = _button("In progress  ·  " + Ledger.duration(maxi(0, int(deal.due) - now)),
				StreetStyle.SURFACE, StreetStyle.MUTED)
			_running_button.disabled = true
		JobBoard.Status.BLOCKED, JobBoard.Status.LOCKED:
			var route := _route(job, str(row.reason))
			if not route.is_empty():
				route_button = _button(route.label, StreetStyle.SURFACE, StreetStyle.PAPER)
				route_button.name = "Route"
				var link: String = route.link
				route_button.pressed.connect(func() -> void: phone.follow(link))
			else:
				var b := _button(_why(str(row.reason)), StreetStyle.SURFACE, StreetStyle.MUTED)
				b.disabled = true


func _primary(caption: String, fill: Color, handler: Callable) -> void:
	action_button = _button(caption, fill, StreetStyle.INK)
	action_button.name = "JobAction"
	action_button.pressed.connect(handler)


func _button(caption: String, fill: Color, fg: Color) -> Button:
	var b := StreetStyle.button(caption, fill, fg, 16)
	b.custom_minimum_size.y = 44
	action_box.add_child(b)
	return b


func _compact(row: Dictionary) -> void:
	var job: Job = row.job
	var status: int = row.status
	var b := Button.new()
	b.custom_minimum_size.y = 40
	b.name = "Row_" + job.id
	for key in ["normal", "hover", "pressed", "focus"]:
		var look := StreetStyle.box(StreetStyle.INK if key != "pressed" else StreetStyle.SURFACE, 4,
			StreetStyle.MINT if key == "focus" else StreetStyle.LINE, 2 if key == "focus" else 1)
		b.add_theme_stylebox_override(key, look)
	var line := StreetStyle.row(8)
	b.add_child(StreetStyle.margin(line, 10, 0, 10, 0))
	line.get_parent().set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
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
	b.pressed.connect(func() -> void:
		focus_job = job.id
		notice = ""
		refresh(phone.now()))
	sheet_content.add_child(b)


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
	sheet_content.add_child(StreetStyle.wrap(StreetStyle.label(heading, 20, StreetStyle.PAPER, StreetStyle.DISPLAY), width))
	sheet_content.add_child(StreetStyle.wrap(StreetStyle.label(copy, 14, StreetStyle.MUTED), width))


## Folds the sheet down to its button, or opens it again.
func fold(down: bool) -> void:
	if down == collapsed:
		return
	collapsed = down
	phone.buzz(6)
	_fit_sheet()
	if not selected.is_empty():
		board.focus(selected)


## Keeps the sheet to the bottom part of the map, scrolling what doesn't fit
## while the action stays in reach, and tells the map how much it covers.
func _fit_sheet() -> void:
	if not is_instance_valid(sheet) or _stage.size.y <= 0.0:
		return
	var limit := _stage.size.y * SHEET_SHARE
	var wanted := sheet_content.get_combined_minimum_size().y
	sheet_scroll.visible = not collapsed
	sheet_scroll.custom_minimum_size.y = 0.0
	# Everything but the scrolling part: handle, button, margins and gaps.
	var fixed := sheet.get_combined_minimum_size().y + (0.0 if collapsed else 8.0)
	sheet_scroll.custom_minimum_size.y = 0.0 if collapsed else clampf(wanted, 40.0, maxf(40.0, limit - fixed))
	sheet.reset_size()
	sheet.size.x = _stage.size.x
	sheet.position = Vector2(0, _stage.size.y - sheet.get_combined_minimum_size().y)
	board.inset_bottom = sheet.get_combined_minimum_size().y


# --------------------------------------------------------------- unblocking

## "Needs 1 baggie" -> "Needs 1 baggie to sell".
func _why(reason: String) -> String:
	return reason


func _short(reason: String) -> String:
	if reason.begins_with("Reach level"):
		return "LV " + reason.get_slice(" ", 2)
	return reason.split(" · ")[0]


func _locked_line(reason: String) -> String:
	if reason.begins_with("Reach level"):
		return "Locked  ·  " + reason
	return reason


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
			if other is AcquireJob and (other as AcquireJob).asset.vehicle_type == vehicle and state.level() >= other.min_level:
				return {"label": "Find a %s at %s" % [vehicle, city.place(other.place).title],
					"link": "maps:%s:%s" % [other.place, other.id]}
		return {}
	if not vehicle.is_empty() and reason == "Your %s is out on a job" % vehicle:
		for deal in state.contracts:
			var active: Job = catalog.get(deal.job)
			if active and active.vehicle == vehicle and not str(deal.vehicle).is_empty():
				return {"label": "Go to your %s" % vehicle, "link": "maps:%s:%s" % [deal.place, deal.job]}
		return {}
	if reason.begins_with("No room"):
		return {"label": "Make room in Stash", "link": "stash"}
	if reason == "You're already on a job":
		for deal in state.contracts:
			if int(deal.slot) == Job.Slot.STREET:
				return {"label": "Go to your job at %s" % city.place(str(deal.place)).title, "link": "maps:" + str(deal.place)}
		return {}
	if reason.begins_with("Needs $"):
		for other: Job in catalog.values():
			if other is SaleJob and other.place != job.place and other.lock(state).is_empty() \
					and other.blocked_reason(state).is_empty():
				return {"label": "Raise cash: sell at %s" % city.place(other.place).title, "link": "maps:" + other.place}
		return {}
	if reason.begins_with("Needs "):
		var items: Dictionary = job.cost(state).get("items", {})
		for item: String in items:
			if state.count(item) >= int(items[item]):
				continue
			for other: Job in catalog.values():
				if other.place != job.place and other.lock(state).is_empty() and not other.once \
						and other.reward(state).get("items", {}).has(item) and not other is StreetJob:
					return {"label": "Get %s at %s" % [Ledger.item_name(item, 2), city.place(other.place).title],
						"link": "maps:%s:%s" % [other.place, other.id]}
	return {}


# ------------------------------------------------------------------ playing

func _start(id: String, offer: Dictionary) -> void:
	var level_before: int = phone.state.level()
	notice = ""
	var why: String = phone.start_job(id, offer)
	if not why.is_empty():
		notice = why
		refresh(phone.now())
		return
	if id in TUTORIAL:
		var step: int = phone.tutorial_step()
		var next_place: String = phone.catalog[TUTORIAL[step]].place if step >= 0 else "tide_pier"
		select(next_place, "" if step >= 0 else "pier_pickup")
	else:
		refresh(phone.now())
	if phone.state.level() > level_before:
		notice = "Level %d! A perk point is waiting in Stash." % phone.state.level()


func _collect(uid: String) -> void:
	var outcome: Dictionary = phone.collect(uid)
	if not outcome.is_empty():
		notice = "Collected  ·  " + phone.state.receipt
	refresh(phone.now())
