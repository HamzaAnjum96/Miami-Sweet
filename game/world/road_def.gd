class_name RoadDef
extends Resource
## A road drawn over the street grid: a highway, a main street or a two-lane
## country road. The map shows no road names; the title is for the tools
## (which boulevards are lined with palms).

enum Kind { HIGHWAY, MAIN, LOCAL }

@export var title := ""
@export var kind: Kind = Kind.MAIN
@export var path: PackedVector2Array
