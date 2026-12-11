class_name InventoryGrid
extends Control
## Draws the inventory as blocks: what you hold with its stack count, blocks
## reserved for jobs on their way, and empty space. Rows added by perks and
## dens are tinted so you can see what they bought you.

const StreetStyle = preload("res://game/skin.gd")
const GAP := 8.0
const TINT := {"baggie": StreetStyle.MINT, "brick": StreetStyle.GOLD}

var cells: Array[Dictionary] = []
var _held := StyleBoxFlat.new()
var _empty := StyleBoxFlat.new()
var _extra := StyleBoxFlat.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for box: StyleBoxFlat in [_held, _empty, _extra]:
		box.set_corner_radius_all(9)
		box.anti_aliasing = true
	_held.bg_color = StreetStyle.PANEL
	_held.border_color = StreetStyle.LINE
	_held.set_border_width_all(1)
	_empty.bg_color = Color(StreetStyle.SURFACE, 0.45)
	_extra.bg_color = Color(StreetStyle.PINK, 0.10)
	_extra.border_color = Color(StreetStyle.PINK, 0.28)
	_extra.set_border_width_all(1)
	resized.connect(update_minimum_size)


func show_cells(p_cells: Array[Dictionary]) -> void:
	cells = p_cells
	update_minimum_size()
	queue_redraw()


## Side of one block for the current width.
func side() -> float:
	return floorf((maxf(size.x, 220.0) - GAP * (Inventory.COLUMNS - 1)) / Inventory.COLUMNS)


func _get_minimum_size() -> Vector2:
	var rows := ceili(cells.size() / float(Inventory.COLUMNS))
	return Vector2(0, rows * side() + maxi(rows - 1, 0) * GAP)


func _draw() -> void:
	var s := side()
	var items: Dictionary = Inventory.shared().items
	for k in cells.size():
		var cell: Dictionary = cells[k]
		var column := k % Inventory.COLUMNS
		var row := floori(k / float(Inventory.COLUMNS))
		var rect := Rect2(column * (s + GAP), row * (s + GAP), s, s)
		var item: String = cell.get("item", "")
		if item.is_empty():
			draw_style_box(_extra if cell.get("extra", false) else _empty, rect)
			continue
		var tint: Color = TINT.get(item, StreetStyle.PAPER)
		var def: ItemDef = items.get(item)
		var icon: Texture2D = StreetStyle.ICONS.get(def.icon if def else "bag")
		var art := Rect2(rect.position + Vector2(s * 0.24, s * 0.18), Vector2(s * 0.52, s * 0.52))
		if cell.get("incoming", false):
			for edge in [[rect.position, Vector2(rect.end.x, rect.position.y)], [Vector2(rect.end.x, rect.position.y), rect.end],
					[rect.end, Vector2(rect.position.x, rect.end.y)], [Vector2(rect.position.x, rect.end.y), rect.position]]:
				draw_dashed_line(edge[0], edge[1], Color(StreetStyle.MINT, 0.7), 1.5, 5.0, true, true)
			draw_texture_rect(icon, art, false, Color(tint, 0.35))
			continue
		draw_style_box(_held, rect)
		if cell.get("over", false):
			draw_rect(rect.grow(-1), StreetStyle.CORAL, false, 2.0)
		draw_texture_rect(icon, art, false, tint)
		if int(cell.get("limit", 1)) > 1:
			var text := str(cell.count)
			var font := StreetStyle.DISPLAY
			var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
			draw_string(font, rect.end - Vector2(width + 7, 6), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16,
				StreetStyle.PAPER if int(cell.count) < int(cell.limit) else StreetStyle.GOLD)
