class_name MapCamera
extends Node2D
## The map's view: which part of the city is centred and how far it's zoomed.
## The city drawing is a child, so moving this node moves the map; pins ask
## to_screen() where to sit. It draws in the main viewport, so the vector map
## stays sharp at the phone's full resolution.
## One finger pans with a little inertia, two fingers pinch, the mouse wheel
## zooms on desktop, and focus() glides to a place. On Android, pinch needs
## Project Settings > input_devices/pointing/android/enable_pan_and_scale_gestures.

signal moved

@export var min_zoom := 0.36
@export var max_zoom := 3.0
@export var bounds := Rect2(0, 0, 1000, 2000)

## Size of the area the map is shown in, in screen pixels.
var view_size := Vector2(360, 400):
	set(value):
		view_size = value
		center = center
## The city point at the middle of the view. Always kept inside the city.
var center := Vector2(500, 1000):
	set(value):
		center = _clamped(value)
		_apply()
## Screen pixels per city unit.
var zoom_level := 1.0:
	set(value):
		zoom_level = clampf(value, min_zoom, max_zoom)
		center = center

var _velocity := Vector2.ZERO
var _touches: Dictionary = {}
var _glide: Tween


func to_screen(point: Vector2) -> Vector2:
	return (point - center) * zoom_level + view_size * 0.5


func to_world(screen_point: Vector2) -> Vector2:
	return (screen_point - view_size * 0.5) / zoom_level + center


## Feeds an input event from the map's Control. Returns true if it was used.
func handle(event: InputEvent) -> bool:
	if event is InputEventScreenTouch:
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
		_velocity = event.velocity
		return true
	if event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION \
			and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_stop()
		pan(event.relative)
		return true
	if event is InputEventMagnifyGesture:
		_stop()
		zoom_at(event.factor, event.position)
		return true
	if event is InputEventPanGesture:
		pan(-event.delta * 8.0)
		return true
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_at(1.1, event.position)
			return true
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_at(1.0 / 1.1, event.position)
			return true
	return false


## Moves the map with a finger: positive x drags the city to the right.
func pan(screen_delta: Vector2) -> void:
	center -= screen_delta / zoom_level


## Zooms while keeping the city point under the fingers in place.
func zoom_at(factor: float, screen_point: Vector2) -> void:
	var before := to_world(screen_point)
	zoom_level *= factor
	center += before - to_world(screen_point)


## Glides to a city point, e.g. when a pin is tapped.
func focus(point: Vector2, to_zoom := -1.0, seconds := 0.45) -> void:
	_stop()
	_glide = create_tween().set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT).set_parallel()
	_glide.tween_property(self, "center", point, seconds)
	if to_zoom > 0.0:
		_glide.tween_property(self, "zoom_level", to_zoom, seconds)


func _process(delta: float) -> void:
	if not _touches.is_empty() or _velocity.length() < 20.0:
		return
	pan(_velocity * delta)
	_velocity = _velocity.lerp(Vector2.ZERO, 1.0 - exp(-5.0 * delta))


## First layout and reduced motion skip the glide. Cancel any previous
## tween and drag inertia so they cannot pull the pin back under the sheet.
func snap_to(point: Vector2) -> void:
	_stop()
	center = point


func _stop() -> void:
	if _glide and _glide.is_valid():
		_glide.kill()
	_velocity = Vector2.ZERO


func _clamped(point: Vector2) -> Vector2:
	var half := view_size / zoom_level * 0.5
	var lo := bounds.position + half
	var hi := bounds.end - half
	return Vector2(clampf(point.x, lo.x, hi.x) if lo.x <= hi.x else bounds.get_center().x,
		clampf(point.y, lo.y, hi.y) if lo.y <= hi.y else bounds.get_center().y)


func _apply() -> void:
	transform = Transform2D(0.0, Vector2.ONE * zoom_level, 0.0, view_size * 0.5 - center * zoom_level)
	moved.emit()
