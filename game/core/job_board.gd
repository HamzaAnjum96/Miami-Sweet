class_name JobBoard
extends RefCounted
## What each place offers right now, including requirements it can reveal.

enum Status { READY, RUNNING, AVAILABLE, BLOCKED, LOCKED }


static func at(place: String, state: GameState, catalog: Dictionary, now: int) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var running := {}
	for contract in state.contracts:
		if contract.place == place and catalog.has(contract.job):
			var ready := now >= int(contract.due)
			rows.append({"job": Job.of(catalog, contract), "contract": contract,
				"status": Status.READY if ready else Status.RUNNING})
			running[contract.job] = true
	for listed: Job in catalog.values():
		if listed.place != place:
			continue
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
		# Keep starter offers easy to find among equally available jobs.
		return a.job.id.begins_with("tut_") and not b.job.id.begins_with("tut_"))
	return rows


## The pin state for a place: its most urgent row, or -1 to hide the pin.
static func pin(place: String, state: GameState, catalog: Dictionary, now: int) -> int:
	var rows := at(place, state, catalog, now)
	return -1 if rows.is_empty() else int(rows[0].status)
