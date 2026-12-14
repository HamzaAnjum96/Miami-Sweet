class_name CityData
extends Resource
## The hand-placed part of the city: coastlines, waterways, roads, parks,
## districts, causeways, places and names. Streets and blocks are generated
## from it. Units are map units; Greater Miami is 1950 x 3620 (portrait, like
## the phone).

@export var size := Vector2(1950, 3620)
@export var land: Array[PackedVector2Array] = []
## Open sea, drawn a shade deeper than the bay.
@export var ocean: PackedVector2Array
## Rivers and canals, cut out of the land: centreline paths.
@export var waterways: Array[PackedVector2Array] = []
@export var waterway_widths: PackedFloat32Array = []
## Lakes and flooded quarries, cut out of the land.
@export var lakes: Array[PackedVector2Array] = []
## Mangrove forest along the shore where the land runs out into the bay.
@export var mangroves: Array[PackedVector2Array] = []
@export var roads: Array[RoadDef] = []
@export var parks: Array[PackedVector2Array] = []
@export var beaches: Array[PackedVector2Array] = []
@export var airfield: PackedVector2Array
@export var runways: Array[PackedVector2Array] = []
## Where the port's containers stand.
@export var yards: Array[Rect2] = []
## Marina piers, as short lines out over the water.
@export var piers: Array[PackedVector2Array] = []
@export var lighthouses: PackedVector2Array = []
@export var districts: Array[DistrictDef] = []
@export var causeways: Array[CausewayDef] = []
@export var places: Array[PlaceDef] = []
@export var landmarks: Array[LandmarkDef] = []
## Big one-off buildings the map draws at real locations (a ballpark, a racetrack,
## a mall), and the elevated railway: {"kind": String, "at": Vector2} or
## {"kind": "rail", "path": PackedVector2Array, "stations": PackedFloat32Array}.
## They are scenery, not places: nothing names them in jobs.
@export var features: Array[Dictionary] = []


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
