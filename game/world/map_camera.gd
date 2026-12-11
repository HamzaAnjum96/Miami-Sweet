class_name MapCamera
extends Camera2D
## One finger pans, two fingers pinch, mouse wheel for desktop testing.
## Glides to a place when it's selected. Never leaves the city.
## Needs Project Settings > input_devices/pointing/android/enable_pan_and_scale_gestures.

signal moved

@export var min_zoom := 0.45
@export var max_zoom := 3.0
@export var bounds := Rect2(0, 0, 1000, 2000)

var _velocity := Vector2.ZERO
var _dragging := false
var _glide: Tween


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenDrag:
		_stop_glide()
		_dragging = true
		var step: Vector2 = -event.relative / zoom
		position += step
		_velocity = step / maxf(get_process_delta_time(), 0.001)
	elif event is InputEventScreenTouch and not event.pressed:
		_dragging = false
	elif event is InputEventMagnifyGesture:
		_zoom_at(event.factor, event.position)
	elif event is InputEventPanGesture:
		position += event.delta * 8.0 / zoom
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_at(1.1, event.position)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_at(1.0 / 1.1, event.position)
	_clamp()


func _process(delta: float) -> void:
	if _dragging or _velocity.length() < 4.0:
		return
	position += _velocity * delta
	_velocity = _velocity.lerp(Vector2.ZERO, 1.0 - exp(-6.0 * delta))
	_clamp()


## Glide to a world point, e.g. when a pin or a notification is tapped.
func focus(point: Vector2, to_zoom := zoom.x, seconds := 0.45) -> void:
	_stop_glide()
	_glide = create_tween().set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT).set_parallel()
	_glide.tween_property(self, "position", point, seconds)
	_glide.tween_property(self, "zoom", Vector2.ONE * clampf(to_zoom, min_zoom, max_zoom), seconds)


func _zoom_at(factor: float, screen_point: Vector2) -> void:
	var before := get_canvas_transform().affine_inverse() * screen_point
	zoom = Vector2.ONE * clampf(zoom.x * factor, min_zoom, max_zoom)
	force_update_scroll()
	var after := get_canvas_transform().affine_inverse() * screen_point
	position += before - after


func _clamp() -> void:
	var half := get_viewport_rect().size / zoom * 0.5
	var lo := bounds.position + half
	var hi := bounds.end - half
	position = Vector2(clampf(position.x, minf(lo.x, hi.x), maxf(lo.x, hi.x)),
		clampf(position.y, minf(lo.y, hi.y), maxf(lo.y, hi.y)))
	moved.emit()


func _stop_glide() -> void:
	if _glide and _glide.is_valid():
		_glide.kill()
	_velocity = Vector2.ZERO
