class_name DistrictDef
extends Resource
## One neighbourhood: its outline and the street grid that fills it.

@export var id := ""
@export var title := ""
@export var outline: PackedVector2Array
## Grid rotation in degrees. Downtown runs north-south; Cristal leans with its avenue.
@export var grid_angle := 0.0
## Street-to-street spacing (x, y). Zero means no blocks (airfield, golf course).
@export var block := Vector2(22, 22)
@export var street := 5.0
@export var avenue := 9.0
## Every Nth street is an avenue: wider and lit.
@export var avenue_every := 4
## Share of plots left open as plazas and car parks.
@export_range(0.0, 1.0) var empty_lots := 0.04
@export var tint := Color("#3a2d52")
## Fake-3D height of buildings: towers downtown, low houses in the grove.
@export var height := 2.0
@export var unlock_level := 1
@export var label_at := Vector2.ZERO
