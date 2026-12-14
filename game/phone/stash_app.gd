extends PhoneApp
## Stash: what you carry, as a grid of blocks, with perks, your tools, jobs
## on the go and the last receipt.

var grid: InventoryGrid
## Perk id -> its Learn button.
var perk_buttons: Dictionary = {}
var _content: VBoxContainer
var job_buttons: Dictionary = {}
var _scroll: ScrollContainer
var _targets_button: Button
var _view_targets := false


func build() -> void:
	var page := scroll_page()
	_scroll = page[0]
	_content = page[1]
	_targets_button = StreetStyle.button("Targets", StreetStyle.SURFACE, StreetStyle.PAPER, 16)
	_targets_button.name = "Targets"
	_targets_button.custom_minimum_size = Vector2(108, 44)
	_targets_button.autowrap_mode = TextServer.AUTOWRAP_OFF
	_targets_button.pressed.connect(func() -> void: phone.open_app("stash", {"targets": true}))
	header.add_child(_targets_button)


func opened(payload: Dictionary) -> void:
	_view_targets = payload.get("targets", false)
	_scroll.scroll_vertical = 0


func handle_back() -> bool:
	if not _view_targets:
		return false
	opened({})
	refresh(phone.now())
	return true


func reset() -> void:
	opened({})


func refresh(now: int) -> void:
	StreetStyle.clear(_content)
	perk_buttons.clear()
	job_buttons.clear()
	var state: GameState = phone.state
	title_label.text = "Targets" if _view_targets else title
	_targets_button.visible = not _view_targets
	if _view_targets:
		_show_targets(state)
		return
	var inv := state.inventory
	var width := text_width()
	var items := PackedStringArray(["baggie", "brick"])
	for item in inv.items:
		if not items.has(item) and state.count(item) > 0:
			items.append(item)
	var used := inv.used(state)
	var incoming := inv.reserved(state)
	var capacity := inv.capacity(state)
	var locker := StreetStyle.column(9)
	var stock_summary := HFlowContainer.new()
	stock_summary.name = "StockSummary"
	stock_summary.add_theme_constant_override("h_separation", 16)
	stock_summary.add_theme_constant_override("v_separation", 4)
	stock_summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var limits := PackedStringArray()
	for item in items:
		var tint: Color = InventoryGrid.TINT.get(item, StreetStyle.PAPER)
		var quantity := StreetStyle.label(Ledger.label(item, state.count(item)), 16, tint, StreetStyle.PIXEL)
		quantity.name = "Stock_" + item
		stock_summary.add_child(quantity)
		limits.append(_per_block(item))
	locker.add_child(stock_summary)
	var capacity_text := "%d of %d blocks used" % [used, capacity]
	if incoming > 0:
		capacity_text += "  ·  %d incoming" % incoming
	locker.add_child(StreetStyle.wrap(StreetStyle.label(capacity_text, 13, StreetStyle.MUTED), width - 24.0))
	locker.add_child(StreetStyle.meter(float(used) / capacity, StreetStyle.MINT, float(incoming) / capacity))
	var tray := PanelContainer.new()
	tray.add_theme_stylebox_override("panel", StreetStyle.box(StreetStyle.INK, 6))
	grid = InventoryGrid.new()
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tray.add_child(StreetStyle.margin(grid, 7, 7, 7, 7))
	locker.add_child(tray)
	grid.show_cells(inv.layout(state))
	locker.add_child(_legend())
	locker.add_child(StreetStyle.wrap(StreetStyle.label("  ·  ".join(limits), 12, StreetStyle.MUTED), width - 24.0))
	_content.add_child(panel(locker))
	var sources := inv.sources(state)
	if sources.size() > 1:
		_content.add_child(StreetStyle.wrap(StreetStyle.label("\n".join(sources), 12, StreetStyle.MUTED), width))

	var points := state.perk_points()
	_content.add_child(section("Perks  ·  %d point%s" % [points, "" if points == 1 else "s"]))
	var perks: Array = inv.perks.values()
	perks.sort_custom(func(a: PerkDef, b: PerkDef) -> bool: return a.min_level < b.min_level)
	var perk_list := StreetStyle.column(9)
	for perk: PerkDef in perks:
		var row := StreetStyle.row(9)
		var text := StreetStyle.column(3)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var info_width := width - 112.0
		text.add_child(StreetStyle.wrap(StreetStyle.label(perk.title, 16, StreetStyle.PAPER, StreetStyle.PIXEL), info_width))
		text.add_child(StreetStyle.kicker("Rank %d / %d" % [state.rank(perk.id), perk.max_rank], accent))
		text.add_child(StreetStyle.wrap(StreetStyle.label(perk.effect() + "  ·  " + perk.blurb, 13, StreetStyle.MUTED), info_width))
		row.add_child(text)
		var why := perk.blocked_reason(state)
		if why.is_empty():
			var learn := StreetStyle.button("Learn", StreetStyle.CORAL, StreetStyle.INK, 16)
			learn.custom_minimum_size = Vector2(84, 44)
			learn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			var id := perk.id
			learn.pressed.connect(func() -> void: phone.learn(id))
			row.add_child(learn)
			perk_buttons[perk.id] = learn
		else:
			var reason := StreetStyle.wrap(StreetStyle.label(why, 12, StreetStyle.MINT if why == "Maxed" else StreetStyle.MUTED), 72.0)
			reason.custom_minimum_size.x = 72
			reason.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			reason.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(reason)
		_append_row(perk_list, row)
	_content.add_child(panel(perk_list))

	if not state.assets.is_empty():
		_content.add_child(section("Your tools"))
		var tools := StreetStyle.column(9)
		for asset in state.assets:
			var tool_row := StreetStyle.column(4)
			var name_label := StreetStyle.wrap(StreetStyle.label(str(asset.get("title", asset.def)),
				16, StreetStyle.PAPER, StreetStyle.PIXEL), width - 24.0)
			tool_row.add_child(name_label)
			var what: String = ["Production site", "%d garage bay%s", "Vehicle"][int(asset.kind)]
			if int(asset.kind) == AssetDef.Kind.GARAGE:
				what = what % [int(asset.capacity), "" if int(asset.capacity) == 1 else "s"]
			var def: AssetDef = inv.assets.get(asset.def)
			if def and not def.inventory_effect().is_empty():
				what += "\n" + def.inventory_effect()
			var detail := StreetStyle.wrap(StreetStyle.label(what, 13, StreetStyle.MUTED), width - 24.0)
			tool_row.add_child(detail)
			_append_row(tools, tool_row)
		_content.add_child(panel(tools))
	if not state.contracts.is_empty():
		_content.add_child(section("On the job"))
		for deal in state.contracts:
			var b := StreetStyle.button("", StreetStyle.SURFACE, StreetStyle.PAPER)
			StreetStyle.set_type(b, StreetStyle.BODY_MEDIUM, 14)
			var link: String = phone.contract_link(deal)
			b.pressed.connect(func() -> void: phone.follow(link))
			job_buttons[deal.uid] = b
			_content.add_child(b)
		tick(now)
	_content.add_child(section("Last receipt"))
	var receipt := "Take a job from Maps to see its receipt here." if state.receipt.is_empty() else state.receipt
	_content.add_child(panel(StreetStyle.wrap(StreetStyle.label(receipt, 15), width - 24.0)))


