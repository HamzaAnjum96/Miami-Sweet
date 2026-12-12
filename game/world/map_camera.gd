class_name MapCamera
extends Node2D
## The map's view: which part of the city is centred and how far it's zoomed.
## The pixel map zooms in fixed steps (1/2x, 1x, 2x, 3x) so its pixels stay
## square, and the view snaps to whole pixels so nothing shimmers. One finger
## pans with a little inertia, a pinch or the mouse wheel steps the zoom, and
## focus() glides to a place. On Android, pinch needs Project Settings >
## input_devices/pointing/android/enable_pan_and_scale_gestures.

signal moved

const STEPS := [0.5, 1.0, 2.0, 3.0]
## How far a pinch must open or close before the zoom takes a step.
const PINCH_STEP := 1.3

@export var min_zoom := 0.5
@export var max_zoom := 3.0
@export var bounds := Rect2(0, 0, 1000, 2000)

## Size of the area the map is shown in, in canvas pixels.
var view_size := Vector2(270, 400):
	set(value):
		view_size = value
		center = center
## The city point at the middle of the view. Always kept inside the city.
var center := Vector2(500, 1000):
	set(value):
		center = _clamped(value)
		_apply()
## Canvas pixels per city unit. Rests on one of STEPS; passes between them
## only while a zoom step animates.
var zoom_level := 1.0:
	set(value):
		zoom_level = clampf(value, min_zoom, max_zoom)
		center = center

var _velocity := Vector2.ZERO
var _touches: Dictionary = {}
var _glide: Tween
var _pinch := 1.0


func to_screen(point: Vector2) -> Vector2:
	return (point - center) * zoom_level + _offset_fraction() + view_size * 0.5


func to_world(screen_point: Vector2) -> Vector2:
	return (screen_point - view_size * 0.5 - _offset_fraction()) / zoom_level + center


## Feeds an input event from the map's Control. Returns true if it was used.
func handle(event: InputEvent) -> bool:
	if event is InputEventScreenTouch:
		if event.pressed:
			_touches[event.index] = true
			_stop()
		else:
			_touches.erase(event.index)
			_pinch = 1.0
		return false
	if event is InputEventScreenDrag:
		if _touches.size() > 1:
			return true
		pan(event.relative)
		_velocity = event.velocity
		return true
	if event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION \
			and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_stop()
		pan(event.relative)
		return true
	if event is InputEventMagnifyGesture:
		_stop()
		_pinch *= event.factor
		if _pinch >= PINCH_STEP:
			_pinch = 1.0
			step(1, event.position)
		elif _pinch <= 1.0 / PINCH_STEP:
			_pinch = 1.0
			step(-1, event.position)
		return true
	if event is InputEventPanGesture:
		pan(-event.delta * 8.0)
		return true
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			step(1, event.position)
			return true
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			step(-1, event.position)
			return true
	return false


## Moves the map with a finger: positive x drags the city to the right.
func pan(screen_delta: Vector2) -> void:
	center -= screen_delta / zoom_level


## Zooms one step in (+1) or out (-1), keeping the city point under the
## fingers in place.
func step(direction: int, screen_point: Vector2 = Vector2(-1, -1)) -> void:
	var here := _nearest_step(zoom_level)
	var target_index := clampi(STEPS.find(here) + direction, 0, STEPS.size() - 1)
	var target: float = clampf(STEPS[target_index], min_zoom, max_zoom)
	if is_equal_approx(target, zoom_level):
		return
	var anchor := screen_point if screen_point.x >= 0.0 else view_size * 0.5
	var world := to_world(anchor)
	var aim := world - (anchor - view_size * 0.5) / target
	focus(aim, target, 0.14)


## Glides to a city point, e.g. when a pin is tapped.
func focus(point: Vector2, to_zoom := -1.0, seconds := 0.35) -> void:
	_stop()
	_glide = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_parallel()
	_glide.tween_property(self, "center", point, seconds)
	if to_zoom > 0.0:
		_glide.tween_property(self, "zoom_level", to_zoom, seconds)


func _process(delta: float) -> void:
	if not _touches.is_empty() or _velocity.length() < 20.0:
		return
	pan(_velocity * delta)
	_velocity = _velocity.lerp(Vector2.ZERO, 1.0 - exp(-5.0 * delta))


func _stop() -> void:
	if _glide and _glide.is_valid():
		_glide.kill()
		zoom_level = _nearest_step(zoom_level)
	_velocity = Vector2.ZERO


func _nearest_step(z: float) -> float:
	var best: float = STEPS[0]
	for s: float in STEPS:
		if absf(s - z) < absf(best - z):
			best = s
	return best


func _clamped(point: Vector2) -> Vector2:
	var half := view_size / zoom_level * 0.5
	var lo := bounds.position + half
	var hi := bounds.end - half
	return Vector2(clampf(point.x, lo.x, hi.x) if lo.x <= hi.x else bounds.get_center().x,
		clampf(point.y, lo.y, hi.y) if lo.y <= hi.y else bounds.get_center().y)


## The part of the offset lost to snapping, so pins line up with the map.
func _offset_fraction() -> Vector2:
	var raw := view_size * 0.5 - center * zoom_level
	return raw.round() - raw


func _apply() -> void:
	var offset := (view_size * 0.5 - center * zoom_level).round()
	transform = Transform2D(0.0, Vector2.ONE * zoom_level, 0.0, offset)
	moved.emit()
