class_name PlaceDef
extends Resource
## A point of interest. Jobs name it in their `place` field.

@export var id := ""
@export var title := ""
@export var district := ""
@export var position := Vector2.ZERO
## Marker glyph: meet, pickup, sale, drop, rival, den, garage, car.
@export var icon := "meet"
