class_name PickupJob
extends Job
## Buy stock from a supplier: pay cash up front, collect the stock when ready.

@export var price := 30
@export var item := "baggie"
@export var amount := 3


func kind() -> String:
	return "PICKUP"


func action_type() -> ActionContract.Kind:
	return ActionContract.Kind.PICKUP


func cost(_state: GameState) -> Dictionary:
	return {"cash": price} if price > 0 else {}


func reward(_state: GameState) -> Dictionary:
	return {"items": {item: amount}}
