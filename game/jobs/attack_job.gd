class_name AttackJob
extends StreetJob
## Attack X: lean on a rival crew. Pays cash and rep. While they're rattled,
## your sales on their turf earn more. Later this feeds territory.

@export var target := ""
@export var pay := 60
@export var pressure_minutes := 60


func kind() -> String:
	return "ATTACK"


func reward(_state: GameState) -> Dictionary:
	return {"cash": pay}


func after_settle(state: GameState, _contract: Dictionary, outcome: Dictionary) -> void:
	if outcome.result != "busted":
		state.pressure[target] = state.clock + pressure_minutes * 60
