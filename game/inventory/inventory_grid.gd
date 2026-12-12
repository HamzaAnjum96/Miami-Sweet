class_name InventoryGrid
extends Control
## Draws the inventory as blocks: what you hold with its stack count, blocks
## reserved for stock on its way, and free space. Each state has its own
## shape as well as its own colour, so the grid reads in greyscale too:
## held blocks are solid with a firm border, blocks on the way are dashed
## with an arrow, and free blocks are a faint outline. Rows added by perks
## and dens carry a small plus.

const StreetStyle = preload("res://game/skin.gd")
const GAP := 8.0
const TINT := {"baggie": StreetStyle.MINT, "brick": StreetStyle.GOLD, "taffy": StreetStyle.PINK}

var cells: Array[Dictionary] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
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
		if cell.get("extra", false):
			draw_line(rect.position + Vector2(7, 4), rect.position + Vector2(7, 10), Color(StreetStyle.PINK, 0.8), 1.5)
			draw_line(rect.position + Vector2(4, 7), rect.position + Vector2(10, 7), Color(StreetStyle.PINK, 0.8), 1.5)
		if item.is_empty():
			paint_key(self, rect, "empty")
			continue
		var tint: Color = TINT.get(item, StreetStyle.PAPER)
		var def: ItemDef = items.get(item)
		var icon: Texture2D = StreetStyle.ICONS.get(def.icon if def else "bag", StreetStyle.ICONS["bag"])
		var art := StreetStyle.pixel_rect(icon, rect.position + Vector2(s * 0.5, s * 0.42))
		if cell.get("incoming", false):
			paint_key(self, rect, "incoming")
			draw_texture_rect(icon, art, false, Color(tint, 0.35))
			continue
		paint_key(self, rect, "held")
		if cell.get("over", false):
			draw_rect(rect.grow(-1), StreetStyle.CORAL, false, 2.0)
		draw_texture_rect(icon, art, false, tint)
		if int(cell.get("limit", 1)) > 1:
			var text := str(cell.count)
			var font := StreetStyle.DISPLAY
			var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
			draw_string(font, rect.end - Vector2(width + 7, 6), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16,
				StreetStyle.PAPER if int(cell.count) < int(cell.limit) else StreetStyle.GOLD)


## The block shape for a state: "held", "incoming" or "empty". Also used to
## draw the legend under the grid.
static func paint_key(ci: CanvasItem, rect: Rect2, state: String) -> void:
	match state:
		"held":
			var held := StreetStyle.box(StreetStyle.PANEL, mini(9, int(rect.size.x * 0.22)), Color(StreetStyle.PAPER, 0.55), 2)
			held.anti_aliasing = true
			ci.draw_style_box(held, rect)
		"incoming":
			var corners := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
			for k in 4:
				ci.draw_dashed_line(corners[k], corners[(k + 1) % 4], Color(StreetStyle.MINT, 0.85), 1.5, 4.0, true, true)
			var tip := rect.end - Vector2(rect.size.x * 0.2, rect.size.y * 0.16)
			var arrow := minf(rect.size.x * 0.12, 6.0)
			ci.draw_line(tip - Vector2(0, arrow * 1.6), tip, StreetStyle.MINT, 1.6, true)
			ci.draw_colored_polygon(PackedVector2Array([tip + Vector2(-arrow * 0.7, -arrow * 0.6), tip + Vector2(arrow * 0.7, -arrow * 0.6),
				tip + Vector2(0, arrow * 0.4)]), StreetStyle.MINT)
		_:
			var free := StreetStyle.box(Color.TRANSPARENT, mini(9, int(rect.size.x * 0.22)), Color(StreetStyle.PAPER, 0.3), 1)
			free.draw_center = false
			free.anti_aliasing = true
			ci.draw_style_box(free, rect)
