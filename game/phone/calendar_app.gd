extends PhoneApp
## Calendar: events on now and coming up. While one runs, sales pay more and
## jobs take less time; a job keeps the deal it started with.

var cards: Array[PanelContainer] = []
var _content: VBoxContainer


func build() -> void:
	_content = scroll_page()[1]


func refresh(now: int) -> void:
	StreetStyle.clear(_content)
	cards.clear()
	var cal: EventCalendar = phone.calendar
	var all: Array[Dictionary] = cal.occurrences(now, 150 * EventCalendar.DAY)
	var on := all.filter(func(o: Dictionary) -> bool: return int(o.start) <= now)
	# The next time each event comes round, soonest first.
	var soon: Array[Dictionary] = []
	var seen := {}
	for occ in all:
		if int(occ.start) > now and not seen.has(occ.event.id):
			seen[occ.event.id] = true
			soon.append(occ)
	_content.add_child(StreetStyle.kicker("ON NOW", StreetStyle.CORAL, 14))
	if on.is_empty():
		_content.add_child(StreetStyle.label("Nothing on right now.", 14, StreetStyle.MUTED))
	for occ: Dictionary in on:
		_card(occ, now, true)
	_content.add_child(StreetStyle.kicker("COMING UP", StreetStyle.CORAL, 14))
	for occ: Dictionary in soon.slice(0, 8):
		_card(occ, now, false)
	_content.add_child(StreetStyle.wrap(StreetStyle.label(
		"Events raise sale prices and cut job times. A job keeps the deal it started with, even if the event ends first.",
		12, StreetStyle.MUTED), text_width()))


func _card(occ: Dictionary, now: int, live: bool) -> void:
	var cal: EventCalendar = phone.calendar
	var e: EventDef = occ.event
	var row := StreetStyle.row(12)
	row.add_child(Painted.new(func(ci: Control) -> void:
		ci.draw_rect(Rect2(0, 0, 4, ci.size.y), e.color), Vector2(4, 40)))
	var text := StreetStyle.column(3)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_child(StreetStyle.label(e.title, 22, StreetStyle.PAPER, StreetStyle.DISPLAY))
	var when := "Until %s" % cal.until(occ, now) if live else "%s  →  %s" % [cal.when(int(occ.start), now), cal.until(occ, now)]
	text.add_child(StreetStyle.wrap(StreetStyle.label(when, 13, e.color), text_width() - 60.0))
	var where := cal.where(occ)
	text.add_child(StreetStyle.wrap(StreetStyle.label("%s  ·  %s" % [where.left(1).to_upper() + where.substr(1), e.effects()],
		13, StreetStyle.PAPER), text_width() - 60.0))
	if not e.blurb.is_empty():
		text.add_child(StreetStyle.wrap(StreetStyle.label(e.blurb, 12, StreetStyle.MUTED), text_width() - 60.0))
	row.add_child(text)
	var card := panel(row, StreetStyle.PANEL, Color(e.color, 0.6) if live else StreetStyle.LINE)
	card.name = "Event_" + str(occ.key).replace("@", "_")
	_content.add_child(card)
	cards.append(card)
