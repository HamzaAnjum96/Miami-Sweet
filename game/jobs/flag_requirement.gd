class_name FlagRequirement
extends Requirement
## Story gate: a contact met, a mission finished. Hidden until met.

@export var flag := ""
@export var hint := ""


func _init() -> void:
	tease = false


func is_met(state: GameState) -> bool:
	return state.flags.get(flag, false)


func reason() -> String:
	return hint
