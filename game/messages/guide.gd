class_name Guide
extends RefCounted
## Lio's leads. The current lead is the first, in order, that has opened and
## isn't finished. Lio texts it once and the home screen names it. Maps marks
## the current tutorial stop on the city, where the player can tap it.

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
## quiet, opening}, or {} when Lio has nothing to point at.
static func current(state: GameState, catalog: Dictionary) -> Dictionary:
	for lead in leads():
		if is_open(lead, state) and not is_done(lead, state):
			return describe(lead, state, catalog)
	return {}


static func is_open(lead: LeadDef, state: GameState) -> bool:
	if state.rep < lead.min_rep:
		return false
	for need in lead.needs:
		if not Array(need.split("|")).any(func(flag: String) -> bool: return condition_met(state, flag)):
			return false
	return true


static func is_done(lead: LeadDef, state: GameState) -> bool:
	for flag in lead.done_flags:
		if condition_met(state, flag):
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


## Most lead conditions are story flags. The opening follows live stock and
## actual sales so trading at a different shop counts the same.
static func condition_met(state: GameState, condition: String) -> bool:
	match condition:
		"sold_stock":
			return state.has_sold_stock()
		"stock_to_sell":
			return state.count("baggie") > 0 or state.contracts.any(_personal_sale)
	return state.flags.get(condition, false)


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
		"link_label": label, "place": place_id, "job": job_id, "flag": lead.sent_flag(), "quiet": lead.quiet,
		"opening": lead.opening}


## Resolve the map cue against the actual job or stock already in flight.
## Keep the lead's text and sent flag tied to the same opening milestone.
static func opening_stop(lead: Dictionary, state: GameState, catalog: Dictionary, market: TradeMarket,
		now: int) -> Dictionary:
	if not lead.get("opening", false):
		return {}
	var job: Job = catalog.get(lead.job)
	if job == null:
		return lead
	var kind := job.action_type()
	var pending := _pending_opening_job(state, job.id, kind)
	if not pending.is_empty():
		return _place_opening_stop(lead, str(pending.place), str(pending.job),
			str(pending.get("title", job.title)), str(pending.uid))
	if kind not in [ActionContract.Kind.PICKUP, ActionContract.Kind.SALE] or _available(job, state):
		return lead
	var alternative := _available_trade(state, catalog, market, now, kind)
	if alternative == null and kind == ActionContract.Kind.SALE:
		pending = _pending_opening_job(state, "", ActionContract.Kind.PICKUP)
		if not pending.is_empty():
			return _place_opening_stop(lead, str(pending.place), str(pending.job),
				str(pending.get("title", "Collect sugar")), str(pending.uid))
		alternative = _available_trade(state, catalog, market, now, ActionContract.Kind.PICKUP)
	if alternative:
		return _place_opening_stop(lead, alternative.place, alternative.id, alternative.title)
	var pickup: Job = job if kind == ActionContract.Kind.PICKUP else catalog.get("pier_pickup")
	var recovery: Job = catalog.get("lio_catch_up")
	if pickup and recovery and state.cash < int(pickup.cost(state).get("cash", 0)):
		pending = _pending_opening_job(state, recovery.id, recovery.action_type())
		if not pending.is_empty():
			return _place_opening_stop(lead, str(pending.place), recovery.id, recovery.title, str(pending.uid))
		if _available(recovery, state):
			return _place_opening_stop(lead, recovery.place, recovery.id, recovery.title)
	return lead


static func _pending_opening_job(state: GameState, job_id: String, kind: ActionContract.Kind) -> Dictionary:
	var pending := {}
	for deal in state.contracts:
		var pickup := int(deal.action) == ActionContract.Kind.PICKUP and int(deal.reward.get("items", {}).get("baggie", 0)) > 0
		var matches: bool = (deal.job == job_id or (kind == ActionContract.Kind.PICKUP and pickup)
			or (kind == ActionContract.Kind.SALE and _personal_sale(deal)))
		if matches and (pending.is_empty() or int(deal.due) < int(pending.due)):
			pending = deal
	return pending


static func _personal_sale(deal: Dictionary) -> bool:
	return (int(deal.action) == ActionContract.Kind.SALE and int(deal.reward.get("cash", 0)) > 0
		and not deal.cost.get("items", {}).is_empty())


static func _available_trade(state: GameState, catalog: Dictionary, market: TradeMarket,
		now: int, kind: ActionContract.Kind) -> Job:
	var offers: Array[Job] = []
	offers.assign(catalog.values())
	for place: String in market.locations:
		var offer := market.offer_at(place, state, now)
		if offer:
			offers.append(offer)
	for offer in offers:
		var job := offer.current(state)
		if job.once or job.action_type() != kind or not city().place(job.place):
			continue
		if kind == ActionContract.Kind.PICKUP and int(job.reward(state).get("items", {}).get("baggie", 0)) <= 0:
			continue
		if _available(job, state):
			return job
	return null


static func _available(job: Job, state: GameState) -> bool:
	return job.lock(state).is_empty() and job.blocked_reason(state).is_empty()


static func _place_opening_stop(lead: Dictionary, place: String, job: String, title: String, uid := "") -> Dictionary:
	var path := "maps:%s:%s" % [place, job]
	if not uid.is_empty():
		path += ":" + uid
	return lead.merged({"place": place, "job": job, "title": title, "uid": uid, "link": path}, true)


static func city() -> CityData:
	if _city == null:
		_city = load(EventCalendar.CITY) as CityData
	return _city
