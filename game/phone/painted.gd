class_name Painted
extends Control
## A control that draws itself with a callable: avatars, art, progress bars,
## status-bar glyphs.

var paint: Callable


func _init(p_paint: Callable = Callable(), min_size := Vector2.ZERO) -> void:
	paint = p_paint
	custom_minimum_size = min_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	if paint.is_valid():
		paint.call(self)
