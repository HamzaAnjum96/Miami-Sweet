class_name ProcessJob
extends Job
## Den work: turn one stock into another, e.g. split a brick into baggies.
## It runs in a slot of the den at this job's place, so a bigger den runs
## more at once.

@export var input_item := "brick"
@export var input_amount := 1
@export var output_item := "baggie"
@export var output_amount := 20
## When assigned, work uses this owned property's rooms even if the pin moves.
@export var den_asset: AssetDef


func _init() -> void:
	slot = Slot.DEN


func kind() -> String:
	return "DEN"


func work_site(state: GameState) -> String:
	if den_asset == null:
		return super(state)
	for asset in state.assets:
		if asset.def == den_asset.id and int(asset.kind) == AssetDef.Kind.DEN:
			return asset.place
	return ""


func cost(_state: GameState) -> Dictionary:
	return {"items": {input_item: input_amount}}


func reward(_state: GameState) -> Dictionary:
	return {"items": {output_item: output_amount}}
