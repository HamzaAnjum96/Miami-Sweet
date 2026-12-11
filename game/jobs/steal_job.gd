class_name StealJob
extends StreetJob
## Steal Y: lift stock from a rival's stash. Costs nothing but time and nerve.

@export var item := "baggie"
@export var amount := 3


func kind() -> String:
	return "STEAL"


func reward(_state: GameState) -> Dictionary:
	return {"items": {item: amount}}
