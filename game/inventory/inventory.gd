class_name Inventory
extends RefCounted
## The block grid you carry: 5 blocks wide and 5 rows to start. Each item
## fills blocks, and up to its stack limit share one: 3 baggies to a block,
## 1 brick to a block. Perks and dens add rows and raise stack limits.
## Space is reserved when a job starts, so a finished job's reward always fits.

const COLUMNS := 5
const BASE_ROWS := 5
## Used when an item has no data file.
const DEFAULT_STACK := {"baggie": 3, "brick": 1}

## Item id -> ItemDef.
var items: Dictionary = {}
## Perk id -> PerkDef.
var perks: Dictionary = {}
## Asset id -> AssetDef, for den bonuses.
var assets: Dictionary = {}

static var _shared: Inventory


## The rules from data/, loaded once.
static func shared() -> Inventory:
	if _shared == null:
		_shared = Inventory.new()
		_shared.items = Catalog.load_folder("res://data/items")
		_shared.perks = Catalog.load_folder("res://data/perks")
		_shared.assets = Catalog.load_folder("res://data/assets")
	return _shared


func rows(state: GameState) -> int:
	var total := BASE_ROWS
	for id: String in state.perks:
		var perk: PerkDef = perks.get(id)
		if perk:
			total += perk.rows * state.perks[id]
	for asset in state.assets:
		var def: AssetDef = assets.get(asset.def)
		if def:
			total += def.inventory_rows
	return total


func capacity(state: GameState) -> int:
	return COLUMNS * rows(state)


## How many of an item share one block for this player.
func stack_limit(state: GameState, item: String) -> int:
	var def: ItemDef = items.get(item)
	var limit: int = def.stack if def else int(DEFAULT_STACK.get(item, 1))
	for id: String in state.perks:
		var perk: PerkDef = perks.get(id)
		if perk:
			limit += int(perk.stack_bonus.get(item, 0)) * state.perks[id]
	for asset in state.assets:
		var den: AssetDef = assets.get(asset.def)
		if den:
			limit += int(den.stack_bonus.get(item, 0))
	return maxi(1, limit)


## Blocks a set of stock needs.
func blocks(state: GameState, stock: Dictionary) -> int:
	var total := 0
	for item: String in stock:
		var n := int(stock[item])
		if n > 0:
			total += ceili(float(n) / stack_limit(state, item))
	return total


func used(state: GameState) -> int:
	return blocks(state, state.stock)


## Items on their way from running jobs. Their blocks are already reserved.
func incoming(state: GameState) -> Dictionary:
	var out := {}
	for deal in state.contracts:
		var gain: Dictionary = deal.reward.get("items", {})
		for item: String in gain:
			out[item] = int(out.get(item, 0)) + int(gain[item])
	return out


func reserved(state: GameState) -> int:
	return blocks(state, _sum(state.stock, incoming(state))) - used(state)


## How many blocks a job's reward is short of, counting what you hold, what
## is on its way and what the job takes. 0 means it fits. A job that adds no
## items never runs out of room.
func shortage(state: GameState, cost: Dictionary, reward: Dictionary) -> int:
	var gain: Dictionary = reward.get("items", {})
	if gain.is_empty():
		return 0
	var after := _sum(_sum(state.stock, incoming(state)), gain)
	var spend: Dictionary = cost.get("items", {})
	for item: String in spend:
		after[item] = int(after.get(item, 0)) - int(spend[item])
	return maxi(0, blocks(state, after) - capacity(state))


## The grid, block by block: held stacks first (bricks, then baggies), then
## blocks reserved for running jobs, then empty ones. Blocks past the first
## 5 rows are marked as extra (from perks and dens).
func layout(state: GameState) -> Array[Dictionary]:
	var cells: Array[Dictionary] = []
	var order: Array = state.stock.keys()
	order.sort_custom(func(a: String, b: String) -> bool:
		var la := stack_limit(state, a)
		var lb := stack_limit(state, b)
		return la < lb if la != lb else a < b)
	for item: String in order:
		var left := state.count(item)
		var limit := stack_limit(state, item)
		while left > 0:
			cells.append({"item": item, "count": mini(left, limit), "limit": limit})
			left -= limit
	var coming := incoming(state)
	for item: String in coming:
		var held := state.count(item)
		var extra := ceili(float(held + int(coming[item])) / stack_limit(state, item)) \
			- ceili(float(held) / stack_limit(state, item))
		for k in extra:
			cells.append({"item": item, "incoming": true})
	var room := capacity(state)
	while cells.size() < room:
		cells.append({})
	for k in cells.size():
		if k >= COLUMNS * BASE_ROWS:
			cells[k]["extra"] = true
		if k >= room:
			cells[k]["over"] = true
	return cells


## Where the size and stacks come from, for the legend under the grid.
func sources(state: GameState) -> PackedStringArray:
	var lines := PackedStringArray(["%d × %d to start" % [COLUMNS, BASE_ROWS]])
	for id: String in state.perks:
		var perk: PerkDef = perks.get(id)
		if perk:
			lines.append("%s %d/%d: %s" % [perk.title, state.perks[id], perk.max_rank, perk.effect()])
	for asset in state.assets:
		var den: AssetDef = assets.get(asset.def)
		if den and not den.inventory_effect().is_empty():
			lines.append("%s: %s" % [den.title, den.inventory_effect()])
	return lines


static func _sum(a: Dictionary, b: Dictionary) -> Dictionary:
	var out := a.duplicate()
	for item: String in b:
		out[item] = int(out.get(item, 0)) + int(b[item])
	return out
