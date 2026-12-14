class_name StreetRepRequirement
extends Requirement
## Street reputation reveals work that asks for more trust.

@export var minimum := 1


func is_met(state: GameState) -> bool:
	return state.rep >= minimum


func reason() -> String:
	return "Needs %d street rep" % minimum
