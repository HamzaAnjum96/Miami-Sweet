class_name Messenger
extends RefCounted
## Texts from contacts. Scripted texts arrive when their trigger is met; a
## job that opens up arrives as a recommendation from the contact who offers
## it; events are announced before they start and again when they begin.
## Each text arrives exactly once: a "msg:" flag remembers it, saved together
## with the change that caused it. A text only points somewhere; it never
## starts a job.

const MESSAGES := "res://data/messages"
const CONTACTS := "res://data/contacts"
## How far ahead an event is announced.
const SOON := 36 * 3600
const KEEP := 200

## Contact id -> ContactDef.
var contacts: Dictionary = {}
var messages: Array[MessageDef] = []
var calendar: EventCalendar

static var _shared: Messenger


static func shared() -> Messenger:
	if _shared == null:
		_shared = Messenger.new()
		_shared.contacts = Catalog.load_folder(CONTACTS)
		for m: MessageDef in Catalog.load_folder(MESSAGES).values():
			_shared.messages.append(m)
		_shared.messages.sort_custom(func(a: MessageDef, b: MessageDef) -> bool:
			return a.order < b.order or (a.order == b.order and a.id < b.id))
		_shared.calendar = EventCalendar.shared()
	return _shared


## Delivers everything that is due into state.inbox and returns the new texts.
func deliver(state: GameState, catalog: Dictionary, now: int) -> Array[Dictionary]:
	var fresh: Array[Dictionary] = []
	if not state.flags.get("msg:seeded", false):
		_seed(state, catalog, now, fresh)
	for m in messages:
		if not state.flags.get("msg:" + m.id, false) and _due(m, state):
			_send(state, "msg:" + m.id, m.contact, m.text, m.link, m.link_label, now, fresh)
	_lead(state, catalog, now, fresh)
	for job in _recommendable(catalog):
		if not state.flags.get("msg:job:" + job.id, false) and _can_recommend(job, state):
			_send(state, "msg:job:" + job.id, job.contact, pitch(job, state), _job_link(job), _job_label(job), now, fresh)
	if state.events_available():
		_event_texts(state, catalog, now, fresh)
	_prune(state, now)
	return fresh


## Unread texts, all or from one contact.
static func unread(state: GameState, contact := "") -> int:
	var n := 0
	for m in state.inbox:
		if not m.get("read", false) and (contact.is_empty() or m.contact == contact):
			n += 1
	return n


## The recommendation for a job, e.g. "Ten-pack at Tide Pier: $90 for 10 baggies."
## {options} lists a choice's terms: "Pool cart: 6 baggies for $112. ..."
func pitch(job: Job, state: GameState) -> String:
	var deal := job.quote(state)
	var place := job.place
	var city_place: PlaceDef = (load(EventCalendar.CITY) as CityData).place(job.place)
	if city_place:
		place = city_place.title
	var choices := PackedStringArray()
	for option in job.options:
		var terms := job.variant(option.id).quote(state)
		choices.append("%s: %s for %s" % [option.label, _plain(Ledger.describe(terms.cost, "")),
			_plain(Ledger.describe(terms.reward, ""))])
	var text := job.pitch if not job.pitch.is_empty() else "{title} at {place}. Pay {pay}, get {get}."
	return text.format({"title": job.title, "place": place, "pay": _plain(Ledger.describe(deal.cost, "")),
		"get": _plain(Ledger.describe(deal.reward, "")), "need": _plain(Ledger.describe(deal.cost, "")),
		"time": Ledger.duration(int(deal.seconds)), "odds": "%d%%" % roundi(float(deal.odds) * 100.0),
		"options": ". ".join(choices)})


func _due(m: MessageDef, state: GameState) -> bool:
	match m.trigger:
		MessageDef.Trigger.FLAG:
			return state.flags.get(m.flag, false)
		MessageDef.Trigger.LEVEL:
			return state.level() >= m.level
		MessageDef.Trigger.JOB_START:
			return state.contracts.any(func(deal: Dictionary) -> bool:
				return deal.job == m.job and (m.option.is_empty() or str(deal.get("option", "")) == m.option))
	return true


func _recommendable(catalog: Dictionary) -> Array[Job]:
	var out: Array[Job] = []
	for job: Job in catalog.values():
		if not job.contact.is_empty() and job.min_level >= 2:
			out.append(job)
	out.sort_custom(func(a: Job, b: Job) -> bool:
		return a.min_level < b.min_level or (a.min_level == b.min_level and a.id < b.id))
	return out


## A featured offer can explain its missing equipment in Maps.
func _can_recommend(job: Job, state: GameState) -> bool:
	if state.level() < job.min_level:
		return false
	var locked := job.lock(state)
	return locked.is_empty() or (not job.placement_notes.is_empty() and locked.get("tease", false))


