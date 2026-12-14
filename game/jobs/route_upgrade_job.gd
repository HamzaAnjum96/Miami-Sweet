class_name RouteUpgradeJob
extends Job
## Pay for a bigger dispatch allocation at this trading location.

var price := 0
var capacity := 1


func _init() -> void:
	seconds = 45
	rep = 0


func kind() -> String:
	return "ROUTE"


func action_type() -> ActionContract.Kind:
	return ActionContract.Kind.ROUTE_UPGRADE


func action() -> String:
	return "Upgrade route"


func cost(_state: GameState) -> Dictionary:
	return {"cash": price}


func reward(_state: GameState) -> Dictionary:
	return {"route_capacity": capacity}
