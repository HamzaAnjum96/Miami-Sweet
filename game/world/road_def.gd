class_name RoadDef
extends Resource
## A named road drawn over the street grid: a highway with its shield, or a
## main street with its name shown when you zoom in.

enum Kind { HIGHWAY, MAIN }

@export var title := ""
@export var kind: Kind = Kind.MAIN
## Route number for the shield, e.g. "95". Highways only.
@export var shield := ""
@export var path: PackedVector2Array
