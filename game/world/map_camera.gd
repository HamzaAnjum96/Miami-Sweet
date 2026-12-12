class_name MapCamera
extends Node2D
## The city is drawn beneath this node. Keep the translation pixel-aligned and
## project pins through that same transform, even during an inertial drag.

signal moved

const STEPS := [0.5, 1.0, 2.0, 3.0]
const PINCH_STEP := 1.3

@export var min_zoom := 0.5
@export var max_zoom := 3.0
@export var bounds := Rect2(0, 0, 1000, 2000)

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
var center := Vector2(500, 1000):
	set(value):
		center = _clamped(value)
		_apply()
var _zoom := 1.0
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

var _velocity := Vector2.ZERO
var _touches: Dictionary = {}
var _glide: Tween
var _destination: Vector2
var _pinch := 1.0


func _init() -> void:
	_apply()


func to_screen(point: Vector2) -> Vector2:
	return transform * point


func to_world(screen_point: Vector2) -> Vector2:
	return (screen_point - transform.origin) / zoom_level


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


## Keep the world point under the cursor or pinch centre, subject to bounds.
func step(direction: int, screen_point := Vector2(-1, -1)) -> void:
	_stop()
	var index := clampi(STEPS.find(zoom_level) + direction, 0, STEPS.size() - 1)
	var target := _nearest_step(STEPS[index])
	if target == zoom_level:
		return
	var anchor := screen_point if screen_point.x >= 0.0 else (view_size - Vector2(0, inset_bottom)) * 0.5
	var point := to_world(anchor)
	_zoom = target
	center = point - (anchor - view_size * 0.5) / zoom_level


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


func _clamped(point: Vector2) -> Vector2:
	var half := view_size / zoom_level * 0.5
	# Outer pin centres can lie just 30 canvas pixels inland at overview.
	var margin := Vector2(16.0 / zoom_level, 0) if zoom_level == 0.5 else Vector2.ZERO
	var covered := clampf(inset_bottom, 0.0, view_size.y) / zoom_level
	var lo := bounds.position + half - margin
	var hi := bounds.end - half + margin + Vector2(0, covered)
	return Vector2(clampf(point.x, lo.x, hi.x) if lo.x <= hi.x else bounds.get_center().x,
		clampf(point.y, lo.y, hi.y) if lo.y <= hi.y else bounds.get_center().y + covered * 0.5)


func _apply() -> void:
	var offset := (view_size * 0.5 - center * zoom_level).round()
	transform = Transform2D(0.0, Vector2.ONE * zoom_level, 0.0, offset)
	moved.emit()
