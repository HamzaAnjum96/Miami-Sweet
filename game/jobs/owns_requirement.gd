class_name OwnsRequirement
extends Requirement
## Asset gate: owns any den or garage, or a vehicle of a type.

@export var kind: AssetDef.Kind = AssetDef.Kind.GARAGE
@export var vehicle_type := ""


func is_met(state: GameState) -> bool:
	if kind == AssetDef.Kind.VEHICLE:
		return state.owns_vehicle(vehicle_type)
	return state.owns_kind(kind)


func reason() -> String:
	match kind:
		AssetDef.Kind.DEN: return "Needs a den"
		AssetDef.Kind.GARAGE: return "Needs a garage"
	return "Needs a %s" % vehicle_type
