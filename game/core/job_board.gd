class_name JobBoard
extends RefCounted
## What each place on the map offers this player right now. Missions appear
## as your level allows: the next level's jobs show as locked teasers, later
## ones stay hidden, and story jobs appear only when their turn comes.

enum Status { READY, AVAILABLE, RUNNING, BLOCKED, LOCKED }
## Until the first sale, the map shows only the next tutorial step.
const TUTORIAL_DONE := "done:tut_sale"


static func at(place: String, state: GameState, catalog: Dictionary, now: int) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var teasers: bool = state.flags.get(TUTORIAL_DONE, false)
	var running := {}
	for contract in state.contracts:
		if contract.place == place and catalog.has(contract.job):
			var ready := now >= int(contract.due)
			rows.append({"job": catalog[contract.job], "contract": contract,
				"status": Status.READY if ready else Status.RUNNING})
			running[contract.job] = true
	for job: Job in catalog.values():
		if job.place != place:
			continue
		var locked := job.lock(state)
		if not locked.is_empty():
			if locked.tease and teasers:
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
		# A playable story step should lead over another job with the same status.
		return a.job.mission != null and b.job.mission == null)
	return rows


## The pin state for a place: its most urgent row, or -1 to hide the pin.
static func pin(place: String, state: GameState, catalog: Dictionary, now: int) -> int:
	var rows := at(place, state, catalog, now)
	return -1 if rows.is_empty() else int(rows[0].status)
