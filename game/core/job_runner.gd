class_name JobRunner
extends RefCounted
## The only code that changes GameState for jobs. Each call is one transaction:
## check, apply, save, then announce. It is the same for every kind of job,
## because the differences live in the Job subclasses.

var state: GameState
## Job id -> Job, loaded from data/jobs.
var catalog: Dictionary
var targets: Array[MissionDef]
var events: GameEvents
## Persists the state and returns false if the write failed. The existing
## two-slot, checksummed save from progress.gd plugs in here.
var store: Callable
var dice := RandomNumberGenerator.new()
var messenger := Messenger.shared()
var market: TradeMarket
var production := ProductionCatalog.shared()

const OFFER_CHANGED := "Offer changed. Check the new terms and tap again."


func _init(p_state: GameState, p_catalog: Dictionary, p_events: GameEvents, p_store: Callable,
		p_targets: Array[MissionDef] = [], p_market: TradeMarket = null) -> void:
	state = p_state
	catalog = p_catalog
	events = p_events
	store = p_store
	targets = p_targets
	market = p_market if p_market else TradeMarket.shared()
	# Reattach relocated pins without moving the reserved activity site.
	# Older purchases get their ownership record from the retained catalog.
	for deal in state.contracts:
		var job: Job = catalog.get(deal.job)
		if job is AcquireJob and not deal.has("purchase"):
			deal["purchase"] = (job as AcquireJob).asset.owned_at(ActionContract.site(deal))
		if job and not job.placement_notes.is_empty():
			deal.place = job.place


## Starts a job. Returns "" on success or the reason it can't start.
## A job with options runs on the one asked for, or its first. With the
## offer the player saw, the start goes ahead only on those exact terms.
func start(job_id: String, now: int, option := "", offer: Dictionary = {}) -> String:
	state.clock = now
	var listed: Job = catalog.get(job_id)
	if job_id.begins_with(TradeMarket.PREFIX) or job_id.begins_with(TradeMarket.UPGRADE_PREFIX):
		listed = market.offer_by_id(job_id, state, now)
		if listed == null:
			return OFFER_CHANGED
	elif job_id.begins_with(ProductionCatalog.RECIPE_PREFIX) or job_id.begins_with(ProductionCatalog.SETUP_PREFIX):
		listed = production.offer_by_id(job_id, state)
		if listed == null:
			return OFFER_CHANGED
	if listed == null:
		return "Unknown job"
	var job := listed.pick(state, option)
	if job == null:
		return OFFER_CHANGED if not offer.is_empty() else "That order isn't on offer"
	var locked := job.lock(state)
	if not locked.is_empty():
		return locked.reason
	var deal := job.quote(state)
	if not offer.is_empty() and not Job.same_terms(offer, deal):
		return OFFER_CHANGED
	var why := job.blocked_reason(state, deal)
	if not why.is_empty():
		return why
	var before := state.to_dict()
	var vehicle := state.free_vehicle(job.vehicle) if not job.vehicle.is_empty() else ""
	var contract := ActionContract.start(deal, state.take_uid(), now, vehicle, dice.randi())
	contract["title"] = job.title
	contract["blurb"] = job.blurb
	contract["card_kind"] = job.kind()
	contract["completion_flags"] = job.completion_flags()
	state.pay(contract.cost)
	state.contracts.append(contract)
	if contract.has("market_window"):
		state.trade_windows[ActionContract.site(contract)] = int(contract.market_window.starts)
	var texts := messenger.deliver(state, catalog, now)
	if not _commit(before):
		return "Couldn't save. Nothing was spent."
	_announce(before)
	events.job_started.emit(contract)
	_tell(texts)
	return ""


## Collects a finished job exactly once. Returns the outcome, or {} if not ready.
func settle(uid: String, now: int) -> Dictionary:
	var index := state.contracts.find_custom(func(c: Dictionary) -> bool: return c.uid == uid)
	if index < 0:
		return {}
	var deal: Dictionary = state.contracts[index]
	if now < int(deal.due):
		return {}
	var job := Job.of(catalog, deal)
	var action := int(deal.action)
	var site := ActionContract.site(deal)
	var purchase: Dictionary = deal.get("purchase", {})
	var rng := RandomNumberGenerator.new()
	rng.seed = int(deal.seed)
	# Removed jobs can still pay the frozen terms. Old property purchases
	# without an ownership record return their cost instead.
	var outcome := job.resolve(deal, rng) if job else {"result": "clean", "gain": deal.reward, "rep": int(deal.rep)}
	if action == ActionContract.Kind.ACQUISITION and purchase.is_empty():
		outcome = {"result": "refunded", "gain": deal.cost, "rep": 0}
	if action == ActionContract.Kind.DEN_CONFIGURATION and not state.owns_den_at(site):
		outcome = {"result": "refunded", "gain": deal.cost, "rep": 0}
	state.clock = now
	var before := state.to_dict()
	state.contracts.remove_at(index)
	state.receive(outcome.gain)
	state.lose(outcome.get("loss", {}))
	state.rep += int(outcome.rep)
	if action == ActionContract.Kind.ACQUISITION and outcome.result == "clean":
		state.receive_asset(purchase)
	if outcome.result != "refunded":
		var flags: Dictionary = deal.get("completion_flags", {})
		if not deal.has("completion_flags") and job:
			flags = job.completion_flags()
		for flag: String in flags:
			if flags[flag]:
				state.flags[flag] = true
			else:
				state.flags.erase(flag)
	state.receipt = Ledger.receipt(SavedJob.for_display(catalog, deal), outcome)
	var sold: Dictionary = {}
	var produced: Dictionary = {}
	if outcome.result == "clean":
		if action == ActionContract.Kind.SALE:
			sold = deal.cost.get("items", {})
			var scope := str(deal.get("selling_scope", ""))
			if not scope.is_empty() and not sold.is_empty():
				state.selling_reputation[scope] = state.selling_rep(scope) + int(deal.get("selling_rep_gain", 0))
			var customer := str(deal.get("customer", ""))
			if not customer.is_empty() and not sold.is_empty():
				state.customer_loyalty[customer] = state.customer_loyalty.get(customer, 0) + 1
		elif action == ActionContract.Kind.PRODUCTION:
			produced = outcome.gain.get("items", {})
		elif action == ActionContract.Kind.ROUTE_UPGRADE:
			state.trade_capacity[site] = maxi(state.trade_capacity.get(site, 1), int(outcome.gain.route_capacity))
		elif action == ActionContract.Kind.DEN_CONFIGURATION:
			var den := state.den_at(site)
			var configuration: Dictionary = outcome.gain.den_configuration
			den["station"] = configuration.station
			den["batches"] = int(configuration.batches)
	_advance_targets(sold, produced)
	market.reveal_ingredients(state, now)
	production.reveal_ingredients(state)
	var texts := messenger.deliver(state, catalog, now)
	if not _commit(before):
		return {}
	_announce(before)
	events.job_settled.emit(deal, outcome)
	_tell(texts)
	return outcome