static func _job_link(job: Job) -> String:
	if job is AcquireJob and (job as AcquireJob).asset.kind != AssetDef.Kind.VEHICLE:
		return "estate:" + job.id
	return "maps:%s:%s" % [job.place, job.id]


static func _job_label(job: Job) -> String:
	return "View listing" if _job_link(job).begins_with("estate:") else "Open in Maps"


## Seasonal and pop-up events: a heads-up before, and a text when it starts.
func _event_texts(state: GameState, catalog: Dictionary, now: int, fresh: Array[Dictionary]) -> void:
	for occ in calendar.occurrences(now, SOON):
		var e: EventDef = occ.event
		var on := int(occ.start) <= now
		var key := "msg:ev:%s:%s" % [occ.key, "on" if on else "soon"]
		if state.flags.get(key, false):
			continue
		if on:
			state.flags["msg:ev:%s:soon" % occ.key] = true
		var spot := _sale_spot(occ, state, catalog)
		var text := calendar.fill(e.start_text if on else e.soon_text, occ, now)
		_send(state, key, e.contact, text, "maps:" + spot if not spot.is_empty() else "calendar",
			"Open in Maps" if not spot.is_empty() else "Open Calendar", now, fresh)


## A place where the player can sell during the event, if any is open to them.
func _sale_spot(occ: Dictionary, state: GameState, catalog: Dictionary) -> String:
	var where: PackedStringArray = occ.districts
	if where.is_empty():
		return ""
	for job: Job in catalog.values():
		if job is SaleJob and not job.once and calendar.districts.get(job.place, "") in where and job.lock(state).is_empty():
			return job.place
	return ""


## Saves from before the phone: everything already true counts as read, and
## one text explains where texts go now. A new game just starts.
func _seed(state: GameState, catalog: Dictionary, now: int, fresh: Array[Dictionary]) -> void:
	state.flags["msg:seeded"] = true
	if state.rep == 0 and not state.flags.get("done:tut_meet", false):
		return
	for m in messages:
		if _due(m, state):
			state.flags["msg:" + m.id] = true
	for job in _recommendable(catalog):
		if _can_recommend(job, state):
			state.flags["msg:job:" + job.id] = true
	# The catch-up text stands for Lio's current lead too.
	var lead := Guide.current(state, catalog)
	if not lead.is_empty():
		state.flags[lead.flag] = true
	_send(state, "msg:new_phone", "lio", "New phone, same number. When new work comes up, you'll hear it here first.",
		"", "", now, fresh)


## Counts every text that is due as already sent, without sending it, so a
## save that jumps ahead isn't flooded. Lio's current lead still arrives.
func catch_up(state: GameState, catalog: Dictionary) -> void:
	state.flags["msg:seeded"] = true
	for m in messages:
		if _due(m, state):
			state.flags["msg:" + m.id] = true
	for job in _recommendable(catalog):
		if _can_recommend(job, state):
			state.flags["msg:job:" + job.id] = true


## Lio texts her current lead once, when it becomes the lead. Her own pitch
## for the same job would say it twice, so the lead stands in for it.
func _lead(state: GameState, catalog: Dictionary, now: int, fresh: Array[Dictionary]) -> void:
	var lead := Guide.current(state, catalog)
	if lead.is_empty():
		return
	var job: Job = catalog.get(lead.job)
	if job and job.contact == "lio":
		state.flags["msg:job:" + job.id] = true
	if state.flags.get(lead.flag, false):
		return
	if lead.quiet:
		state.flags[lead.flag] = true
	else:
		_send(state, lead.flag, "lio", lead.text, lead.link, lead.link_label, now, fresh)


func _send(state: GameState, key: String, contact: String, text: String, link: String, label: String,
		now: int, fresh: Array[Dictionary]) -> void:
	state.flags[key] = true
	var entry := {"uid": state.take_uid(), "contact": contact, "text": text, "link": link,
		"link_label": label, "at": now, "read": false}
	state.inbox.append(entry)
	fresh.append(entry)


## Forgets event flags long past and keeps the inbox to a sensible length.
func _prune(state: GameState, now: int) -> void:
	for flag: String in state.flags.keys():
		if flag.begins_with("msg:ev:"):
			var at := flag.get_slice("@", 1).get_slice(":", 0)
			if at.is_valid_int() and int(at) < now - 60 * EventCalendar.DAY:
				state.flags.erase(flag)
	while state.inbox.size() > KEEP:
		state.inbox.remove_at(0)


static func _plain(text: String) -> String:
	return text.replace("  /  ", " and ")
