class_name PerkDef
extends Resource
## A perk bought with perk points. You earn one point for every level after
## the first. Inventory perks add rows of blocks or let more of an item share
## a block; each rank adds the same again.

@export var id := ""
@export var title := ""
@export_multiline var blurb := ""
@export var min_level := 2
@export var max_rank := 1
## Perk points per rank.
@export var cost := 1
## Extra rows of blocks per rank.
@export var rows := 0
## Item id -> how many more share a block, per rank.
@export var stack_bonus: Dictionary = {}


## "+1 row of blocks", "+1 baggie per block".
func effect() -> String:
	var parts := PackedStringArray()
	if rows > 0:
		parts.append("+%d row%s of blocks" % [rows, "" if rows == 1 else "s"])
	for item: String in stack_bonus:
		parts.append("+%s per block" % Ledger.label(item, int(stack_bonus[item])))
	return ", ".join(parts)


## Why it can't be learned now, or "".
func blocked_reason(state: GameState) -> String:
	if state.rank(id) >= max_rank:
		return "Maxed"
	if state.level() < min_level:
		return "Reach level %d" % min_level
	if state.perk_points() < cost:
		return "Needs %d perk point%s" % [cost, "" if cost == 1 else "s"]
	return ""
