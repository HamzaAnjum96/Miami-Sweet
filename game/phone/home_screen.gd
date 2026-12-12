class_name HomeScreen
extends Control
## The phone's home screen: a widget with your money, level and the next
## step, a strip for an event that's on or coming, and the apps.

const StreetStyle = preload("res://game/skin.gd")
const PREVIEW := 2 * EventCalendar.DAY
const APPS := [["maps", "Maps", StreetStyle.MINT], ["messages", "Messages", StreetStyle.PINK],
	["estate", "Real Estate", StreetStyle.GOLD], ["stash", "Stash", StreetStyle.VIOLET],
	["calendar", "Calendar", StreetStyle.PAPER], ["settings", "Settings", StreetStyle.MUTED]]

var phone
## App id -> AppIcon.
var icons: Dictionary = {}
var cash_label: Label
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


func setup(p_phone) -> void:
	phone = p_phone
	name = "Home"
	var column := StreetStyle.column(18)
	var pad := StreetStyle.margin(column, 14, 8, 14, 10)
	add_child(pad)
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var widget := StreetStyle.column(6)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", StreetStyle.box(Color(StreetStyle.INK, 0.78), 20, Color(StreetStyle.PAPER, 0.12), 1))
	card.add_child(StreetStyle.margin(widget, 16, 12, 16, 12))
	column.add_child(card)
	var top := StreetStyle.row(10)
	widget.add_child(top)
	level_label = StreetStyle.kicker("LV 01", StreetStyle.CORAL, 15)
	top.add_child(level_label)
	rep_bar = Painted.new(func(ci: Control) -> void:
		var r := Rect2(0, ci.size.y * 0.5 - 3, ci.size.x, 6)
		ci.draw_rect(r, Color(StreetStyle.PAPER, 0.14))
		ci.draw_rect(Rect2(r.position, Vector2(r.size.x * _rep_share, r.size.y)), StreetStyle.CORAL), Vector2(40, 16))
	rep_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(rep_bar)
	rep_label = StreetStyle.label("", 11, StreetStyle.MUTED)
	top.add_child(rep_label)
	widget.add_child(StreetStyle.kicker("CASH", StreetStyle.MUTED, 12))
	cash_label = StreetStyle.label("$0", 44, StreetStyle.MINT, StreetStyle.DISPLAY)
	cash_label.name = "Cash"
	widget.add_child(cash_label)
	next_button = Button.new()
	next_button.name = "NextStep"
	next_button.custom_minimum_size.y = 52
	for look in ["normal", "hover", "pressed", "focus"]:
		var b := StreetStyle.box(Color(StreetStyle.SURFACE, 0.9 if look != "pressed" else 0.6), 12)
		if look == "focus":
			b = StreetStyle.box(Color.TRANSPARENT, 12, StreetStyle.MINT, 2)
			b.draw_center = false
		next_button.add_theme_stylebox_override(look, b)
	next_button.pressed.connect(func() -> void: phone.follow(_next_link))
	widget.add_child(next_button)
	var next_row := StreetStyle.row(10)
	next_button.add_child(StreetStyle.margin(next_row, 12, 0, 12, 0))
	next_row.get_parent().set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	next_row.add_child(StreetStyle.kicker("NEXT", StreetStyle.CORAL, 13))
	next_label = StreetStyle.label("", 14, StreetStyle.PAPER)
	next_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	next_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	next_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	next_row.add_child(next_label)
	next_row.alignment = BoxContainer.ALIGNMENT_CENTER

	event_button = Button.new()
	event_button.name = "EventStrip"
	event_button.custom_minimum_size.y = 44
	event_button.pressed.connect(func() -> void: phone.follow(_event_link))
	column.add_child(event_button)
	event_label = StreetStyle.label("", 12, StreetStyle.INK)
	event_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	event_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	event_button.add_child(StreetStyle.margin(event_label, 14, 0, 14, 0))
	event_label.get_parent().set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 16)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(grid)
	for app: Array in APPS:
		var cell := StreetStyle.column(6)
		var icon := AppIcon.new()
		icon.setup(app[0], app[1], app[2])
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		icon.pressed.connect(func() -> void: phone.open_app(app[0]))
		cell.add_child(icon)
		var caption := StreetStyle.label(app[1], 12, StreetStyle.PAPER)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.add_theme_color_override("font_outline_color", Color(StreetStyle.INK, 0.85))
		caption.add_theme_constant_override("outline_size", 5)
		caption.custom_minimum_size.x = 76
		cell.add_child(caption)
		grid.add_child(cell)
		icons[app[0]] = icon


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
	cash_label.text = StreetStyle.money(state.cash)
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
	icons["calendar"].dot = not on.is_empty() and state.flags.get("done:tut_sale", false)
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
	var tutorial_done: bool = phone.state.flags.get("done:tut_sale", false)
	event_button.visible = not occ.is_empty() and tutorial_done
	if not event_button.visible:
		return
	var e: EventDef = occ.event
	var cal: EventCalendar = phone.calendar
	if live:
		event_label.text = "%s  ·  %s  ·  until %s" % [e.title.to_upper(), e.effects(), cal.until(occ, now)]
	else:
		event_label.text = "%s  ·  %s  ·  %s" % [e.title.to_upper(), cal.when(int(occ.start), now), cal.where(occ)]
	for look in ["normal", "hover", "pressed", "focus"]:
		var b := StreetStyle.box(e.color if live else Color(e.color, 0.75), 12)
		if look == "focus":
			b.border_color = StreetStyle.PAPER
			b.set_border_width_all(2)
		event_button.add_theme_stylebox_override(look, b)
	event_button.accessibility_name = event_label.text
