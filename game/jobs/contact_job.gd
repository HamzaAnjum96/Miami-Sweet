class_name ContactJob
extends Job
## Meet someone. Pays a little and can open new work through a story flag.

@export var pay := 0
@export var sets_flag := ""


func kind() -> String:
	return "MEETING"


func action_type() -> ActionContract.Kind:
	return ActionContract.Kind.WORK


func reward(_state: GameState) -> Dictionary:
	return {"cash": pay} if pay > 0 else {}


func after_settle(state: GameState, _contract: Dictionary, _outcome: Dictionary) -> void:
	if not sets_flag.is_empty():
		state.flags[sets_flag] = true
