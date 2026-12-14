@abstract
class_name Job
extends Resource
## Every activity on the map is a Job. It quotes what you pay, what you get
## and how long it takes. You commit, wait, then collect.
## Each kind of job fills in its own rules by overriding the hooks below.
## Cards, timers, saving and collect-once are shared and live elsewhere.

@export var id := ""
@export var title := ""
@export_multiline var blurb := ""
## Point of interest on the city map that offers this job.
@export var place := ""
## Paces optional recommendations and orders existing listings.
@export var min_level := 1
@export var seconds := 15
@export var rep := 5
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
## Level design handoff for offers whose pins can be moved.
@export_multiline var placement_notes := ""
## Alternative terms for the same job, e.g. two receiving spots at one hotel.
## The player picks one when starting. The first is the default, also for
## contracts saved before the job had options, so the job's own terms
## should match it.
@export var options: Array[JobOption] = []
## A job whose saved choice picks this job's option instead of the player,
## e.g. a refill that follows the receiving spot of the first delivery.
## Options are matched by id.
@export var follows := ""

## The option this copy runs on. Only copies made by variant() have one.
var option_id := ""
## Set by the market for an offer with a fixed acceptance window.
var market_window: Dictionary = {}

const TERMS := ["job", "place", "site", "action", "cost", "reward", "rep", "seconds", "odds", "vehicle_type", "purchase",
	"selling_scope", "selling_rep_gain", "customer", "market_window"]
const LOCATION_BUSY := "Work is already active here"


## Card kicker, for example "PICKUP" or "SALE".
@abstract func kind() -> String


@abstract func action_type() -> ActionContract.Kind


## Button text on the job card.
func action() -> String:
	if not verb.is_empty():
		return verb
	return {"MEETING": "Meet", "WORK": "Start work", "PICKUP": "Start pickup", "SALE": "Start sale", "DROP": "Start drop",
		"DEN": "Start den work", "BUY": "Buy"}.get(kind(), "Start")


## What the player is promised if the job comes off.
@abstract func reward(state: GameState) -> Dictionary


## What the player pays when the job starts. Default: only their time.
func cost(_state: GameState) -> Dictionary:
	return {}


## Chance of a clean result for activities with a variable outcome.
func odds(_state: GameState) -> float:
	return 1.0


## What is actually paid when the timer ends.
func resolve(contract: Dictionary, _rng: RandomNumberGenerator) -> Dictionary:
	return {"result": "clean", "gain": contract.reward, "rep": int(contract.rep)}


## Flags are frozen when an offer starts. A false value clears a prior choice.
func completion_flags() -> Dictionary:
	# Every catalog job leaves a did: flag, so Lio's leads can follow repeatable
	# work. Rotating offers carry their time window in the ID, so they leave none.
	var changes := {} if id.contains("~") else {"did:" + id: true}
	if once:
		changes["done:" + id] = true
	if not option_id.is_empty() and follows.is_empty():
		for option in options:
			changes[choice_flag(id, option.id)] = option.id == option_id
		changes[choice_flag(id, option_id)] = true
	return changes


## Den jobs may reserve a room at a different place from their public pin.
func work_site(_state: GameState) -> String:
	return place


## Why the job isn't on offer, and whether the map shows it as a teaser.
## An empty result means the job is unlocked.
func lock(state: GameState) -> Dictionary:
	if once and state.flags.get("done:" + id, false):
		return {"reason": "Done", "tease": false}
	for gate in requirements:
		if not gate.tease and not gate.is_met(state):
			return {"reason": gate.reason(), "tease": false}
	for gate in requirements:
		if gate.tease and not gate.is_met(state):
			return {"reason": gate.reason(), "tease": true}
	if action_type() == ActionContract.Kind.PRODUCTION and not state.owns_den_at(work_site(state)):
		return {"reason": "Own this den first", "tease": true}
	if not vehicle.is_empty() and not state.owns_vehicle(vehicle):
		return {"reason": "Needs a %s" % vehicle, "tease": true}
	return {}


