class_name EventCalendar
extends RefCounted
## Works out which events are on and which are coming, from the clock alone,
## so it needs no server and every player sees the same calendar. Dates are
## in the player's local time. A quote taken during an event keeps its boost:
## the contract freezes it when the job starts.

const FOLDER := "res://data/events"
const CITY := "res://data/city/miami.tres"
const DAY := 86400
## Boosts from events that overlap add up, to at most these.
const MAX_PRICE := 0.6
const MAX_CUT := 0.5
const NO_BOOST := ["BUY", "MEETING", "WORK", "SETUP"]
const DAYS := ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
const MONTHS := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

## Tests that run on fixed clocks from 1970 switch the calendar off.
var enabled := true
## Seconds to add to UTC for the player's local time.
var utc_offset := 0
var events: Array[EventDef] = []
## Place id -> its neighbourhood id, for events in one part of town.
var districts: Dictionary = {}
## Neighbourhood id -> display name.
var names: Dictionary = {}

static var _shared: EventCalendar


static func shared() -> EventCalendar:
	if _shared == null:
		_shared = EventCalendar.new()
		for e: EventDef in Catalog.load_folder(FOLDER).values():
			_shared.events.append(e)
		_shared.events.sort_custom(func(a: EventDef, b: EventDef) -> bool: return a.id < b.id)
		var city: CityData = load(CITY)
		for p in city.places:
			_shared.districts[p.id] = p.district
		for d in city.districts:
			_shared.names[d.id] = d.title
		_shared.utc_offset = int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	return _shared


## Every occurrence that is on now or starts within the horizon, soonest
## first: {event, start, end, districts, key}.
func occurrences(now: int, horizon := 30 * DAY) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not enabled:
		return out
	for e in events:
		for occ in _around(e, now):
			if int(occ.end) > now and int(occ.start) <= now + horizon:
				out.append(occ)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.start) < int(b.start) or (int(a.start) == int(b.start) and a.key < b.key))
	return out


func active(now: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.assign(occurrences(now, 0).filter(func(o: Dictionary) -> bool: return int(o.start) <= now))
	return out


## What events do to a job right now: {price, cut, events}, or {} if none.
## The tutorial and one-off story jobs are never boosted.
func boost(job: Job, state: GameState) -> Dictionary:
	if not enabled or job.once or not state.events_available():
		return {}
	var kind := job.kind()
	if kind in NO_BOOST:
		return {}
	var price := 0.0
	var cut := 0.0
	var ids: Array[String] = []
	for occ in active(state.clock):
		var where: PackedStringArray = occ.districts
		if not where.is_empty() and not districts.get(job.place, "") in where:
			continue
		var e: EventDef = occ.event
		var on_price := kind in ["SALE", "DROP"] and e.price_boost > 0.0
		var on_time := job.seconds > 0 and e.time_cut > 0.0
		if not (on_price or on_time):
			continue
		price += e.price_boost if on_price else 0.0
		cut += e.time_cut if on_time else 0.0
		ids.append(e.id)
	if ids.is_empty():
		return {}
	return {"price": minf(price, MAX_PRICE), "cut": minf(cut, MAX_CUT), "events": ids}


func event(id: String) -> EventDef:
	for e in events:
		if e.id == id:
			return e
	return null


## "citywide", "Downtown", "South Beach and Mid-Beach".
func where(occ: Dictionary) -> String:
	var list: PackedStringArray = occ.districts
	if list.is_empty():
		return "citywide"
	var titles := PackedStringArray()
	for id in list:
		titles.append(names.get(id, id))
	if titles.size() == 1:
		return titles[0]
	return ", ".join(titles.slice(0, titles.size() - 1)) + " and " + titles[-1]


## "Saturday 10:00" within the week, otherwise "Sat 24 Oct".
func when(unix: int, now: int) -> String:
	var t := Time.get_datetime_dict_from_unix_time(unix + utc_offset)
	if unix - now < 6 * DAY:
		return "%s %02d:%02d" % [DAYS[t.weekday], t.hour, t.minute]
	return "%s %d %s" % [DAYS[t.weekday].left(3), t.day, MONTHS[t.month - 1]]


## When an occurrence ends, for people: a pop-up's closing time, or the last
## day of a seasonal event ("Sat 2 Jan" rather than midnight after it).
func until(occ: Dictionary, now: int) -> String:
	var e: EventDef = occ.event
	if e.repeat == EventDef.Repeat.WEEKLY:
		return when(int(occ.end), now)
	var t := Time.get_datetime_dict_from_unix_time(int(occ.end) - 1 + utc_offset)
	return "%s %d %s" % [DAYS[t.weekday].left(3), t.day, MONTHS[t.month - 1]]


## Fills an event's message template for one occurrence.
func fill(template: String, occ: Dictionary, now: int) -> String:
	var e: EventDef = occ.event
	return template.format({"title": e.title, "when": when(int(occ.start), now), "until": until(occ, now),
		"where": where(occ), "price": "%d%%" % roundi(e.price_boost * 100.0),
		"time": "%d%%" % roundi(e.time_cut * 100.0)})


## The occurrences of one event near a moment: last, current and next.
func _around(e: EventDef, now: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var local := now + utc_offset
	if e.repeat == EventDef.Repeat.YEARLY:
		var year: int = Time.get_datetime_dict_from_unix_time(local).year
		for y in [year - 1, year, year + 1]:
			var start := _local_midnight(y, e.start_month, e.start_day)
			var wraps := e.end_month < e.start_month or (e.end_month == e.start_month and e.end_day < e.start_day)
			var end := _local_midnight(y + (1 if wraps else 0), e.end_month, e.end_day) + DAY
			out.append(_occurrence(e, start - utc_offset, end - utc_offset, e.districts))
	else:
		var today := floori(local / float(DAY))
		var weekday := posmod(today + 4, 7)  # 1 Jan 1970 was a Thursday.
		var first := today - posmod(weekday - e.weekday, 7) - 7
		for k in 6:
			var day := first + k * 7
			var start := day * DAY + e.start_hour * 3600
			var where_now := e.districts
			if e.rotate and not e.districts.is_empty():
				where_now = PackedStringArray([e.districts[posmod(floori(day / 7.0), e.districts.size())]])
			out.append(_occurrence(e, start - utc_offset, start + e.hours * 3600 - utc_offset, where_now))
	return out


static func _occurrence(e: EventDef, start: int, end: int, where_list: PackedStringArray) -> Dictionary:
	return {"event": e, "start": start, "end": end, "districts": where_list, "key": "%s@%d" % [e.id, start]}


static func _local_midnight(year: int, month: int, day: int) -> int:
	return Time.get_unix_time_from_datetime_dict({"year": year, "month": month, "day": day,
		"hour": 0, "minute": 0, "second": 0})
