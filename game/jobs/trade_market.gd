class_name TradeMarket
extends RefCounted
## The current offer can be recreated from the place and clock after reload.

const PREFIX := "trade~"
const UPGRADE_PREFIX := "route~"
var locations: Dictionary = {}
static var _shared: TradeMarket


static func shared() -> TradeMarket:
	if _shared == null:
		_shared = TradeMarket.new()
		var city: CityData = load("res://data/city/miami.tres")
		for location: TradeLocation in Catalog.load_folder("res://data/trade").values():
			if city.place(location.id):
				_shared.locations[location.id] = location
	return _shared


func window_end(place: String, now: int) -> int:
	var location: TradeLocation = locations.get(place)
	if location == null or location.offers.is_empty():
		return -1
	var period := maxi(1, location.refresh_seconds)
	return now - posmod(now, period) + period


func visit(place: String, state: GameState) -> Dictionary:
	var location: TradeLocation = locations.get(place)
	if location == null:
		return {}
	var open := location.can_trade(state)
	var greeting := location.trade_greeting if open and not location.trade_greeting.is_empty() else location.public_greeting
	return {"open": open, "greeting": greeting}


func offer_at(place: String, state: GameState, now: int) -> Job:
	var location: TradeLocation = locations.get(place)
	if location == null or location.offers.is_empty() or not location.can_trade(state):
		return null
	var period := maxi(1, location.refresh_seconds)
	var window := now - posmod(now, period)
	if state.trade_windows.get(place, -1) >= window:
		return null
	var offset := posmod(floori(float(window) / period) + place.hash(), location.offers.size())
	for n in location.offers.size():
		var template := location.offers[(offset + n) % location.offers.size()]
		if not (template is SaleJob or template is PickupJob):
			continue
		var offer := template.duplicate() as Job
		offer.id = "%s%s~%d~%s" % [PREFIX, place, window, template.id]
		offer.place = place
		offer.once = false
		offer.market_window = {"starts": window, "ends": window + period}
		_configure_offer(offer, location, state)
		if offer.lock(state).is_empty():
			return offer
	return null


func upgrade_at(place: String, state: GameState) -> RouteUpgradeJob:
	var location: TradeLocation = locations.get(place)
	var level := maxi(1, state.trade_capacity.get(place, 1))
	if location == null or level > location.route_upgrade_costs.size() or not location.can_trade(state):
		return null
	var upgrade := RouteUpgradeJob.new()
	upgrade.id = "%s%s~%d" % [UPGRADE_PREFIX, place, level + 1]
	upgrade.place = place
	upgrade.title = "Route capacity"
	upgrade.blurb = "Future lots include more stock at the same price per unit."
	upgrade.price = location.route_upgrade_costs[level - 1]
	upgrade.capacity = level + 1
	return upgrade


func offer_by_id(id: String, state: GameState, now: int) -> Job:
	var place := id.get_slice("~", 1)
	var current: Job = upgrade_at(place, state) if id.begins_with(UPGRADE_PREFIX) else offer_at(place, state, now)
	return current if current and current.id == id else null


## Recipe discovery can use the same ingredient flags as buyer orders.
func reveal_ingredients(state: GameState, now: int) -> bool:
	var changed := false
	for place: String in locations:
		var sale := offer_at(place, state, now) as SaleJob
		if sale and not sale.reveals_ingredient.is_empty() and not state.knows_ingredient(sale.reveals_ingredient):
			state.flags["ingredient:" + sale.reveals_ingredient] = true
			changed = true
	return changed


func _configure_offer(offer: Job, location: TradeLocation, state: GameState) -> void:
	var capacity := maxi(1, int(state.trade_capacity.get(location.id, 1)))
	if offer is SaleJob:
		var sale := offer as SaleJob
		sale.selling_scope = location.scope()
		sale.customer = location.id
		sale.amount *= capacity
		if not sale.order_items.is_empty():
			sale.order_items = sale.order_items.duplicate()
			for item: String in sale.order_items:
				sale.order_items[item] *= capacity
			sale.order_price *= capacity
	elif offer is PickupJob:
		var pickup := offer as PickupJob
		pickup.amount *= capacity
		pickup.price *= capacity
