class_name Guide
extends RefCounted
## Lio's leads. The current lead is the first, in order, that has opened and
## isn't finished. Lio texts it once, the home screen names it, and Maps
## offers it as the next stop once the player finishes the step it pointed at.
## The game never moves the map to it on its own.

const LEADS := "res://data/leads"

static var _leads: Array[LeadDef] = []
static var _city: CityData


static func leads() -> Array[LeadDef]:
	if _leads.is_empty():
		for lead: LeadDef in Catalog.load_folder(LEADS).values():
			_leads.append(lead)
		_leads.sort_custom(func(a: LeadDef, b: LeadDef) -> bool:
			return a.order < b.order or (a.order == b.order and a.id < b.id))
	return _leads


## The current lead as {id, title, text, link, link_label, place, job, flag,
## quiet}, or {} when Lio has nothing to point at.
static func current(state: GameState, catalog: Dictionary) -> Dictionary:
	for lead in leads():
		if is_open(lead, state) and not is_done(lead, state):
			return describe(lead, state, catalog)
	return {}


static func is_open(lead: LeadDef, state: GameState) -> bool:
	if state.rep < lead.min_rep:
		return false
	for need in lead.needs:
		if not Array(need.split("|")).any(func(flag: String) -> bool: return state.flags.get(flag, false)):
			return false
	return true


static func is_done(lead: LeadDef, state: GameState) -> bool:
	for flag in lead.done_flags:
		if state.flags.get(flag, false):
			return true
	if not lead.done_owns.is_empty() and state.owns_def(lead.done_owns):
		return true
	if not lead.done_seen.is_empty() and state.flags.get(seen_flag(lead.done_seen), false):
		return true
	# A lead times out at its reputation, but a chain the player has started
	# stays the lead until it's finished.
	if lead.done_rep > 0 and state.rep >= lead.done_rep and not underway(lead, state):
		return true
	return not lead.jobs.is_empty() and step(lead, state).is_empty()


## A chain the player has started and not finished.
static func underway(lead: LeadDef, state: GameState) -> bool:
	var next := step(lead, state)
	return not next.is_empty() and next != lead.jobs[0]


## The first job in a lead's chain the player hasn't done, or "".
static func step(lead: LeadDef, state: GameState) -> String:
	for job_id in lead.jobs:
		if not state.flags.get("done:" + job_id, false) and not state.flags.get("did:" + job_id, false):
			return job_id
	return ""


## Set when the player looks at a place in Maps.
static func seen_flag(place_id: String) -> String:
	return "seen:" + place_id


static func describe(lead: LeadDef, state: GameState, catalog: Dictionary) -> Dictionary:
	var link := lead.link
	var job_id := ""
	var place_id := ""
	if not lead.jobs.is_empty():
		job_id = step(lead, state)
		var job: Job = catalog.get(job_id)
		if job:
			link = "maps:%s:%s" % [job.place, job.id]
	var parts := link.split(":")
	if parts[0] == "maps" and parts.size() >= 2:
		place_id = parts[1]
		job_id = parts[2] if parts.size() >= 3 else ""
	elif parts[0] == "estate" and parts.size() >= 2:
		job_id = parts[1]
		if catalog.has(job_id):
			place_id = (catalog[job_id] as Job).place
	var place := city().place(place_id) if not place_id.is_empty() else null
	var words := {"place": place.title if place else place_id,
		"job": (catalog[job_id] as Job).title if catalog.has(job_id) else ""}
	var label := lead.link_label
	if label.is_empty():
		label = "Open in Maps" if link.begins_with("maps:") else "Open"
	return {"id": lead.id, "title": lead.title.format(words), "text": lead.text.format(words), "link": link,
		"link_label": label, "place": place_id, "job": job_id, "flag": lead.sent_flag(), "quiet": lead.quiet}


static func city() -> CityData:
	if _city == null:
		_city = load(EventCalendar.CITY) as CityData
	return _city
