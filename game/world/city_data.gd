class_name CityData
extends Resource
## The hand-drawn part of the city: coastlines, river, highways, parks,
## districts, causeways and places. Streets and blocks are generated from it.
## Units are map units; the whole city is 1000 x 2000 (portrait, like the phone).

@export var size := Vector2(1000, 2000)
@export var land: Array[PackedVector2Array] = []
## Open sea, drawn a shade deeper than the bay.
@export var ocean: PackedVector2Array
@export var river: PackedVector2Array
@export var river_width := 11.0
@export var highways: Array[PackedVector2Array] = []
@export var highway_width := 6.0
@export var parks: Array[PackedVector2Array] = []
@export var beaches: Array[PackedVector2Array] = []
@export var airfield: PackedVector2Array
@export var runways: Array[PackedVector2Array] = []
@export var districts: Array[DistrictDef] = []
@export var causeways: Array[CausewayDef] = []
@export var places: Array[PlaceDef] = []
## Text -> position, for MAREA BAY and the ocean.
@export var water_labels: Dictionary = {}


func district(id: String) -> DistrictDef:
	for d in districts:
		if d.id == id:
			return d
	return null


func place(id: String) -> PlaceDef:
	for p in places:
		if p.id == id:
			return p
	return null
