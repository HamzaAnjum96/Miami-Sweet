class_name GameState
extends RefCounted
## Everything that is saved: plain data plus small helpers with no game rules.

const VERSION := 4
## Rep needed for each level; index 0 is level 1. Prototype values.
const LEVELS: Array[int] = [0, 30, 90, 200, 400, 700, 1100, 1700, 2500, 3600]

var revision := 0
var cash := 0
## Street reputation. The older level display and guide pacing derive from it.
var rep := 0
## Network or independent business ID -> selling reputation.
var selling_reputation: Dictionary[String, int] = {}
## Store ID -> collected sales, and most recent claimed rotation.
var customer_loyalty: Dictionary[String, int] = {}
var trade_windows: Dictionary[String, int] = {}
## Route investment can increase the quantities offered at one location.
var trade_capacity: Dictionary[String, int] = {}
var stock: Dictionary[String, int] = {}
## Owned dens, garages and vehicles: {uid, def, kind, capacity, vehicle_type, place}.
var assets: Array[Dictionary] = []
## Running jobs: a frozen quote plus uid, started, due, vehicle and seed.
var contracts: Array[Dictionary] = []
## Story flags: "done:<job>", "option:<job>:<option>", "target:<id>", "msg:<text>"...
var flags: Dictionary[String, bool] = {}
## Target id -> collected quantities by item. Held targets use live stock.
var target_progress: Dictionary = {}
## Perk id -> rank learned.
var perks: Dictionary[String, int] = {}
var perk_points_spent := 0
var next_uid := 1
var receipt := ""
## Texts on the phone: {uid, contact, text, link, link_label, at, read}.
var inbox: Array[Dictionary] = []
## Unix time of the action being processed. Set by JobRunner; not saved.
var clock := 0
## The block grid's rules (items, perks, den bonuses from data/). Not saved.
var inventory: Inventory = Inventory.shared()


func level() -> int:
	var result := 1
	for i in range(1, LEVELS.size()):
		if rep >= LEVELS[i]:
			result = i + 1
	return result


func count(item: String) -> int:
	return stock.get(item, 0)


func selling_rep(scope: String) -> int:
	return selling_reputation.get(scope, 0)


func knows_ingredient(item: String) -> bool:
	return flags.get("ingredient:" + item, false)


## Customer loyalty counts completed stock sales. Keep recognition of sales
## in saves from before loyalty was recorded.
func has_sold_stock() -> bool:
	return (flags.get("did:arcade_sale", false) or flags.get("done:tut_sale", false)
		or customer_loyalty.values().any(func(sales: int) -> bool: return sales > 0))


## Live events open after the first independent sale or enough street reputation.
func events_available() -> bool:
	return rep >= LEVELS[1] or has_sold_stock()


## One perk point for every level after the first, minus what's spent.
func perk_points() -> int:
	return maxi(0, level() - 1 - perk_points_spent)


func rank(perk_id: String) -> int:
	return perks.get(perk_id, 0)


func pay(bundle: Dictionary) -> void:
	_apply(bundle, -1)


func receive(bundle: Dictionary) -> void:
	_apply(bundle, 1)


## Fines never take the wallet below zero.
func lose(bundle: Dictionary) -> void:
	cash = maxi(0, cash - int(bundle.get("cash", 0)))


func _apply(bundle: Dictionary, direction: int) -> void:
	cash += direction * int(bundle.get("cash", 0))
	var items: Dictionary = bundle.get("items", {})
	for item: String in items:
		stock[item] = count(item) + direction * int(items[item])


func owns_den_at(place: String) -> bool:
	return not den_at(place).is_empty()


func den_at(place: String) -> Dictionary:
	for asset in assets:
		if int(asset.kind) == AssetDef.Kind.DEN and asset.place == place:
			return asset
	return {}


## Ready actions still hold their location until collection is saved.
func active_at(place: String) -> int:
	var n := 0
	for c in contracts:
		if ActionContract.site(c) == place:
			n += 1
	return n


func free_bays() -> int:
	var bays := 0
	var parked := 0
	for a in assets:
		if int(a.kind) == AssetDef.Kind.GARAGE:
			bays += int(a.capacity)
		elif int(a.kind) == AssetDef.Kind.VEHICLE:
			parked += 1
	for contract in contracts:
		var purchase: Dictionary = contract.get("purchase", {})
		if int(purchase.get("kind", -1)) == AssetDef.Kind.VEHICLE:
			parked += 1
	return bays - parked


func owns_kind(kind: int) -> bool:
	return assets.any(func(a: Dictionary) -> bool: return int(a.kind) == kind)


func owns_def(def_id: String) -> bool:
	return assets.any(func(a: Dictionary) -> bool: return a.def == def_id)


func owns_vehicle(vehicle_type: String) -> bool:
	return assets.any(func(a: Dictionary) -> bool: return a.vehicle_type == vehicle_type)


## A vehicle of this type that no running job has borrowed, or "".
func free_vehicle(vehicle_type: String) -> String:
	var busy := contracts.map(func(c: Dictionary) -> String: return c.get("vehicle", ""))
	for a in assets:
		if a.vehicle_type == vehicle_type and not busy.has(a.uid):
			return a.uid
	return ""


func add_asset(def: AssetDef, place: String) -> void:
	receive_asset(def.owned_at(place))


func receive_asset(purchase: Dictionary) -> void:
	var owned := purchase.duplicate()
	owned["uid"] = take_uid()
	assets.append(owned)


