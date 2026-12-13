class_name HomeScreen
extends Control
## The phone's home screen: a widget with your money, level and the next
## step, a strip for an event that's on or coming, and the apps.

const StreetStyle = preload("res://game/skin.gd")
const PREVIEW := 2 * EventCalendar.DAY
const WIDGET_GUTTER := 14
const APPS := [["maps", "Maps", StreetStyle.MINT], ["messages", "Messages", StreetStyle.PINK],
	["estate", "Real Estate", StreetStyle.GOLD], ["stash", "Stash", StreetStyle.VIOLET],
	["calendar", "Calendar", StreetStyle.PAPER], ["settings", "Settings", StreetStyle.MUTED]]

var phone
## App id -> AppIcon.
var icons: Dictionary = {}
var cash_label: Label
var cash_exact_label: Label
var level_label: Label
var rep_label: Label
var rep_bar: Painted
var next_button: Button
var next_label: Label
var event_button: Button
var event_label: Label
var _next_link := ""
var _event_link := "calendar"
var _rep_share := 0.0


## Room left under the icons for the bay and the boardwalk rail.
const BOTTOM_GAP := 100


func setup(p_phone) -> void:
	phone = p_phone
	name = "Home"
	var column := StreetStyle.column(12)
	var pad := StreetStyle.margin(column, WIDGET_GUTTER, 8, WIDGET_GUTTER, 0)
	add_child(pad)
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var widget := StreetStyle.column(6)
	var card := PanelContainer.new()
	card.name = "Widget"
	card.add_theme_stylebox_override("panel", StreetStyle.box(Color(StreetStyle.WIDGET, 0.94), 8, StreetStyle.FRAME, 2))
	card.add_child(StreetStyle.margin(widget, WIDGET_GUTTER, 12, WIDGET_GUTTER, 12))
	column.add_child(card)
	var top := StreetStyle.row(10)
	widget.add_child(top)
	level_label = StreetStyle.label("LV 01", 16, StreetStyle.CORAL, StreetStyle.PIXEL)
	top.add_child(level_label)
	rep_bar = Painted.new(func(ci: Control) -> void:
		var r := Rect2(0, floorf(ci.size.y * 0.5) - 3, floorf(ci.size.x), 6)
		ci.draw_rect(r, StreetStyle.SURFACE)
		ci.draw_rect(Rect2(r.position, Vector2(floorf(r.size.x * _rep_share), r.size.y)), StreetStyle.CORAL), Vector2(40, 14))
	rep_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(rep_bar)
	rep_label = StreetStyle.label("", 8, StreetStyle.DIM, StreetStyle.PIXEL)
	rep_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(rep_label)
	var cash_heading := StreetStyle.row(8)
	cash_heading.add_child(StreetStyle.kicker("CASH", StreetStyle.MUTED))
	cash_exact_label = StreetStyle.kicker("", StreetStyle.MUTED)
	cash_exact_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cash_exact_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cash_exact_label.hide()
	cash_heading.add_child(cash_exact_label)
	widget.add_child(cash_heading)
	cash_label = StreetStyle.label("$0", 32, StreetStyle.MINT, StreetStyle.PIXEL)
	cash_label.name = "Cash"
	widget.add_child(cash_label)
	resized.connect(_fit_cash)
	next_button = Button.new()
	next_button.name = "NextStep"
	next_button.custom_minimum_size.y = 56
	StreetStyle.style_button(next_button, StreetStyle.SURFACE, StreetStyle.FRAME)
	next_button.pressed.connect(func() -> void: phone.follow(_next_link))
	widget.add_child(next_button)
	var next_row := StreetStyle.row(14)
	next_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	StreetStyle.button_content(next_button, next_row, 14, 5, 12, 7)
	var next_tag := StreetStyle.kicker("NEXT", StreetStyle.CORAL)
	next_tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	next_row.add_child(next_tag)
	next_label = StreetStyle.label("", 14, Color("#e6dcd5"))
	next_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	next_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	next_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	next_label.max_lines_visible = 2
	next_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	next_row.add_child(next_label)

	event_button = Button.new()
	event_button.name = "EventStrip"
	event_button.custom_minimum_size.y = 40
	event_button.pressed.connect(func() -> void: phone.follow(_event_link))
	column.add_child(event_button)
	event_label = StreetStyle.label("", 13, StreetStyle.TAN_INK)
	event_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	event_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	StreetStyle.button_content(event_button, event_label, 14, 0, 12, 4)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(spacer)
	var grid := GridContainer.new()
	grid.name = "Apps"
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 30)
	grid.add_theme_constant_override("v_separation", 14)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(grid)
	for app: Array in APPS:
		var cell := StreetStyle.column(4)
		var icon := AppIcon.new()
		icon.setup(app[0], app[1], app[2])
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		icon.pressed.connect(func() -> void: phone.open_app(app[0]))
		cell.add_child(icon)
		var caption := StreetStyle.outlined(StreetStyle.label(app[1], 8, StreetStyle.PAPER, StreetStyle.PIXEL))
		caption.add_theme_constant_override("outline_size", 2)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.custom_minimum_size.x = 76
		cell.add_child(caption)
		grid.add_child(cell)
		icons[app[0]] = icon
	grid.item_rect_changed.connect(func() -> void: _place_horizon(grid))
	var gap := Control.new()
	gap.custom_minimum_size.y = BOTTOM_GAP
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(gap)


