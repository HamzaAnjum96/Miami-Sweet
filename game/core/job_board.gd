class_name JobBoard
extends RefCounted
## What each place offers right now, including requirements it can reveal.

enum Status { READY, RUNNING, AVAILABLE, BLOCKED, LOCKED, IDLE }


static func at(place: String, state: GameState, catalog: Dictionary, now: int, market: TradeMarket = null) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var running := {}
	for contract in state.contracts:
		if contract.place == place:
			var ready := now >= int(contract.due)
			rows.append({"job": SavedJob.for_display(catalog, contract), "contract": contract,
				"status": Status.READY if ready else Status.RUNNING})
			running[contract.job] = true
	var offers: Array[Job] = []
	for job: Job in catalog.values():
		if job.place == place:
			offers.append(job)
	var trades := market if market else TradeMarket.shared()
	var live := trades.offer_at(place, state, now)
	if live:
		offers.append(live)
	var upgrade := trades.upgrade_at(place, state)
	if upgrade:
		offers.append(upgrade)
	offers.append_array(ProductionCatalog.shared().offers_at(place, state))
	for listed in offers:
		# A job that follows an earlier choice shows the terms that choice set.
		var job := listed.current(state)
		var locked := job.lock(state)
		if not locked.is_empty():
			if locked.tease:
				rows.append({"job": job, "status": Status.LOCKED, "reason": locked.reason})
			continue
		var why := job.blocked_reason(state)
		# A job already running here isn't listed again just to say it's busy.
		if not why.is_empty() and running.has(job.id):
			continue
		rows.append({"job": job, "reason": why,
			"status": Status.AVAILABLE if why.is_empty() else Status.BLOCKED})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.status != b.status:
			return a.status < b.status
		# A choice between offers leads, so the pin opens the comparison.
		if a.job.choosable() != b.job.choosable():
			return a.job.choosable()
		var starter: bool = a.job.id.begins_with("tut_")
		if starter != b.job.id.begins_with("tut_"):
			return starter
		return not a.job.market_window.is_empty() and b.job.market_window.is_empty())
	return rows


## The pin state for a place: its most urgent row, or -1 to hide the pin.
static func pin(place: String, state: GameState, catalog: Dictionary, now: int, market: TradeMarket = null) -> int:
	var trades := market if market else TradeMarket.shared()
	var rows := at(place, state, catalog, now, trades)
	if not rows.is_empty():
		return int(rows[0].status)
	var profile := trades.visit(place, state)
	if profile.is_empty():
		return -1
	return Status.IDLE if profile.open else Status.LOCKED
