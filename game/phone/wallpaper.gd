class_name Wallpaper
extends Control
## The home screen's wallpaper: a pixel-art Miami sunset over the bay, drawn
## at 2 screen units per art pixel. The sky-and-sea backdrop sits with its
## horizon just under the app icons; the palms and the boardwalk rail stand
## at the bottom of the screen. Halloween, the winter holidays and the
## Fourth of July have their own art; other events tint the sky. Stars
## twinkle, the palms sway and a car drives along the shore road now and
## then, unless motion is reduced.

const BACKS := {
	"": preload("res://assets/pixel/wallpaper_back.png"),
	"halloween": preload("res://assets/pixel/wallpaper_back_halloween.png"),
	"winter_holidays": preload("res://assets/pixel/wallpaper_back_winter_holidays.png"),
	"fourth_of_july": preload("res://assets/pixel/wallpaper_back_fourth_of_july.png"),
}
## Each foreground has three frames: still, leaning one way, leaning the other.
const FRONTS := {
	"": [preload("res://assets/pixel/wallpaper_front.png"), preload("res://assets/pixel/wallpaper_front_sway1.png"),
		preload("res://assets/pixel/wallpaper_front_sway2.png")],
	"halloween": [preload("res://assets/pixel/wallpaper_front_halloween.png"),
		preload("res://assets/pixel/wallpaper_front_halloween_sway1.png"),
		preload("res://assets/pixel/wallpaper_front_halloween_sway2.png")],
	"winter_holidays": [preload("res://assets/pixel/wallpaper_front_winter_holidays.png"),
		preload("res://assets/pixel/wallpaper_front_winter_holidays_sway1.png"),
		preload("res://assets/pixel/wallpaper_front_winter_holidays_sway2.png")],
}
## The palms' frame order, one step every SWAY_STEP seconds.
const SWAY := [0, 1, 0, 2]
const SWAY_STEP := 0.7
## A car drives along the shore road: how often, how long it takes and how fast.
const CAR_EVERY := 15.0
const CAR_SPEED := 24.0
const CAR := ["..kkkk...", ".kwwkwk..", "tkkkkkkky", ".o....o.."]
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
## Runs the stars, palms and car while the home screen is up and motion is
## allowed. Off, the wallpaper stops processing on its current frame.
var animated := false:
	set(value):
		if value == animated:
			return
		animated = value
		set_process(value)
		queue_redraw()
var _back: Texture2D
var _fronts: Array
var _sky := Color()
var _deep := Color()
var _twinkle := 0
var _clock := 0.0
var _time := 0.0
var _sway := 0
var _car_x := -1000.0
static var _edges := {}
static var _car: ImageTexture


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pick()


func _ready() -> void:
	set_process(animated)


func _pick() -> void:
	_back = BACKS.get(season, BACKS[""])
	_fronts = FRONTS.get(season, FRONTS[""])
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
	_time += delta
	var dirty := false
	_clock += delta
	if _clock >= 0.6:
		_clock = 0.0
		_twinkle += 1
		dirty = true
	var sway := int(_time / SWAY_STEP) % SWAY.size()
	if sway != _sway:
		_sway = sway
		dirty = true
	# The car moves in whole art pixels, so it steps like a sprite.
	var t := fmod(_time, CAR_EVERY)
	var car_x := floorf(t * CAR_SPEED) * SCALE - CAR[0].length() * SCALE
	if car_x > size.x:
		car_x = -1000.0
	if car_x != _car_x:
		_car_x = car_x
		dirty = true
	if dirty:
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
		if _car_x > -500.0:
			draw_texture_rect(_car_texture(), Rect2(_car_x, line - CAR.size() * SCALE, CAR[0].length() * SCALE, CAR.size() * SCALE), false)
	var front_tex: Texture2D = _fronts[0 if reduce_motion else SWAY[_sway]]
	var front := front_tex.get_size() * SCALE
	draw_texture_rect(front_tex, Rect2(floorf((w - front.x) * 0.5), h - front.y, front.x, front.y), false)


static func _car_texture() -> ImageTexture:
	if _car == null:
		var colours := {"k": Color("#ff6f8a"), "w": Color("#9fe8ff"), "y": Color("#fff5a0"), "t": Color("#ff3a4a"), "o": Color("#120a20")}
		var img := Image.create_empty(CAR[0].length(), CAR.size(), false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		for y in CAR.size():
			for x in CAR[y].length():
				var ch: String = CAR[y][x]
				if colours.has(ch):
					img.set_pixel(x, y, colours[ch])
		_car = ImageTexture.create_from_image(img)
	return _car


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
