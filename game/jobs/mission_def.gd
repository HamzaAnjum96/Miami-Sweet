class_name MissionDef
extends Resource
## A citywide target. Its progress comes from Stash or settled trades.

enum Measure { HELD, SOLD, PRODUCED }

@export var id := ""
@export var title := ""
@export_multiline var description := ""
@export var min_level := 1
@export var measure := Measure.HELD
@export var items: Dictionary[String, int] = {}
@export var cash_bonus := 0


func completion_flag() -> String:
	return "target:" + id


func complete(state: GameState) -> bool:
	return state.flags.get(completion_flag(), false)


func amount(state: GameState, item: String) -> int:
	if complete(state):
		return items[item]
	var progress: Dictionary = state.target_progress.get(id, {})
	var count := state.count(item) if measure == Measure.HELD else int(progress.get(item, 0))
	return mini(count, items[item])
