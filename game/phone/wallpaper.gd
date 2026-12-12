class_name Wallpaper
extends Control
## The home screen's wallpaper: a pixel-art Miami sunset over the bay, drawn
## at 2 screen units per art pixel. The sky-and-sea backdrop sits with its
## horizon just under the app icons; the palms and the boardwalk rail stand
## at the bottom of the screen. Stars twinkle unless motion is reduced.

const BACK := preload("res://assets/pixel/wallpaper_back.png")
const FRONT := preload("res://assets/pixel/wallpaper_front.png")
## The horizon's row in the backdrop art.
const HORIZON_ROW := 300
const SCALE := 2
const SKY := Color("#1b1237")
const DEEP := Color("#1d133b")

## Event id that colours the sky, or "" for the usual sunset.
var season := "":
	set(value):
		if value != season:
			season = value
			queue_redraw()
## Where the horizon sits on screen, in this control's units; -1 puts it
## two thirds of the way down.
var horizon := -1.0:
	set(value):
		if not is_equal_approx(value, horizon):
			horizon = value
			queue_redraw()
var reduce_motion := false
var _twinkle := 0
var _clock := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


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
	var back := BACK.get_size() * SCALE
	var x := floorf((w - back.x) * 0.5)
	var y := line - HORIZON_ROW * SCALE
	draw_rect(Rect2(0, 0, w, maxf(0.0, y + 2)), SKY)
	draw_rect(Rect2(0, y + back.y - 2, w, maxf(0.0, h - (y + back.y - 2))), DEEP)
	draw_texture_rect(BACK, Rect2(x, y, back.x, back.y), false, _tint())
	if not reduce_motion:
		_stars(x, y)
	var front := FRONT.get_size() * SCALE
	draw_texture_rect(FRONT, Rect2(floorf((w - front.x) * 0.5), h - front.y, front.x, front.y), false)


## A few stars blink in turn, never more than a handful at once.
func _stars(x: float, y: float) -> void:
	for k in 6:
		var seed := (k * 7919 + (_twinkle / 3) * 104729) % 9973
		var sx := x + float(seed % 216) * SCALE
		var sy := y + float((seed / 216) % 150) * SCALE
		if (_twinkle + k) % 4 == 0:
			draw_rect(Rect2(sx, sy, SCALE, SCALE), Color(1, 0.96, 0.91, 0.9))


func _tint() -> Color:
	match season:
		"halloween":
			return Color(1.0, 0.86, 0.72)
		"winter_holidays":
			return Color(0.8, 0.9, 1.0)
		"valentines":
			return Color(1.0, 0.86, 0.92)
	return Color.WHITE
