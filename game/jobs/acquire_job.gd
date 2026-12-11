class_name AcquireJob
extends Job
## Buy a tool: a den, a garage or a vehicle. Same card and timer as any job;
## the asset is handed over when you collect.

@export var asset: AssetDef
@export var price := 600


func _init() -> void:
	slot = Slot.BACKGROUND


func kind() -> String:
	return "BUY"


func cost(_state: GameState) -> Dictionary:
	return {"cash": price}


func reward(_state: GameState) -> Dictionary:
	return {"asset": asset.title}


func lock(state: GameState) -> Dictionary:
	if once and state.owns_def(asset.id):
		return {"reason": "Owned", "tease": false}
	return super(state)


func blocked_reason(state: GameState) -> String:
	if asset.kind == AssetDef.Kind.VEHICLE and state.free_bays() <= 0:
		return "Needs a free garage bay"
	return super(state)


func after_settle(state: GameState, _contract: Dictionary, _outcome: Dictionary) -> void:
	state.add_asset(asset, place)