## Keeps the wallpaper's horizon just under the icons.
func _place_horizon(grid: Control) -> void:
	var paper: Control = phone.wallpaper
	if paper:
		paper.horizon = grid.get_global_rect().end.y - paper.get_global_rect().position.y + 10.0


func _fit_cash() -> void:
	StreetStyle.fit_pixel(cash_label, StreetStyle.HERO_SIZE, size.x - WIDGET_GUTTER * 4)


func refresh(now: int) -> void:
	var state: GameState = phone.state
	var lvl := state.level()
	level_label.text = "LV %02d" % lvl
	if lvl < GameState.LEVELS.size():
		var floor_rep := GameState.LEVELS[lvl - 1]
		var next_rep := GameState.LEVELS[lvl]
		_rep_share = clampf(float(state.rep - floor_rep) / float(next_rep - floor_rep), 0.0, 1.0)
		rep_label.text = "%d / %d REP" % [state.rep, next_rep]
	else:
		_rep_share = 1.0
		rep_label.text = "%d REP" % state.rep
	rep_bar.queue_redraw()
	cash_label.text = Ledger.compact_money(state.cash)
	cash_exact_label.text = Ledger.money(state.cash)
	cash_exact_label.visible = cash_label.text != cash_exact_label.text
	_fit_cash()
	update_step(now)
	var ready := 0
	for deal in state.contracts:
		if now >= int(deal.due):
			ready += 1
	icons["maps"].badge = ready
	icons["messages"].badge = Messenger.unread(state)
	icons["stash"].badge = state.perk_points()
	icons["calendar"].day = Time.get_datetime_dict_from_unix_time(now + phone.calendar.utc_offset).day
	icons["calendar"].queue_redraw()
	var on: Array[Dictionary] = phone.calendar.active(now)
	icons["calendar"].dot = not on.is_empty() and state.events_available()
	var listing := 0
	for deal in state.contracts:
		if catalog_kind(deal.job) == "BUY" and now >= int(deal.due):
			listing += 1
	icons["estate"].badge = listing
	_show_event(now, on)


func catalog_kind(job_id: String) -> String:
	var job: Job = phone.catalog.get(job_id)
	return job.kind() if job else ""


func update_step(now: int) -> void:
	var step: Dictionary = phone.next_step(now)
	next_label.text = step.text
	next_button.accessibility_name = "Next: " + str(step.text)
	_next_link = step.link


## The strip under the widget: the event that's on, or the next one soon.
func _show_event(now: int, on: Array[Dictionary]) -> void:
	var occ: Dictionary = {}
	var live := false
	if not on.is_empty():
		occ = on[0]
		live = true
	else:
		var soon: Array[Dictionary] = phone.calendar.occurrences(now, PREVIEW)
		if not soon.is_empty():
			occ = soon[0]
	event_button.visible = not occ.is_empty() and phone.state.events_available()
	if not event_button.visible:
		return
	var e: EventDef = occ.event
	var cal: EventCalendar = phone.calendar
	if live:
		event_label.text = "%s  ·  %s  ·  until %s" % [e.title.to_upper(), e.effects(), cal.until(occ, now)]
	else:
		event_label.text = "%s  ·  %s  ·  %s" % [e.title.to_upper(), cal.when(int(occ.start), now), cal.where(occ)]
	var tone: Color = e.color if live else e.color.darkened(0.2)
	StreetStyle.style_button(event_button, tone)
	event_button.accessibility_name = event_label.text
