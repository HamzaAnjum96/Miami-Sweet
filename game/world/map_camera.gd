class_name MapCamera
extends Node2D
## The city is drawn beneath this node in view pixels: the isometric picture at
## 1x. City data in map units is projected into view pixels at ground level.
## Keep the translation pixel-aligned and place pins through that same
## transform, even during an inertial drag.

signal moved

const STEPS := [0.25, 0.5, 1.0, 2.0]
const PINCH_STEP := 1.3
## How far past the city's edge, in map units, the middle of the view may go.
const MARGIN := 60.0

@export var min_zoom := 0.25
@export var max_zoom := 2.0
## The city in map units. The middle of the view stays over it.
@export var bounds := Rect2(0, 0, 1000, 2000)
## Map units to view pixels at ground level.
var projection := Transform2D(Vector2(2, 1), Vector2(-2, 1), Vector2(4000, 210)):
	set(value):
		projection = value
		_unproject = value.affine_inverse()
		center = center

var view_size := Vector2(360, 400):
	set(value):
		view_size = value
		center = center
## Bottom pixels hidden behind the job sheet don't constrain the visible map.
var inset_bottom := 0.0:
	set(value):
		if value != inset_bottom:
			inset_bottom = value
			center = center
## The view pixel in the middle of the screen.
var center := Vector2(3000, 1710):
	set(value):
		center = _clamped(value)
		_apply()
var _zoom := 0.5
var zoom_level: float:
	get:
		return _zoom
	set(value):
		_zoom = _nearest_step(value)
		center = center
var reduce_motion := false:
	set(value):
		reduce_motion = value
		if value:
			if _glide and _glide.is_running():
				snap_to(_destination)
			_velocity = Vector2.ZERO

var _unproject := projection.affine_inverse()
var _velocity := Vector2.ZERO
var _touches: Dictionary = {}
var _glide: Tween
var _destination: Vector2
var _pinch := 1.0


func _init() -> void:
	_apply()


## View pixels to the screen.
func to_screen(view_point: Vector2) -> Vector2:
	return transform * view_point


## The screen to view pixels.
func to_view(screen_point: Vector2) -> Vector2:
	return (screen_point - transform.origin) / zoom_level


## A point of the city, in map units, on the screen at ground level.
func map_to_screen(point: Vector2) -> Vector2:
	return transform * (projection * point)


## The point of the city, in map units, on the ground under a screen point.
func screen_to_map(screen_point: Vector2) -> Vector2:
	return _unproject * to_view(screen_point)


## Android sends incremental scale factors. Only commit whole steps, so
## another gesture sample can never cancel a partially animated zoom.
func handle(event: InputEvent) -> bool:
	if event is InputEventScreenTouch:
		_pinch = 1.0
		if event.pressed:
			_touches[event.index] = true
			_stop()
		else:
			_touches.erase(event.index)
		return false
	if event is InputEventScreenDrag:
		if _touches.size() > 1:
			return true
		pan(event.relative)
		if not reduce_motion:
			_velocity = event.velocity
		return true
	if event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION \
			and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_stop()
		pan(event.relative)
		return true
	if event is InputEventMagnifyGesture:
		zoom_at(event.factor, event.position)
		return true
	if event is InputEventPanGesture:
		_stop()
		pan(-event.delta * 8.0)
		return true
	if event is InputEventMouseButton and event.pressed:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			step(1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1, event.position)
			return true
	return false


func pan(screen_delta: Vector2) -> void:
	center -= screen_delta / zoom_level


func zoom_at(factor: float, screen_point: Vector2) -> void:
	_stop()
	_pinch *= factor
	if _pinch >= PINCH_STEP or _pinch <= 1.0 / PINCH_STEP:
		step(1 if _pinch > 1.0 else -1, screen_point)
		_pinch = 1.0


## Keep the view point under the cursor or pinch centre, subject to bounds.
func step(direction: int, screen_point := Vector2(-1, -1)) -> void:
	_stop()
	var index := clampi(STEPS.find(zoom_level) + direction, 0, STEPS.size() - 1)
	var target := _nearest_step(STEPS[index])
	if target == zoom_level:
		return
	var anchor := screen_point if screen_point.x >= 0.0 else (view_size - Vector2(0, inset_bottom)) * 0.5
	var point := to_view(anchor)
	_zoom = target
	center = point - (anchor - view_size * 0.5) / zoom_level


## Glides to a view point.
func focus(point: Vector2, to_zoom := -1.0, seconds := 0.45) -> void:
	_stop()
	if to_zoom > 0.0:
		zoom_level = to_zoom
	if reduce_motion or seconds <= 0.0:
		center = point
		return
	_destination = point
	_glide = create_tween().set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_glide.tween_property(self, "center", point, seconds)


func _process(delta: float) -> void:
	if not _touches.is_empty() or _velocity.length() < 20.0:
		return
	pan(_velocity * delta)
	_velocity *= exp(-5.0 * delta)


func snap_to(point: Vector2) -> void:
	_stop()
	center = point


func _stop() -> void:
	if _glide and _glide.is_valid():
		_glide.kill()
	_velocity = Vector2.ZERO


func _nearest_step(value: float) -> float:
	var target := clampf(value, min_zoom, max_zoom)
	var best: float = STEPS[0]
	for candidate: float in STEPS:
		if absf(candidate - target) < absf(best - target):
			best = candidate
	return best


## Keeps the ground under the middle of the view over the city. Moving the
## view down by d pixels moves the ground point d / 2 map units along both
## axes, so the part of the screen behind the job sheet buys that much more.
func _clamped(point: Vector2) -> Vector2:
	var covered := clampf(inset_bottom, 0.0, view_size.y) / zoom_level * 0.5
	var area := bounds.grow(MARGIN)
	area.end += Vector2(covered, covered)
	var ground := _unproject * point
	var kept := ground.clamp(area.position, area.end)
	return point if kept == ground else projection * kept


func _apply() -> void:
	var offset := (view_size * 0.5 - center * zoom_level).round()
	transform = Transform2D(0.0, Vector2.ONE * zoom_level, 0.0, offset)
	moved.emit()