## Learns one rank of a perk. Returns "" or why not.
func learn(perk_id: String) -> String:
	var perk: PerkDef = state.inventory.perks.get(perk_id)
	if perk == null:
		return "Unknown perk"
	var why := perk.blocked_reason(state)
	if not why.is_empty():
		return why
	var before := state.to_dict()
	state.perks[perk_id] = state.rank(perk_id) + 1
	state.perk_points_spent += perk.cost
	state.receipt = "Learned %s %d/%d" % [perk.title, state.rank(perk_id), perk.max_rank]
	var texts := messenger.deliver(state, catalog, state.clock)
	if not _commit(before):
		return "Couldn't save. Nothing was spent."
	events.perk_learned.emit(perk_id, state.rank(perk_id))
	_tell(texts)
	return ""


## Delivers texts that are due with nothing else happening: the first text
## of a new game, or an event starting. Saves only if something arrived.
func tick(now: int) -> Array[Dictionary]:
	state.clock = now
	var before := state.to_dict()
	var completed := _advance_targets({}, {})
	var discovered := market.reveal_ingredients(state, now)
	if production.reveal_ingredients(state):
		discovered = true
	var texts := messenger.deliver(state, catalog, now)
	if (texts.is_empty() and not completed and not discovered) or not _commit(before):
		return []
	if completed:
		_announce(before)
	_tell(texts)
	return texts


## Progress and bonuses share the same save as the trade that earned them.
func _advance_targets(sold: Dictionary, produced: Dictionary) -> bool:
	var completed := false
	var level := state.level()
	for target in targets:
		if level < target.min_level or target.complete(state):
			continue
		if target.measure != MissionDef.Measure.HELD:
			var additions := sold if target.measure == MissionDef.Measure.SOLD else produced
			if additions.is_empty():
				continue
			var progress: Dictionary = state.target_progress.get(target.id, {})
			for item: String in target.items:
				if additions.has(item):
					progress[item] = mini(int(progress.get(item, 0)) + int(additions[item]), target.items[item])
			if not progress.is_empty():
				state.target_progress[target.id] = progress
		if not target.items.keys().all(func(item: String) -> bool: return target.amount(state, item) >= target.items[item]):
			continue
		state.flags[target.completion_flag()] = true
		state.target_progress.erase(target.id)
		state.cash += target.cash_bonus
		var receipt := "Target complete: %s (+$%d)" % [target.title, target.cash_bonus]
		state.receipt = receipt if state.receipt.is_empty() else state.receipt + "  ·  " + receipt
		completed = true
	return completed


## Marks a contact's texts as read.
func mark_read(contact: String) -> void:
	if Messenger.unread(state, contact) == 0:
		return
	var before := state.to_dict()
	for text in state.inbox:
		if text.contact == contact:
			text.read = true
	_commit(before)


func _tell(texts: Array[Dictionary]) -> void:
	if not texts.is_empty():
		events.messages_arrived.emit(texts)


func _commit(before: Dictionary) -> bool:
	state.revision += 1
	if store.call(state):
		return true
	state.restore(before)
	return false


## Tells listeners what changed so the motion layer can play it.
func _announce(before: Dictionary) -> void:
	if int(before.cash) != state.cash:
		events.cash_changed.emit(int(before.cash), state.cash)
	var items := {}
	for item: String in before.stock:
		items[item] = true
	for item: String in state.stock:
		items[item] = true
	for item: String in items:
		var was := int(before.stock.get(item, 0))
		if was != state.count(item):
			events.stock_changed.emit(item, was, state.count(item))
	if state.assets.size() > before.assets.size():
		for asset in state.assets.slice(before.assets.size()):
			events.asset_added.emit(asset)
	var old_level := GameState.new()
	old_level.rep = int(before.rep)
	if state.level() > old_level.level():
		events.level_up.emit(state.level())
