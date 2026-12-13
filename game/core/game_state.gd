class_name GameState
extends RefCounted
## Everything that is saved: plain data plus small helpers with no game rules.

const VERSION := 3
## Rep needed for each level; index 0 is level 1. Prototype values.
const LEVELS: Array[int] = [0, 30, 90, 200, 400, 700, 1100, 1700, 2500, 3600]

var revision := 0
var cash := 0
var rep := 0
var stock: Dictionary[String, int] = {}
## Owned dens, garages and vehicles: {uid, def, kind, capacity, vehicle_type, place}.
var assets: Array[Dictionary] = []
## Running jobs: a frozen quote plus uid, started, due, vehicle and seed.
var contracts: Array[Dictionary] = []
## Story flags: "done:<job>", "option:<job>:<option>", "target:<id>", "msg:<text>"...
var flags: Dictionary[String, bool] = {}
## Target id -> collected quantities by item. Held targets use live stock.
var target_progress: Dictionary = {}
## Rival crew -> unix time until which their turf stays rattled.
var pressure: Dictionary[String, int] = {}
var street_slots := 1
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


func events_available() -> bool:
	return level() >= 2 or flags.get("done:tut_sale", false)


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


## How many jobs of this slot can run at once. Dens count per place.
func capacity(slot: int, place: String) -> int:
	match slot:
		Job.Slot.STREET:
			return street_slots
		Job.Slot.DEN:
			var total := 0
			for a in assets:
				if int(a.kind) == AssetDef.Kind.DEN and a.place == place:
					total += int(a.capacity)
			return total
	return 1


func used(slot: int, place: String) -> int:
	var n := 0
	for c in contracts:
		if int(c.slot) == slot and (slot != Job.Slot.DEN or c.get("work_site", c.place) == place):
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
	assets.append({"uid": take_uid(), "def": def.id, "title": def.title, "kind": def.kind, "place": place,
		"capacity": def.capacity, "vehicle_type": def.vehicle_type})


func is_pressured(crew: String) -> bool:
	return pressure.get(crew, 0) > clock


func take_uid() -> String:
	next_uid += 1
	return "u%d" % (next_uid - 1)


func to_dict() -> Dictionary:
	return {"version": VERSION, "revision": revision, "cash": cash, "rep": rep,
		"stock": stock.duplicate(), "assets": assets.duplicate(true),
		"contracts": contracts.duplicate(true), "flags": flags.duplicate(),
		"target_progress": target_progress.duplicate(true),
		"pressure": pressure.duplicate(), "street_slots": street_slots,
		"perks": perks.duplicate(), "perk_points_spent": perk_points_spent,
		"next_uid": next_uid, "receipt": receipt, "inbox": inbox.duplicate(true)}


## Loads a saved dictionary in place (also used to roll back a failed save).
func restore(d: Dictionary) -> void:
	revision = int(d.revision)
	cash = int(d.cash)
	rep = int(d.rep)
	street_slots = int(d.street_slots)
	next_uid = int(d.next_uid)
	receipt = str(d.receipt)
	stock.clear()
	for item: String in d.stock:
		stock[item] = int(d.stock[item])
	flags.clear()
	for flag: String in d.flags:
		flags[flag] = bool(d.flags[flag])
	target_progress = d.get("target_progress", {}).duplicate(true)
	pressure.clear()
	for crew: String in d.pressure:
		pressure[crew] = int(d.pressure[crew])
	perks.clear()
	var learned: Dictionary = d.get("perks", {})
	for id: String in learned:
		perks[id] = int(learned[id])
	perk_points_spent = int(d.get("perk_points_spent", 0))
	assets.assign(d.assets.duplicate(true))
	contracts.assign(d.contracts.duplicate(true))
	inbox.assign(d.get("inbox", []).duplicate(true))


static func from_dict(d: Dictionary) -> GameState:
	var version := int(d.get("version", 1))
	if version == 1:
		return from_v1(d)
	var s := GameState.new()
	s.restore(d)
	if version == 2:
		const OLD_FINAL_JOBS := {"sample_run": "sample_tasting", "lobby_account": "account_signoff",
			"prep_room": "prep_bulk", "across_bay": "bay_delivery", "hotel_round": "round_hotel",
			"port_contract": "freight_delivery", "big_table": "table_showcase"}
		for target: String in OLD_FINAL_JOBS:
			if s.flags.get("done:" + str(OLD_FINAL_JOBS[target]), false):
				s.flags["target:" + target] = true
	return s


## Saves from the first playable keep their cash, stock, progress and running job.
static func from_v1(d: Dictionary) -> GameState:
	const V1_JOBS := {"meet": "lio_catch_up", "pickup": "pier_pickup", "sale": "arcade_sale",
		"drop": "lantern_drop", "rival": "violet_stash"}
	const V1_PLACES := {"meet": "night_window", "pickup": "tide_pier", "sale": "palm_arcade",
		"drop": "lantern_steps", "rival": "violet_yard"}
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
	if not old.is_empty():
		s.contracts.append({"uid": s.take_uid(), "job": V1_JOBS[old.id], "place": V1_PLACES[old.id],
			"slot": Job.Slot.STREET, "vehicle": "", "seed": 0, "odds": 1.0, "rep": 10,
			"seconds": int(old.seconds), "started": int(old.due) - int(old.seconds),
			"due": int(old.due), "cost": {}, "reward": {"cash": int(old.cash),
			"items": {"baggie": maxi(0, int(old.baggies)), "brick": maxi(0, int(old.bricks))}}})
	return s