## Can it start right now? "" means go.
func blocked_reason(state: GameState, terms: Dictionary = {}) -> String:
	if choosable():
		# A choice is open if any option can start. Otherwise the first says what it needs.
		var first := ""
		for option in options:
			var why := variant(option.id).blocked_reason(state)
			if why.is_empty():
				return ""
			if first.is_empty():
				first = why
		return first
	if once and state.contracts.any(func(deal: Dictionary) -> bool: return deal.job == id):
		return "This job is already running"
	if state.active_at(work_site(state)) > 0:
		return LOCATION_BUSY
	if not vehicle.is_empty() and state.free_vehicle(vehicle).is_empty():
		return "Your %s is out on a job" % vehicle
	if terms.is_empty():
		terms = quote(state)
	var missing := Ledger.shortfall(state, terms.cost)
	if not missing.is_empty():
		return missing
	var short := state.inventory.shortage(state, terms.cost, terms.reward)
	if short > 0:
		return "No room · needs %d more block%s" % [short, "" if short == 1 else "s"]
	return ""


## The deal on the card. It is frozen into the contract when the job starts,
## so a later balance change, or an event ending, never alters what the
## player accepted. An event can raise a sale's price and cut the time; the
## quote then also carries the event ids and the usual figures.
func quote(state: GameState) -> Dictionary:
	var deal := {"job": id, "place": place, "site": work_site(state), "action": action_type(),
		"revision": state.revision, "seconds": seconds, "rep": rep, "vehicle_type": vehicle,
		"cost": cost(state), "reward": reward(state), "odds": odds(state)}
	if not option_id.is_empty():
		deal["option"] = option_id
	if not market_window.is_empty():
		deal["market_window"] = market_window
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


# ------------------------------------------------------------------ options

## The story flag that records which option a job settled on.
static func choice_flag(job_id: String, option: String) -> String:
	return "option:%s:%s" % [job_id, option]


## The copy of a catalog job that a contract runs on, or null if the job has
## left the data.
static func of(catalog: Dictionary, deal: Dictionary) -> Job:
	var job: Job = catalog.get(deal.job)
	return job.for_deal(deal) if job else null


## True if an offer the player saw still has the live terms.
static func same_terms(offer: Dictionary, deal: Dictionary) -> bool:
	if offer.has("revision") and int(offer.revision) != int(deal.revision):
		return false
	if str(offer.get("option", deal.get("option", ""))) != str(deal.get("option", "")):
		return false
	for field: String in TERMS:
		if offer.get(field) != deal.get(field):
			return false
	return true


## True for a job whose terms the player picks from its options.
func choosable() -> bool:
	return not options.is_empty() and follows.is_empty() and option_id.is_empty()


func find_option(wanted: String) -> JobOption:
	for option in options:
		if option.id == wanted:
			return option
	return null


## This job on one option's terms, or null if it has no such option.
func variant(wanted: String) -> Job:
	var option := find_option(wanted)
	if option == null:
		return null
	var copy: Job = duplicate()
	copy.market_window = market_window
	copy.option_id = option.id
	copy.apply_option(option)
	return copy


## Copies an option's terms onto this job. Kinds with terms of their own add them.
func apply_option(option: JobOption) -> void:
	if not option.title.is_empty():
		title = option.title
	if not option.blurb.is_empty():
		blurb = option.blurb
	if option.seconds > 0:
		seconds = option.seconds


## The job as this save offers it. One that follows another job's choice
## takes the matching option, or its first until that choice is made.
func current(state: GameState) -> Job:
	if follows.is_empty() or options.is_empty() or not option_id.is_empty():
		return self
	for option in options:
		if state.flags.get(choice_flag(follows, option.id), false):
			return variant(option.id)
	return variant(options[0].id)


## The copy that starts for a requested option ("" asks for the default), or
## null if that option isn't on offer.
func pick(state: GameState, wanted := "") -> Job:
	if options.is_empty() or not option_id.is_empty():
		return self if wanted.is_empty() or wanted == option_id else null
	if not follows.is_empty():
		var offered := current(state)
		return offered if wanted.is_empty() or wanted == offered.option_id else null
	return variant(options[0].id if wanted.is_empty() else wanted)


## The copy a contract runs on. Contracts from before the job had options
## ran on its first.
func for_deal(deal: Dictionary) -> Job:
	if options.is_empty() or not option_id.is_empty():
		return self
	var copy := variant(str(deal.get("option", options[0].id)))
	return copy if copy else self
