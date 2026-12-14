class_name TradeLocation
extends Resource
## A business' public identity and its rotating pickup or sale templates.

@export var id := ""
@export_multiline var public_greeting := ""
@export_multiline var trade_greeting := ""
@export var selling_scope := ""
@export var minimum_selling_rep := 0
@export var legal_supplier := false
## A legal ingredient is carried once a relevant order or recipe reveals it.
@export var unlock_ingredient := ""
@export_range(30, 86400) var refresh_seconds := 600
@export var offers: Array[Job] = []
## Each purchase adds one copy of the authored lot to future offers.
@export var route_upgrade_costs: Array[int] = []


func can_trade(state: GameState) -> bool:
	if legal_supplier:
		return unlock_ingredient.is_empty() or state.knows_ingredient(unlock_ingredient)
	return state.selling_rep(scope()) >= minimum_selling_rep


func scope() -> String:
	return selling_scope if not selling_scope.is_empty() else id
