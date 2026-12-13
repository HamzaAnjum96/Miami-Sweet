class_name IsoLight
extends RefCounted
## The city's light at an hour of the day, from the keyframes the map baker
## lit the overviews with (tools/iso/core.js LK, copied into the manifest),
## as the parameters the map's shaders take.

## The hours of the overviews' four pictures: day, golden hour, dusk, night.
const KEY_HOURS := [12.5, 17.8, 19.4, 22.5]
## The hour on a scale from day (0) through golden hour and dusk to night (3),
## for blending the overviews.
const SCALE := [[0.0, 3.0], [5.4, 3.0], [6.6, 2.0], [7.4, 1.0], [8.2, 0.0], [16.4, 0.0], [17.8, 1.0],
	[19.4, 2.0], [20.6, 3.0], [24.0, 3.0]]

## [[hour, {name: number or "#rrggbb"}], ...] in order, ending at 24.
var keys: Array


func _init(table: Array) -> void:
	keys = table


## The keyframes blended at an hour: numbers stay numbers, colours become Colors.
func at(hour: float) -> Dictionary:
	var tod := fposmod(hour, 24.0)
	var i := 0
	while i < keys.size() - 2 and float(keys[i + 1][0]) <= tod:
		i += 1
	var a: Dictionary = keys[i][1]
	var b: Dictionary = keys[i + 1][1]
	var f := (tod - float(keys[i][0])) / (float(keys[i + 1][0]) - float(keys[i][0]))
	var out := {}
	for k: String in a:
		if a[k] is String:
			out[k] = Color(a[k]).lerp(Color(b[k]), f)
		else:
			out[k] = lerpf(float(a[k]), float(b[k]), f)
	return out


## Shader parameters for the close-up view at an hour.
func params(hour: float) -> Dictionary:
	var l := at(hour)
	return {
		"amb": _rgb(l.amb), "amb_i": l.ambI, "sun_c": _rgb(l.sun), "sun_i": l.sunI, "sun_w": sun_weights(l.el),
		"sun_dir": sun_direction(l.el),
		"moon": l.moon, "lamp": l.lamp, "neon": l.neon, "win": l.win, "win_i": l.winI, "shop": l.shop,
		"clouds": clampf((float(l.sunI) - 0.5) * 4.0, 0.0, 1.0),
	}


## Towards the sun, as the baker places it (from the south-east, at least 2 degrees up).
static func sun_direction(el: float) -> Vector3:
	var e := deg_to_rad(maxf(2.0, el))
	return Vector3(0.88 * cos(e), 0.47 * cos(e), sin(e)).normalized()


## How much of each baked sun height (day, golden hour, dusk) applies at a
## sun elevation in degrees.
static func sun_weights(el: float) -> Vector3:
	if el >= 52.0:
		return Vector3(1, 0, 0)
	if el >= 17.0:
		var t := (el - 17.0) / 35.0
		return Vector3(t, 1.0 - t, 0)
	if el >= 4.0:
		var t := (el - 4.0) / 13.0
		return Vector3(0, t, 1.0 - t)
	return Vector3(0, 0, 1)


## How much of each overview picture (day, golden hour, dusk, night) to show.
static func key_weights(hour: float) -> Vector4:
	var h := fposmod(hour, 24.0)
	var p := 3.0
	for k in range(1, SCALE.size()):
		if h <= SCALE[k][0]:
			var a: Array = SCALE[k - 1]
			var b: Array = SCALE[k]
			p = lerpf(a[1], b[1], (h - a[0]) / (b[0] - a[0]))
			break
	var w := Vector4.ZERO
	var lo := mini(floori(p), 3)
	w[lo] = 1.0 - (p - lo)
	if lo < 3:
		w[lo + 1] = p - lo
	return w


static func _rgb(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)
