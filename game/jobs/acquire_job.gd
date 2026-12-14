class_name AcquireJob
extends Job
## Buy a tool: a den, a garage or a vehicle. Same card and timer as any job;
## the asset is handed over when you collect.

@export var asset: AssetDef
@export var price := 600


func kind() -> String:
	return "BUY"


func action_type() -> ActionContract.Kind:
	return ActionContract.Kind.ACQUISITION


func cost(_state: GameState) -> Dictionary:
	return {"cash": price}


func reward(_state: GameState) -> Dictionary:
	return {"asset": asset.title}


func lock(state: GameState) -> Dictionary:
	if once and state.owns_def(asset.id):
		return {"reason": "Owned", "tease": false}
	return super(state)


func blocked_reason(state: GameState, terms: Dictionary = {}) -> String:
	if asset.kind == AssetDef.Kind.VEHICLE and state.free_bays() <= 0:
		return "Needs a free garage bay"
	return super(state, terms)


func quote(state: GameState) -> Dictionary:
	var deal := super(state)
	deal["purchase"] = asset.owned_at(place)
	return deal
