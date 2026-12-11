class_name EventDef
extends Resource
## A time-limited event: a seasonal week (Halloween, the winter holidays) or
## a short pop-up (the Saturday bake sale). While it runs, sales pay more and
## jobs take less time, citywide or in its neighbourhoods. A contact texts
## before it starts and again when it begins.

enum Repeat { YEARLY, WEEKLY }

@export var id := ""
@export var title := ""
@export_multiline var blurb := ""
@export var repeat: Repeat = Repeat.YEARLY
## YEARLY: first and last day, inclusive, in the player's local time.
@export_range(1, 12) var start_month := 10
@export_range(1, 31) var start_day := 24
@export_range(1, 12) var end_month := 11
@export_range(1, 31) var end_day := 1
## WEEKLY: day (0 Sunday ... 6 Saturday), local start hour and length.
@export_range(0, 6) var weekday := 6
@export_range(0, 23) var start_hour := 10
@export var hours := 10
## Neighbourhood ids where it applies. Empty means the whole city. With
## rotate, each week picks one of them in turn.
@export var districts: PackedStringArray = []
@export var rotate := false
## Sale and drop prices rise by this share while it runs.
@export_range(0.0, 1.0) var price_boost := 0.25
## Job times fall by this share while it runs.
@export_range(0.0, 0.9) var time_cut := 0.25
## Who texts about it, and what they say. {when}, {until}, {where}, {price}
## and {time} are filled in.
@export var contact := "lio"
@export_multiline var soon_text := ""
@export_multiline var start_text := ""
@export var color := Color("#ffd59d")


## "Sales +25%  ·  jobs 25% faster"
func effects() -> String:
	var parts := PackedStringArray()
	if price_boost > 0.0:
		parts.append("Sales +%d%%" % roundi(price_boost * 100.0))
	if time_cut > 0.0:
		parts.append("jobs %d%% faster" % roundi(time_cut * 100.0))
	return "  ·  ".join(parts)
