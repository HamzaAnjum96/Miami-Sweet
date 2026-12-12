class_name Wallpaper
extends Control
## The home screen's wallpaper: a pixel-art Miami sunset over the bay, drawn
## at 2 screen units per art pixel. The sky-and-sea backdrop sits with its
## horizon just under the app icons; the palms and the boardwalk rail stand
## at the bottom of the screen. Halloween, the winter holidays and the
## Fourth of July have their own art; other events tint the sky. Stars
## twinkle unless motion is reduced.

const BACKS := {
	"": preload("res://assets/pixel/wallpaper_back.png"),
	"halloween": preload("res://assets/pixel/wallpaper_back_halloween.png"),
	"winter_holidays": preload("res://assets/pixel/wallpaper_back_winter_holidays.png"),
	"fourth_of_july": preload("res://assets/pixel/wallpaper_back_fourth_of_july.png"),
}
const FRONTS := {
	"": preload("res://assets/pixel/wallpaper_front.png"),
	"halloween": preload("res://assets/pixel/wallpaper_front_halloween.png"),
	"winter_holidays": preload("res://assets/pixel/wallpaper_front_winter_holidays.png"),
}
## The horizon's row in the backdrop art.
const HORIZON_ROW := 300
const SCALE := 2

## Event id that sets the scene, or "" for the usual sunset.
var season := "":
	set(value):
		if value != season:
			season = value
			_pick()
			queue_redraw()
## Where the horizon sits on screen, in this control's units; -1 puts it
## two thirds of the way down.
var horizon := -1.0:
	set(value):
		if not is_equal_approx(value, horizon):
			horizon = value
			queue_redraw()
var reduce_motion := false
var _back: Texture2D
var _front: Texture2D
var _sky := Color()
var _deep := Color()
var _twinkle := 0
var _clock := 0.0
static var _edges := {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pick()


func _pick() -> void:
	_back = BACKS.get(season, BACKS[""])
	_front = FRONTS.get(season, FRONTS[""])
	# The colours above and below the art, read once from its top and bottom rows.
	if not _edges.has(_back):
		var img := _back.get_image()
		if img.is_compressed():
			img.decompress()
		_edges[_back] = [img.get_pixel(0, 0), img.get_pixel(0, img.get_height() - 1)]
	_sky = _edges[_back][0]
	_deep = _edges[_back][1]


func _process(delta: float) -> void:
	if reduce_motion or not is_visible_in_tree():
		return
	_clock += delta
	if _clock >= 0.6:
		_clock = 0.0
		_twinkle += 1
		queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	var line := floorf(horizon if horizon >= 0.0 else h * 0.66)
	var back := _back.get_size() * SCALE
	var x := floorf((w - back.x) * 0.5)
	var y := line - HORIZON_ROW * SCALE
	draw_rect(Rect2(0, 0, w, maxf(0.0, y + 2)), _sky)
	draw_rect(Rect2(0, y + back.y - 2, w, maxf(0.0, h - (y + back.y - 2))), _deep)
	draw_texture_rect(_back, Rect2(x, y, back.x, back.y), false, _tint())
	if not reduce_motion:
		_stars(x, y)
	var front := _front.get_size() * SCALE
	draw_texture_rect(_front, Rect2(floorf((w - front.x) * 0.5), h - front.y, front.x, front.y), false)


## A few stars blink in turn, never more than a handful at once.
func _stars(x: float, y: float) -> void:
	for k in 6:
		var seed := (k * 7919 + (_twinkle / 3) * 104729) % 9973
		var sx := x + float(seed % 216) * SCALE
		var sy := y + float((seed / 216) % 150) * SCALE
		if (_twinkle + k) % 4 == 0:
			draw_rect(Rect2(sx, sy, SCALE, SCALE), Color(1, 0.96, 0.91, 0.9))


## Events without their own art tint the usual sunset.
func _tint() -> Color:
	match season:
		"valentines":
			return Color(1.0, 0.86, 0.92)
		"spring_break":
			return Color(0.92, 1.0, 0.96)
	return Color.WHITE
