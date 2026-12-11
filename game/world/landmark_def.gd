class_name LandmarkDef
extends Resource
## A name on the map that isn't a district: water, a park, an island, a
## channel. It appears once the map is zoomed in far enough.

enum Kind { WATER, PARK, PLACE }

@export var title := ""
@export var kind: Kind = Kind.PLACE
@export var position := Vector2.ZERO
## Text angle in degrees, e.g. along a river.
@export var angle := 0.0
## Shown at this zoom (screen pixels per city unit) and closer.
@export var min_zoom := 0.0
