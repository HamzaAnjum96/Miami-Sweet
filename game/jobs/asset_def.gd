class_name AssetDef
extends Resource
## Something the player owns that adds capacity: a den, a garage, a vehicle.

enum Kind { DEN, GARAGE, VEHICLE }

@export var id := ""
@export var title := ""
@export var listing_art: Texture2D
## The listing picture at each of the map's baked times of day (day, golden hour, dusk and
## night), so Real Estate shows the property in the light the map has now.
@export var listing_times: Array[Texture2D] = []
@export var kind: Kind = Kind.DEN
## Garage bays. Dens reserve one production site each.
@export var capacity := 1
## Vehicles only: the type jobs ask for ("car", "van").
@export var vehicle_type := ""
## Dens: extra rows of inventory blocks while you own it.
@export var inventory_rows := 0
## Dens: item id -> how many more share a block while you own it.
@export var stack_bonus: Dictionary = {}


func owned_at(place: String) -> Dictionary:
	return {"def": id, "title": title, "kind": kind, "place": place,
		"capacity": capacity, "vehicle_type": vehicle_type}


## "+1 row of blocks, +1 baggie per block", or "".
func inventory_effect() -> String:
	var parts := PackedStringArray()
	if inventory_rows > 0:
		parts.append("+%d row%s of blocks" % [inventory_rows, "" if inventory_rows == 1 else "s"])
	for item: String in stack_bonus:
		parts.append("+%s per block" % Ledger.label(item, int(stack_bonus[item])))
	return ", ".join(parts)
