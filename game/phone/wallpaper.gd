class_name Wallpaper
extends Control
## The launcher sunset uses stepped animation and seasonal window lights.

const SKIES := {
	"": [Color("#1b1430"), Color("#5a2a5e"), Color("#d4587a"), Color("#ffb07a")],
	"halloween": [Color("#140f22"), Color("#3c1f4f"), Color("#b4472e"), Color("#ff9a3c")],
	"winter_holidays": [Color("#0f1830"), Color("#26365f"), Color("#4f6aa8"), Color("#9fe3d6")],
	"valentines": [Color("#1d1230"), Color("#5c2350"), Color("#e2557f"), Color("#ffc0cf")],
}

## Event id that colours the sky, or "" for the usual sunset.
var season := "":
	set(value):
		if value != season:
			season = value
			queue_redraw()

var animated := false:
	set(value):
		if value == animated:
			return
		animated = value
		set_process(value)
		if not value:
			_elapsed = 0.0
			_frame = 0
			queue_redraw()

var _elapsed := 0.0
var _frame := 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	set_process(animated)


func _process(delta: float) -> void:
	_elapsed += delta
	var next := floori(_elapsed * 12.0)
	if next != _frame:
		_frame = next
		queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	var sky: Array = SKIES.get(season, SKIES[""])
	var horizon := h * 0.68
	var bands := [0.0, 0.42, 0.78, 1.0]
	for k in 3:
		var y0: float = horizon * bands[k]
		var y1: float = horizon * bands[k + 1]
		draw_polygon(PackedVector2Array([Vector2(0, y0), Vector2(w, y0), Vector2(w, y1), Vector2(0, y1)]),
			PackedColorArray([sky[k], sky[k], sky[k + 1], sky[k + 1]]))
	# The sun, striped like the logo, sinking behind the skyline.
	var sun := Vector2(w * 0.62, horizon - 6)
	draw_circle(sun.round(), floorf(w * 0.2), Color(sky[3], 0.35), true, -1.0, false)
	draw_circle(sun.round(), floorf(w * 0.15), Color(sky[3], 0.95), true, -1.0, false)
	for k in 4:
		var y := sun.y - w * 0.02 - k * w * 0.032
		draw_rect(Rect2(sun.x - w * 0.16, y, w * 0.32, 2.0 + k * 0.6), sky[2])
	# Water below the horizon with the sun's reflection.
	draw_rect(Rect2(0, horizon, w, h - horizon), Color("#130f25"))
	for k in 9:
		var y := horizon + 8 + k * 9.0
		var half := w * (0.13 - k * 0.011)
		var drift := roundf(sin(_frame * 0.13 + k * 0.8) * 2.0)
		draw_rect(Rect2(roundf(sun.x - half) + drift, roundf(y), roundf(half * 2.0), 2.0),
			Color(sky[3], 0.5 - k * 0.045))
	# Skyline: towers left of centre, low blocks to the right.
	var x := 0.0
	var k := 0
	while x < w:
		var bw := 14.0 + float((k * 37) % 19)
		var bh := 20.0 + float((k * 53) % 70) * (1.6 if x < w * 0.45 else 0.55)
		draw_rect(Rect2(x, horizon - bh, bw - 2.0, bh), Color("#120d22"))
		var lit := (k * 7) % 5
		for f in floori(bh / 9.0):
			if (f + lit) % 3 == 0:
				draw_rect(Rect2(x + 3, horizon - bh + 5 + f * 9.0, 2, 2), Color("#ffd59d", 0.7))
		x += bw
		k += 1
	var road := roundf(horizon + h * 0.09)
	draw_rect(Rect2(0, road, w, 13), Color("#20182f"))
	for lane in range(0, int(w), 24):
		draw_rect(Rect2(lane, road + 7, 10, 1), Color("#3f324c"))
	_hotel(Vector2(roundf(w * 0.73), road))
	var car_x := roundf(fposmod(36.0 + _frame * 2.0, w + 26.0)) - 13.0
	_car(Vector2(car_x, road + 7))
	_palm(Vector2(w * 0.07, h * 0.95), h * 0.32, 0.0)
	_palm(Vector2(w * 0.93, h * 0.9), h * 0.32, 1.8)


func _hotel(base: Vector2) -> void:
	var neon := Color("#74dacb")
	if season == "halloween":
		neon = Color("#ff9b54")
	elif season == "winter_holidays":
		neon = Color("#ff97b4")
	draw_rect(Rect2(base + Vector2(-27, -38), Vector2(54, 38)), Color("#2c2342"))
	draw_rect(Rect2(base + Vector2(-16, -49), Vector2(32, 49)), Color("#382b52"))
	draw_rect(Rect2(base + Vector2(-8, -54), Vector2(16, 5)), Color("#382b52"))
	draw_rect(Rect2(base + Vector2(-8, -49), Vector2(2, 38)), neon.darkened(0.43))
	draw_rect(Rect2(base + Vector2(6, -49), Vector2(2, 38)), neon.darkened(0.43))
	for x in [-22, -15, 12, 19]:
		for y in [-31, -23, -15]:
			draw_rect(Rect2(base + Vector2(x, y), Vector2(3, 4)), Color("#ffcd91"))
	draw_rect(Rect2(base + Vector2(-30, -9), Vector2(60, 2)), neon)
	draw_rect(Rect2(base + Vector2(-5, -7), Vector2(10, 7)), Color("#110d1c"))
	if season == "halloween":
		for x in [-18, 13]:
			var pumpkin := base + Vector2(x, -5)
			draw_rect(Rect2(pumpkin, Vector2(6, 5)), neon)
			draw_rect(Rect2(pumpkin + Vector2(1, 1), Vector2(4, 1)), Color("#302038"))
	elif season == "winter_holidays":
		for k in 14:
			var light := base + Vector2(k * 4 - 26, -5)
			draw_rect(Rect2(light, Vector2(2, 2)), [neon, Color("#8ae8ce"), Color("#ffe09b")][k % 3])


func _car(at: Vector2) -> void:
	draw_rect(Rect2(at + Vector2(-6, -3), Vector2(12, 4)), Color("#ff867f"))
	draw_rect(Rect2(at + Vector2(-3, -5), Vector2(6, 2)), Color("#d1edec"))
	for x in [-4, 3]:
		draw_rect(Rect2(at + Vector2(x, 0), Vector2(2, 2)), Color("#080712"))


func _palm(base: Vector2, height: float, offset: float) -> void:
	var ink := Color("#0c0918")
	var sway := sin(_frame * 0.11 + offset)
	var top := (base + Vector2(height * 0.18 + roundf(sway * 3.0), -height)).round()
	draw_polyline(PackedVector2Array([base.round(), (base.lerp(top, 0.5) + Vector2(-height * 0.05, 0)).round(), top]),
		ink, 7.0, false)
	for k in 7:
		var a := -PI * 0.5 + (k - 3) * 0.48 + sway * 0.06
		var tip := top + Vector2.from_angle(a) * height * 0.34 + Vector2(0, height * 0.12)
		var mid := top.lerp(tip, 0.5) + Vector2.from_angle(a - 0.6) * height * 0.05
		draw_polyline(PackedVector2Array([top, mid.round(), tip.round()]), ink, 5.0, false)
