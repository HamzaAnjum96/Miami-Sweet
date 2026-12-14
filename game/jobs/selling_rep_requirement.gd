class_name SellingRepRequirement
extends Requirement
## Each network or independent buyer can qualify a player on its own record.

@export var scope := ""
@export var minimum := 1


func is_met(state: GameState) -> bool:
	return state.selling_rep(scope) >= minimum


func reason() -> String:
	return "Needs %d selling rep" % minimum
