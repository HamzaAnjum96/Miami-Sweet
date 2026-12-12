@abstract
class_name Job
extends Resource
## Every activity on the map is a Job. It quotes what you pay, what you get
## and how long it takes. You commit, wait, then collect.
## Each kind of job fills in its own rules by overriding the hooks below.
## Cards, timers, saving and collect-once are shared and live elsewhere.

enum Slot { STREET, DEN, BACKGROUND }

@export var id := ""
@export var title := ""
@export_multiline var blurb := ""
## Point of interest on the city map that offers this job.
@export var place := ""
@export var min_level := 1
@export var seconds := 15
@export var rep := 5
@export var slot := Slot.STREET
## Vehicle type the job borrows while it runs ("car", "van"), or empty.
@export var vehicle := ""
@export var requirements: Array[Requirement] = []
## Story beats run once, then leave the board.
@export var once := false
## Button text on the card, e.g. "Meet Lio". Empty uses the kind's usual verb.
@export var verb := ""
## Who texts to recommend this job when it opens up (a contact id), and
## what they say. {place}, {pay}, {get}, {need}, {time} and {odds} are
## filled in. Empty contact: no text.
@export var contact := ""
@export_multiline var pitch := ""
## Optional story membership. Mission steps use the original one-time job flags.
@export var mission: MissionDef
## Level design handoff for jobs using a temporary pin. This is editor-only copy.
@export_multiline var placement_notes := ""


## Card kicker: "PICKUP", "SALE", "STEAL"...
@abstract func kind() -> String


## Button text on the job card.
func action() -> String:
	if not verb.is_empty():
		return verb
	return {"MEETING": "Meet", "PICKUP": "Start pickup", "SALE": "Start sale", "DROP": "Start drop",
		"STEAL": "Take the job", "ATTACK": "Take the job", "DEN": "Start den work", "BUY": "Buy"}.get(kind(), "Start")


## What the player is promised if the job comes off.
@abstract func reward(state: GameState) -> Dictionary


## What the player pays when the job starts. Default: only their time.
func cost(_state: GameState) -> Dictionary:
	return {}


## Chance of a clean result. Only street jobs gamble.
func odds(_state: GameState) -> float:
	return 1.0


## What is actually paid when the timer ends. Street jobs roll for it.
func resolve(contract: Dictionary, _rng: RandomNumberGenerator) -> Dictionary:
	return {"result": "clean", "gain": contract.reward, "rep": int(contract.rep)}


## Effects beyond cash and stock: story flags, new assets, rival pressure.
func after_settle(_state: GameState, _contract: Dictionary, _outcome: Dictionary) -> void:
	pass


## Den jobs may reserve a room at a different place from their public pin.
func work_site(_state: GameState) -> String:
	return place


## Why the job isn't on offer, and whether the map shows it as a teaser.
## An empty result means the job is unlocked.
func lock(state: GameState) -> Dictionary:
	if once and state.flags.get("done:" + id, false):
		return {"reason": "Done", "tease": false}
	if mission:
		var step := mission.step_index(id)
		if step < 0:
			return {"reason": "Mission step unavailable", "tease": false}
		if not state.flags.get("done:tut_sale", false):
			return {"reason": "Finish your first sale", "tease": false}
		if step > 0 and not state.flags.get("done:" + mission.steps[step - 1], false):
			return {"reason": "Complete the previous mission step", "tease": false}
	for gate in requirements:
		if not gate.tease and not gate.is_met(state):
			return {"reason": gate.reason(), "tease": false}
	if state.level() < min_level:
		return {"reason": "Reach level %d" % min_level, "tease": state.level() + 1 >= min_level}
	for gate in requirements:
		if gate.tease and not gate.is_met(state):
			return {"reason": gate.reason(), "tease": true}
	if slot == Slot.DEN and state.capacity(Slot.DEN, work_site(state)) == 0:
		return {"reason": "Own this den first", "tease": true}
	if not vehicle.is_empty() and not state.owns_vehicle(vehicle):
		return {"reason": "Needs a %s" % vehicle, "tease": true}
	return {}


## Can it start right now? "" means go.
func blocked_reason(state: GameState) -> String:
	if once and state.contracts.any(func(deal: Dictionary) -> bool: return deal.job == id):
		return "This job is already running"
	var site := work_site(state)
	if state.used(slot, site) >= state.capacity(slot, site):
		match slot:
			Slot.STREET: return "You're already on a job"
			Slot.DEN: return "Every slot in this den is busy"
		return "Finish the current purchase first"
	if not vehicle.is_empty() and state.free_vehicle(vehicle).is_empty():
		return "Your %s is out on a job" % vehicle
	var missing := Ledger.shortfall(state, cost(state))
	if not missing.is_empty():
		return missing
	var short := state.inventory.shortage(state, cost(state), reward(state))
	if short > 0:
		return "No room · needs %d more block%s" % [short, "" if short == 1 else "s"]
	return ""


## The deal on the card. It is frozen into the contract when the job starts,
## so a later balance change, or an event ending, never alters what the
## player accepted. An event can raise a sale's price and cut the time; the
## quote then also carries the event ids and the usual figures.
func quote(state: GameState) -> Dictionary:
	var deal := {"job": id, "place": place, "slot": slot, "seconds": seconds, "rep": rep,
		"cost": cost(state), "reward": reward(state), "odds": odds(state)}
	var boost := EventCalendar.shared().boost(self, state)
	if boost.is_empty():
		return deal
	var usual_cash := int(deal.reward.get("cash", 0))
	deal.seconds = roundi(seconds * (1.0 - float(boost.cut)))
	if usual_cash > 0 and float(boost.price) > 0.0:
		var reward_now: Dictionary = deal.reward.duplicate(true)
		reward_now.cash = roundi(usual_cash * (1.0 + float(boost.price)))
		deal.reward = reward_now
	deal["events"] = boost.events
	deal["usual"] = {"seconds": seconds, "cash": usual_cash}
	return deal
