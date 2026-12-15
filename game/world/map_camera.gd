class_name MapCamera
extends Node2D
## The city is drawn beneath this node in view pixels: the isometric picture at
## 1x. City data in map units is projected into view pixels at ground level.
## Zoom is continuous: a pinch scales the map about the fingers and pans with
## them, and the mouse wheel eases in or out by a notch about the pointer.
## Keep the translation pixel-aligned and place pins through that same
## transform, even during an inertial drag.

signal moved
signal ground_tapped

## How much one notch of the mouse wheel zooms.
const NOTCH := 1.3
## How long a wheel notch takes to ease in, in seconds.
const NOTCH_SECONDS := 0.16
## How far past the city's edge, in map units, the middle of the view may go
## over the sea to the east and south.
const MARGIN := 60.0

@export var min_zoom := 0.25
@export var max_zoom := 2.0
## The city in map units. Land carries on past its west and north edges, so
## there the whole view stays on the map; over the sea to the east and south
## only the middle of the view has to.
@export var bounds := Rect2(0, 0, 1950, 3620)
## Map units to view pixels at ground level.
var projection := Transform2D(Vector2(3, 1.5), Vector2(-3, 1.5), Vector2(10860, 210)):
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
var center := Vector2(10140, 4500):
	set(value):
		center = _clamped(value)
		_apply()
var _zoom := 0.5
## Any zoom between min_zoom and max_zoom; setting it keeps the middle of the view.
var zoom_level: float:
	get:
		return _zoom
	set(value):
		_zoom = clampf(value, min_zoom, max_zoom)
		center = center
var reduce_motion := false:
	set(value):
		reduce_motion = value
		if value:
			if _glide and _glide.is_running():
				snap_to(_destination)
			if _easing and _easing.is_running():
				_easing.kill()
				zoom_about(_goal, _goal_at)
			_velocity = Vector2.ZERO

var _unproject := projection.affine_inverse()
var _velocity := Vector2.ZERO
var _touches: Dictionary = {}
const MOUSE_TAP := -2
const TAP_DISTANCE_SQUARED := 64.0
var _tap_pointer := -1
var _tap_origin := Vector2.ZERO
var _glide: Tween
var _destination: Vector2
## A wheel notch being eased in: the tween, the zoom it ends at and the point it keeps still.
var _easing: Tween
var _goal := 0.5
var _goal_at := Vector2.ZERO
## Where the last pinch sample was centred (x < 0 when no pinch is on), and
## the view point that was under the fingers when the pinch began: it stays
## under them, so a pinch also pans.
var _pinch_at := Vector2(-1, -1)
var _pinch_view := Vector2.ZERO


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


## Android sends a pinch as a run of small scale factors, each centred
## between the fingers. Every sample zooms about that centre and pans by how
## far the centre moved since the last one.
func handle(event: InputEvent) -> bool:
	if event is InputEventScreenTouch:
		_pinch_at = Vector2(-1, -1)
		if event.pressed:
			_touches[event.index] = true
			_stop()
			_tap_pointer = event.index if _touches.size() == 1 else -1
			_tap_origin = event.position
		else:
			_touches.erase(event.index)
			if event.canceled:
				_tap_pointer = -1
			return _end_tap(event.index, event.position)
		return false
	if event is InputEventScreenDrag:
		_cancel_drag_tap(event.position)
		if _touches.size() > 1:
			return true
		pan(event.relative)
		if not reduce_motion:
			_velocity = event.velocity
		return true
	if event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION \
			and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_cancel_drag_tap(event.position)
		_stop()
		pan(event.relative)
		return true
	if event is InputEventMagnifyGesture:
		_tap_pointer = -1
		pinch(event.factor, event.position)
		return true
	if event is InputEventPanGesture:
		_tap_pointer = -1
		_stop()
		pan(-event.delta * 8.0)
		return true
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.device != InputEvent.DEVICE_ID_EMULATION:
			if not event.pressed:
				return _end_tap(MOUSE_TAP, event.position)
			_stop()
			_tap_pointer = MOUSE_TAP
			_tap_origin = event.position
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_tap_pointer = -1
			step(1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1, event.position)
			return true
	return false


