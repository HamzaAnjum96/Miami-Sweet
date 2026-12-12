class_name CausewayDef
extends Resource
## A bridge or causeway, with an optional car requirement.

@export var id := ""
@export var title := ""
@export var path: PackedVector2Array
@export var unlock_level := 1
@export var requires_car := false


func is_open(level: int, has_car: bool) -> bool:
	return level >= unlock_level and (not requires_car or has_car)
