class_name Wallpaper
extends Control
## The home screen's wallpaper, drawn in code: a Miami sunset over the bay
## with the skyline and palms in silhouette. During an event the sky takes
## the event's colours.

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


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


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
	var sun := Vector2(w * 0.62, horizon - 6).floor()
	draw_circle(sun, w * 0.2, Color(sky[3], 0.35), true, -1.0, false)
	draw_circle(sun, w * 0.15, Color(sky[3], 0.95), true, -1.0, false)
	for k in 4:
		var y := sun.y - w * 0.02 - k * w * 0.032
		draw_rect(Rect2(sun.x - w * 0.16, y, w * 0.32, 2.0 + k * 0.6), sky[2])
	# Water below the horizon with the sun's reflection.
	draw_rect(Rect2(0, horizon, w, h - horizon), Color("#130f25"))
	for k in 9:
		var y := horizon + 8 + k * 9.0
		var half := w * (0.13 - k * 0.011)
		draw_rect(Rect2(sun.x - half, y, half * 2.0, 2.0), Color(sky[3], 0.5 - k * 0.045))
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
	for side in [Vector2(w * 0.07, h * 0.95), Vector2(w * 0.93, h * 0.9)]:
		_palm(side, h * 0.32)
	if season == "winter_holidays":
		for n in 18:
			var p := Vector2(w * (n + 0.5) / 18.0, h * 0.08 + sin(n * 0.9) * 10.0)
			draw_circle(p, 2.4, [Color("#ff9f89"), Color("#85e6cd"), Color("#ffd59d")][n % 3], true, -1.0, false)


func _palm(base: Vector2, height: float) -> void:
	var ink := Color("#0c0918")
	var top := base + Vector2(height * 0.18, -height)
	draw_polyline(PackedVector2Array([base, base.lerp(top, 0.5) + Vector2(-height * 0.05, 0), top]), ink, 4.0, false)
	for k in 7:
		var a := -PI * 0.5 + (k - 3) * 0.48
		var tip := top + Vector2.from_angle(a) * height * 0.34 + Vector2(0, height * 0.12)
		var mid := top.lerp(tip, 0.5) + Vector2.from_angle(a - 0.6) * height * 0.05
		draw_polyline(PackedVector2Array([top, mid, tip]), ink, 3.0, false)
