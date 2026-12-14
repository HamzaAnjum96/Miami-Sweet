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


func completion_flags() -> Dictionary:
	var changes := super()
	if not sets_flag.is_empty():
		changes[sets_flag] = true
	return changes
