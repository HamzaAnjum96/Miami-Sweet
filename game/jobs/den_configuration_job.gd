class_name DenConfigurationJob
extends Job
## A paid station installation, replacement or batch upgrade at an owned den.

var station := ""
var station_title := ""
var batches := 1
var price := 0


func _init() -> void:
	seconds = 45
	rep = 0


func kind() -> String:
	return "SETUP"


func action_type() -> ActionContract.Kind:
	return ActionContract.Kind.DEN_CONFIGURATION


func cost(_state: GameState) -> Dictionary:
	return {"cash": price}


func reward(_state: GameState) -> Dictionary:
	return {"den_configuration": {"station": station, "title": station_title, "batches": batches}}
