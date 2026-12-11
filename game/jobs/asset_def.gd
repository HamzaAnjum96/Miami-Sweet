class_name AssetDef
extends Resource
## Something the player owns that adds capacity: a den, a garage, a vehicle.

enum Kind { DEN, GARAGE, VEHICLE }

@export var id := ""
@export var title := ""
@export var kind: Kind = Kind.DEN
## Dens: jobs at once. Garages: vehicles stored. Vehicles: unused.
@export var capacity := 1
## Vehicles only: the type jobs ask for ("car", "van").
@export var vehicle_type := ""