func tick(now: int) -> void:
	if _view_targets:
		return
	for deal in phone.state.contracts:
		var job := Job.of(phone.catalog, deal)
		var left := int(deal.due) - now
		job_buttons[deal.uid].text = "%s  ·  %s" % [job.title if job else str(deal.job),
			"ready" if left <= 0 else Ledger.duration(left)]


func _show_targets(state: GameState) -> void:
	var width := text_width(58)
	_content.add_child(StreetStyle.wrap(StreetStyle.label(
		"Trade anywhere. All your available targets progress together.", 14, StreetStyle.MUTED), text_width()))
	for target: MissionDef in phone.runner.targets:
		var completed := target.complete(state)
		if state.level() < target.min_level and not completed:
			continue
		var card := StreetStyle.column(5)
		var header := StreetStyle.row(8)
		var label := StreetStyle.wrap(StreetStyle.label(target.title, 16, StreetStyle.PAPER, StreetStyle.PIXEL), width - 76.0)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		header.add_child(label)
		var tone := StreetStyle.MINT if completed else StreetStyle.GOLD
		header.add_child(StreetStyle.badge("Complete" if completed else "$%d bonus" % target.cash_bonus, tone))
		card.add_child(header)
		card.add_child(StreetStyle.wrap(StreetStyle.label(target.description, 14, StreetStyle.MUTED), width))
		var items := target.items.keys()
		for item: String in items:
			var amount := target.amount(state, item)
			var goal := int(target.items[item])
			var line := StreetStyle.row(5)
			var glyph := StreetStyle.product_icon(item, 16)
			glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			line.add_child(glyph)
			var progress := StreetStyle.wrap(StreetStyle.label("%d / %s" % [amount, Ledger.label(item, goal)], 15), width - 21.0)
			progress.name = "Progress" if item == items[0] else "Progress_" + item
			progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			progress.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			line.add_child(progress)
			card.add_child(line)
			card.add_child(StreetStyle.meter(float(amount) / goal, tone))
		var target_card := panel(card, StreetStyle.PANEL, StreetStyle.LINE.lerp(tone, 0.46 if completed else 0.15))
		target_card.name = "Target_" + target.id
		_content.add_child(target_card)


func _append_row(list: VBoxContainer, row: Control) -> void:
	if list.get_child_count() > 0:
		var rule := ColorRect.new()
		rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rule.color = StreetStyle.PANEL.lerp(StreetStyle.LINE, 0.6)
		rule.custom_minimum_size.y = 1
		list.add_child(rule)
	list.add_child(row)


## Shapes as well as colour: a filled block, a dashed block on its way, an
## empty outline.
func _legend() -> Control:
	var legend := HFlowContainer.new()
	legend.add_theme_constant_override("h_separation", 10)
	legend.add_theme_constant_override("v_separation", 3)
	for item in [["held", "Held"], ["incoming", "On the way"], ["empty", "Free"]]:
		var key: String = item[0]
		var group := StreetStyle.row(4)
		group.add_child(Painted.new(func(ci: Control) -> void:
			InventoryGrid.paint_key(ci, Rect2(1, floorf(ci.size.y * 0.5) - 7, 14, 14), key), Vector2(16, 18)))
		var caption := StreetStyle.label(item[1], 12, StreetStyle.MUTED)
		caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		group.add_child(caption)
		legend.add_child(group)
	return legend


## "3 baggies to a block".
func _per_block(item: String) -> String:
	return Ledger.label(item, phone.state.inventory.stack_limit(phone.state, item)) + " to a block"