func _cancel_drag_tap(point: Vector2) -> void:
	if _tap_origin.distance_squared_to(point) > TAP_DISTANCE_SQUARED:
		_tap_pointer = -1


func _end_tap(pointer: int, point: Vector2) -> bool:
	if pointer != _tap_pointer:
		return false
	_tap_pointer = -1
	if _tap_origin.distance_squared_to(point) > TAP_DISTANCE_SQUARED:
		return false
	ground_tapped.emit()
	return true


func pan(screen_delta: Vector2) -> void:
	center -= screen_delta / zoom_level


## One sample of a pinch: scale about the fingers and follow them.
func pinch(factor: float, screen_point: Vector2) -> void:
	_stop()
	if _pinch_at.x < 0.0:
		_pinch_view = to_view(screen_point)
	_pinch_at = screen_point
	_keep(_zoom * factor, _pinch_view, screen_point)


## Zooms to a level, keeping the city under a screen point where it is (as far
## as the bounds allow).
func zoom_about(to_zoom: float, screen_point: Vector2) -> void:
	_keep(to_zoom, to_view(screen_point), screen_point)


## Zooms to a level with a view point at a screen point. Working from the same
## view point for a whole gesture keeps rounding from creeping in.
func _keep(to_zoom: float, view_point: Vector2, screen_point: Vector2) -> void:
	_zoom = clampf(to_zoom, min_zoom, max_zoom)
	center = view_point - (screen_point - view_size * 0.5) / _zoom


## A notch in (1) or out (-1) about a point, or the middle of the visible map,
## eased over a moment unless motion is reduced. Notches add up while easing.
func step(direction: int, screen_point := Vector2(-1, -1)) -> void:
	var anchor := screen_point if screen_point.x >= 0.0 else (view_size - Vector2(0, inset_bottom)) * 0.5
	var from := _goal if _easing and _easing.is_running() else _zoom
	_stop()
	_goal = clampf(from * pow(NOTCH, direction), min_zoom, max_zoom)
	_goal_at = anchor
	if reduce_motion or is_equal_approx(_goal, _zoom):
		zoom_about(_goal, anchor)
		return
	var point := to_view(anchor)
	_easing = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_easing.tween_method(func(z: float) -> void: _keep(z, point, anchor), _zoom, _goal, NOTCH_SECONDS)


## Glides to a view point, and to a zoom if one is given.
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
	if _easing and _easing.is_valid():
		_easing.kill()
	_velocity = Vector2.ZERO


## Keeps the ground under the middle of the view over the city. Moving the
## view down by d pixels moves the ground point d / 2 map units along both
## axes, so the part of the screen behind the job sheet buys that much more.
## To the west and north the view's top corners stay on the map too: the top
## left corner is the furthest west on the ground and the top right the
## furthest north, so the map's edge never comes on screen there.
func _clamped(point: Vector2) -> Vector2:
	var covered := clampf(inset_bottom, 0.0, view_size.y) / zoom_level * 0.5
	var hi := bounds.end + Vector2(MARGIN + covered, MARGIN + covered)
	var half := view_size * 0.5 / zoom_level
	# A map unit and a half of slack, for the whole-pixel rounding of the view.
	var west := -_unproject.basis_xform(Vector2(-half.x, -half.y)).x + 1.5
	var north := -_unproject.basis_xform(Vector2(half.x, -half.y)).y + 1.5
	var lo := Vector2(maxf(bounds.position.x - MARGIN, bounds.position.x + west), maxf(bounds.position.y - MARGIN, bounds.position.y + north)).min(hi)
	var ground := _unproject * point
	var kept := ground.clamp(lo, hi)
	return point if kept == ground else projection * kept


func _apply() -> void:
	var offset := (view_size * 0.5 - center * zoom_level).round()
	transform = Transform2D(0.0, Vector2.ONE * zoom_level, 0.0, offset)
	moved.emit()
