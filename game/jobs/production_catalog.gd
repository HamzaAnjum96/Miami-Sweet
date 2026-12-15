class_name ProductionCatalog
extends RefCounted
## Recipes and equipment available at each owned property.

const RECIPE_PREFIX := "recipe~"
const SETUP_PREFIX := "setup~"
const STATIONS := {"drinks": "Drinks station", "confectionery": "Confectionery bench"}
const STATION_COST := 180
const UPGRADE_COST := 360

var recipes: Dictionary
static var _shared: ProductionCatalog


static func shared() -> ProductionCatalog:
	if _shared == null:
		_shared = ProductionCatalog.new()
		_shared.recipes = Catalog.load_folder("res://data/recipes")
	return _shared


func offers_at(place: String, state: GameState) -> Array[Job]:
	var offers: Array[Job] = []
	var den := state.den_at(place)
	if den.is_empty():
		return offers
	var station := str(den.get("station", ""))
	var batches := maxi(1, int(den.get("batches", 1)))
	for recipe: ProcessJob in recipes.values():
		if not recipe.station.is_empty() and recipe.station != station:
			continue
		var offer := recipe.duplicate() as ProcessJob
		offer.id = "%s%s~%s" % [RECIPE_PREFIX, place, recipe.id]
		offer.place = place
		offer.batches = 1 if recipe.station.is_empty() else batches
		offers.append(offer)
	for next_station: String in STATIONS:
		if next_station != station:
			var setup := _configuration(place, next_station, 1, STATION_COST)
			setup.title = "Fit " + setup.station_title.to_lower()
			setup.verb = "Install station" if station.is_empty() else "Switch station"
			setup.blurb = "This unlocks recipes for this station."
			if not station.is_empty():
				setup.blurb = "This replaces the station and its batch upgrade." if batches > 1 else "This replaces the station at this den."
			offers.append(setup)
	if STATIONS.has(station) and batches == 1:
		var upgrade := _configuration(place, station, 2, UPGRADE_COST)
		upgrade.title = "Larger batches"
		upgrade.verb = "Upgrade equipment"
		upgrade.blurb = "Make twice as much with twice the ingredients."
		offers.append(upgrade)
	return offers


func offer_by_id(id: String, state: GameState) -> Job:
	for offer: Job in offers_at(id.get_slice("~", 1), state):
		if offer.id == id:
			return offer
	return null


## An empty station ID means the recipe can run on a basic bench.
func stations_for_product(item: String, state: GameState) -> Array[String]:
	var stations: Array[String] = []
	for recipe: ProcessJob in recipes.values():
		var products: Dictionary = recipe.reward(state).get("items", {})
		if int(products.get(item, 0)) > 0 and not stations.has(recipe.station):
			stations.append(recipe.station)
	return stations


func reveal_ingredients(state: GameState) -> bool:
	var installed := {}
	for asset in state.assets:
		if int(asset.kind) == AssetDef.Kind.DEN:
			installed[asset.get("station", "")] = true
	var discovered := false
	for recipe: ProcessJob in recipes.values():
		if not installed.has(recipe.station):
			continue
		for item: String in recipe.legal_ingredients:
			if not state.knows_ingredient(item):
				state.flags["ingredient:" + item] = true
				discovered = true
	return discovered


func _configuration(place: String, station: String, batches: int, price: int) -> DenConfigurationJob:
	var offer := DenConfigurationJob.new()
	offer.id = "%s%s~%s~%d" % [SETUP_PREFIX, place, station, batches]
	offer.place = place
	offer.station = station
	offer.station_title = STATIONS[station]
	offer.batches = batches
	offer.price = price
	return offer
