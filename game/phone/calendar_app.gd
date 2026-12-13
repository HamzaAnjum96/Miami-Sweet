extends PhoneApp
## Calendar: events on now and coming up. While one runs, sales pay more and
## jobs take less time; a job keeps the deal it started with.

var cards: Array[PanelContainer] = []
var _content: VBoxContainer
var _today := ""


func build() -> void:
	_content = scroll_page()[1]
	var tile: Texture2D = StreetStyle.APP_TILES["calendar"]
	app_mark.paint = func(ci: Control) -> void:
		var at := ((ci.size - tile.get_size()) * 0.5).floor()
		ci.draw_texture(tile, at)
		var width: float = StreetStyle.PIXEL.get_string_size(_today, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
		ci.draw_string(StreetStyle.PIXEL, at + Vector2(floorf((32.0 - width) * 0.5), 22), _today,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 8, StreetStyle.INK)


func refresh(now: int) -> void:
	StreetStyle.clear(_content)
	cards.clear()
	var cal: EventCalendar = phone.calendar
	_today = str(Time.get_datetime_dict_from_unix_time(now + cal.utc_offset).day)
	app_mark.queue_redraw()
	var all: Array[Dictionary] = cal.occurrences(now, 150 * EventCalendar.DAY)
	var on := all.filter(func(o: Dictionary) -> bool: return int(o.start) <= now)
	# The next time each event comes round, soonest first.
	var soon: Array[Dictionary] = []
	var seen := {}
	for occ in all:
		if int(occ.start) > now and not seen.has(occ.event.id):
			seen[occ.event.id] = true
			soon.append(occ)
	_content.add_child(section("On now"))
	if on.is_empty():
		var empty := StreetStyle.row(9)
		empty.add_child(StreetStyle.emblem("clock", 32, StreetStyle.VIOLET))
		var label := StreetStyle.label("No active events", 16, StreetStyle.MUTED)
		label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		empty.add_child(label)
		_content.add_child(panel(empty))
	for occ: Dictionary in on:
		_card(occ, now, true)
	_content.add_child(section("Coming up"))
	for occ: Dictionary in soon.slice(0, 8):
		_card(occ, now, false)
	_content.add_child(StreetStyle.wrap(StreetStyle.label(
		"Events raise sale prices and cut job times. A job keeps the deal it started with, even if the event ends first.",
		12, StreetStyle.MUTED), text_width()))


func _card(occ: Dictionary, now: int, live: bool) -> void:
	var cal: EventCalendar = phone.calendar
	var e: EventDef = occ.event
	var row := StreetStyle.row(12)
	var date := Time.get_datetime_dict_from_unix_time(int(occ.start) + cal.utc_offset)
	row.add_child(_date_tile(date.day, EventCalendar.MONTHS[date.month - 1], e.color))
	var text := StreetStyle.column(4)
	var width := text_width() - 92.0
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_child(StreetStyle.wrap(StreetStyle.label(e.title, 22, StreetStyle.PAPER, StreetStyle.DISPLAY), width))
	var when := _timing(occ, now, live, cal)
	text.add_child(StreetStyle.wrap(StreetStyle.label(when, 13, e.color), width))
	var where := cal.where(occ)
	text.add_child(StreetStyle.wrap(StreetStyle.label(where.left(1).to_upper() + where.substr(1), 12, StreetStyle.MUTED), width))
	text.add_child(StreetStyle.wrap(StreetStyle.label(e.effects(), 13, StreetStyle.PAPER, StreetStyle.BODY_MEDIUM), width))
	if not e.blurb.is_empty():
		text.add_child(StreetStyle.wrap(StreetStyle.label(e.blurb, 12, StreetStyle.MUTED), width))
	row.add_child(text)
	var edge := StreetStyle.LINE.lerp(e.color, 0.65 if live else 0.25)
	var card := panel(row, StreetStyle.PANEL, edge)
	card.name = "Event_" + str(occ.key).replace("@", "_")
	_content.add_child(card)
	cards.append(card)


func _timing(occ: Dictionary, now: int, live: bool, cal: EventCalendar) -> String:
	if live:
		return "Until %s" % cal.until(occ, now)
	var start := int(occ.start) + cal.utc_offset
	var finish := int(occ.end) + cal.utc_offset
	if floori(start / 86400.0) == floori((finish - 1) / 86400.0):
		var first := Time.get_datetime_dict_from_unix_time(start)
		var last := Time.get_datetime_dict_from_unix_time(finish)
		return "%s  ·  %02d:%02d–%02d:%02d" % [EventCalendar.DAYS[first.weekday].left(3), first.hour, first.minute, last.hour, last.minute]
	return "%s  →  %s" % [cal.when(int(occ.start), now), cal.until(occ, now)]


func _date_tile(day: int, month: String, tint: Color) -> PanelContainer:
	var tile := PanelContainer.new()
	tile.custom_minimum_size.x = 54
	tile.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	tile.add_theme_stylebox_override("panel", StreetStyle.box(StreetStyle.PAPER.lerp(tint, 0.12), 8, StreetStyle.INK,
		2, 4, tint.darkened(0.56)))
	var leaf := StreetStyle.column(0)
	var band := PanelContainer.new()
	band.add_theme_stylebox_override("panel", StreetStyle.box(tint.darkened(0.55), 4))
	var name_label := StreetStyle.kicker(month, StreetStyle.PAPER)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	band.add_child(StreetStyle.margin(name_label, 2, 3, 2, 3))
	leaf.add_child(band)
	var number := StreetStyle.label("%02d" % day, 24, StreetStyle.INK, StreetStyle.DISPLAY)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	leaf.add_child(number)
	tile.add_child(StreetStyle.margin(leaf, 3, 3, 3, 8))
	return tile