func take_uid() -> String:
	next_uid += 1
	return "u%d" % (next_uid - 1)


func to_dict() -> Dictionary:
	return {"version": VERSION, "revision": revision, "cash": cash, "rep": rep,
		"stock": stock.duplicate(), "assets": assets.duplicate(true),
		"contracts": contracts.duplicate(true), "flags": flags.duplicate(),
		"target_progress": target_progress.duplicate(true),
		"selling_reputation": selling_reputation.duplicate(),
		"customer_loyalty": customer_loyalty.duplicate(), "trade_windows": trade_windows.duplicate(),
		"trade_capacity": trade_capacity.duplicate(),
		"perks": perks.duplicate(), "perk_points_spent": perk_points_spent,
		"next_uid": next_uid, "receipt": receipt, "inbox": inbox.duplicate(true)}


## Loads a saved dictionary in place (also used to roll back a failed save).
func restore(d: Dictionary) -> void:
	revision = int(d.revision)
	cash = int(d.cash)
	rep = int(d.rep)
	_restore_counts(selling_reputation, d.get("selling_reputation", {}))
	_restore_counts(customer_loyalty, d.get("customer_loyalty", {}))
	_restore_counts(trade_windows, d.get("trade_windows", {}))
	_restore_counts(trade_capacity, d.get("trade_capacity", {}))
	next_uid = int(d.next_uid)
	receipt = str(d.receipt)
	stock.clear()
	for item: String in d.stock:
		stock[item] = int(d.stock[item])
	flags.clear()
	for flag: String in d.flags:
		flags[flag] = bool(d.flags[flag])
	target_progress = d.get("target_progress", {}).duplicate(true)
	perks.clear()
	var learned: Dictionary = d.get("perks", {})
	for id: String in learned:
		perks[id] = int(learned[id])
	perk_points_spent = int(d.get("perk_points_spent", 0))
	assets.assign(d.assets.duplicate(true))
	contracts.assign(d.contracts.duplicate(true))
	inbox.assign(d.get("inbox", []).duplicate(true))


static func _restore_counts(target: Dictionary[String, int], values: Dictionary) -> void:
	target.clear()
	for key: String in values:
		target[key] = int(values[key])


static func from_dict(d: Dictionary) -> GameState:
	var version := int(d.get("version", 1))
	if version == 1:
		return from_v1(d)
	var s := GameState.new()
	s.restore(d)
	if version < VERSION:
		s._upgrade_actions()
	if version == 2:
		const OLD_FINAL_JOBS := {"sample_run": "sample_tasting", "lobby_account": "account_signoff",
			"prep_room": "prep_bulk", "across_bay": "bay_delivery", "hotel_round": "round_hotel",
			"port_contract": "freight_delivery", "big_table": "table_showcase"}
		for target: String in OLD_FINAL_JOBS:
			if s.flags.get("done:" + str(OLD_FINAL_JOBS[target]), false):
				s.flags["target:" + target] = true
	return s


func _upgrade_actions() -> void:
	var retained: Array[Dictionary] = []
	for contract in contracts:
		if contract.job in ActionContract.RETIRED_JOBS:
			receive(contract.cost)
			receipt = "Old work closed. Any paid inputs were returned."
		else:
			retained.append(ActionContract.upgrade(contract))
	contracts = retained
	for message in inbox:
		if str(message.get("link", "")).get_slice(":", 2) in ActionContract.RETIRED_JOBS:
			message["link"] = ""
			message["link_label"] = ""


## Saves from the first playable keep their cash, stock, progress and running job.
static func from_v1(d: Dictionary) -> GameState:
	const V1_JOBS := {"meet": "lio_catch_up", "pickup": "pier_pickup", "sale": "arcade_sale",
		"drop": "lantern_drop"}
	const V1_PLACES := {"meet": "night_window", "pickup": "tide_pier", "sale": "palm_arcade",
		"drop": "lantern_steps"}
	const V1_ACTIONS := {"meet": ActionContract.Kind.WORK, "pickup": ActionContract.Kind.PICKUP,
		"sale": ActionContract.Kind.SALE, "drop": ActionContract.Kind.SALE}
	const TUTORIAL := ["tut_meet", "tut_pickup", "tut_sale"]
	var s := GameState.new()
	s.revision = int(d.revision)
	s.cash = int(d.cash)
	s.rep = int(d.jobs_done) * 10
	s.stock = {"baggie": int(d.baggies), "brick": int(d.bricks)}
	s.receipt = str(d.receipt)
	for step in mini(int(d.tutorial), TUTORIAL.size()):
		s.flags["done:" + TUTORIAL[step]] = true
	if int(d.tutorial) >= 1:
		s.flags["met_lio"] = true
	var old: Dictionary = d.active
	if old.get("id") == "rival":
		s.receipt = "Old work closed."
	elif not old.is_empty():
		s.contracts.append({"uid": s.take_uid(), "job": V1_JOBS[old.id], "place": V1_PLACES[old.id],
			"site": V1_PLACES[old.id], "action": V1_ACTIONS[old.id], "vehicle": "", "seed": 0, "odds": 1.0, "rep": 10,
			"seconds": int(old.seconds), "started": int(old.due) - int(old.seconds),
			"due": int(old.due), "cost": {}, "reward": {"cash": int(old.cash),
			"items": {"baggie": maxi(0, int(old.baggies)), "brick": maxi(0, int(old.bricks))}}})
	return s
