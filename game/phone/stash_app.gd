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
	_targets_button.custom_minimum_size = Vector2(88, 44)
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
	var stock := PackedStringArray()
	var limits := PackedStringArray()
	for item in items:
		stock.append(Ledger.label(item, state.count(item)))
		limits.append(_per_block(item))
	var summary := "%s\n%d of %d blocks used" % ["  ·  ".join(stock), inv.used(state), inv.capacity(state)]
	if inv.reserved(state) > 0:
		summary += "  ·  %d held for jobs on the way" % inv.reserved(state)
	summary += "\n" + "  ·  ".join(limits)
	var stock_summary := StreetStyle.wrap(StreetStyle.label(summary, 14, StreetStyle.MUTED), width)
	stock_summary.name = "StockSummary"
	_content.add_child(stock_summary)
	grid = InventoryGrid.new()
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_child(grid)
	grid.show_cells(inv.layout(state))
	_content.add_child(_legend())
	var sources := inv.sources(state)
	if sources.size() > 1:
		_content.add_child(StreetStyle.wrap(StreetStyle.label("\n".join(sources), 12, StreetStyle.MUTED), width))

	var points := state.perk_points()
	_content.add_child(StreetStyle.kicker("PERKS  ·  %d POINT%s TO SPEND" % [points, "" if points == 1 else "S"], StreetStyle.CORAL, 14))
	var perks: Array = inv.perks.values()
	perks.sort_custom(func(a: PerkDef, b: PerkDef) -> bool: return a.min_level < b.min_level)
	for perk: PerkDef in perks:
		var row := StreetStyle.row(12)
		var text := StreetStyle.column(3)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.add_child(StreetStyle.label("%s  %d/%d" % [perk.title, state.rank(perk.id), perk.max_rank], 17))
		text.add_child(StreetStyle.wrap(StreetStyle.label(perk.effect() + "  ·  " + perk.blurb, 12, StreetStyle.MUTED), width - 140.0))
		row.add_child(text)
		var why := perk.blocked_reason(state)
		if why.is_empty():
			var learn := StreetStyle.button("Learn", StreetStyle.CORAL, StreetStyle.INK, 14)
			learn.custom_minimum_size = Vector2(72, 40)
			learn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			var id := perk.id
			learn.pressed.connect(func() -> void: phone.learn(id))
			row.add_child(learn)
			perk_buttons[perk.id] = learn
		else:
			var reason := StreetStyle.label(why, 12, StreetStyle.MINT if why == "Maxed" else StreetStyle.MUTED)
			reason.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(reason)
		_content.add_child(panel(row))

	if not state.assets.is_empty():
		_content.add_child(StreetStyle.kicker("YOUR TOOLS", StreetStyle.CORAL, 14))
		for asset in state.assets:
			var tool_row := StreetStyle.row(6)
			var name_label := StreetStyle.label(str(asset.get("title", asset.def)), 17)
			name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tool_row.add_child(name_label)
			var what: String = ["%d den room%s", "%d garage bay%s", "Vehicle"][int(asset.kind)]
			if int(asset.kind) != AssetDef.Kind.VEHICLE:
				what = what % [int(asset.capacity), "" if int(asset.capacity) == 1 else "s"]
			var def: AssetDef = inv.assets.get(asset.def)
			if def and not def.inventory_effect().is_empty():
				what += "\n" + def.inventory_effect()
			var detail := StreetStyle.label(what, 13, StreetStyle.MUTED)
			detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			tool_row.add_child(detail)
			_content.add_child(panel(tool_row))
	if not state.contracts.is_empty():
		_content.add_child(StreetStyle.kicker("ON THE JOB", StreetStyle.CORAL, 14))
		for deal in state.contracts:
			var b := StreetStyle.button("", StreetStyle.SURFACE, StreetStyle.PAPER)
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			var link := "maps:%s:%s" % [deal.place, deal.job]
			b.pressed.connect(func() -> void: phone.follow(link))
			job_buttons[deal.uid] = b
			_content.add_child(b)
		tick(now)
	_content.add_child(StreetStyle.kicker("LAST RECEIPT", StreetStyle.CORAL, 14))
	var receipt := "Take a job from Maps to see its receipt here." if state.receipt.is_empty() else state.receipt
	_content.add_child(StreetStyle.wrap(StreetStyle.label(receipt, 15), width))


func tick(now: int) -> void:
	if _view_targets:
		return
	for deal in phone.state.contracts:
		var job: Job = phone.catalog.get(deal.job)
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
		var card := StreetStyle.column(4)
		card.add_child(StreetStyle.wrap(StreetStyle.label(target.title, 19, StreetStyle.PAPER, StreetStyle.DISPLAY), width))
		card.add_child(StreetStyle.wrap(StreetStyle.label(target.description, 14, StreetStyle.MUTED), width))
		var counts := PackedStringArray()
		for item: String in target.items:
			counts.append("%d / %s" % [target.amount(state, item), Ledger.label(item, target.items[item])])
		var progress := StreetStyle.wrap(StreetStyle.label("\n".join(counts), 15), width)
		progress.name = "Progress"
		card.add_child(progress)
		var status := "Complete" if completed else "$%d bonus" % target.cash_bonus
		card.add_child(StreetStyle.kicker(status.to_upper(), StreetStyle.MINT if completed else StreetStyle.GOLD, 12))
		var target_card := panel(card)
		target_card.name = "Target_" + target.id
		_content.add_child(target_card)


## Shapes as well as colour: a filled block, a dashed block on its way, an
## empty outline.
func _legend() -> Control:
	var row := StreetStyle.row(8)
	for item in [["held", "Held"], ["incoming", "On the way"], ["empty", "Free"]]:
		var key: String = item[0]
		row.add_child(Painted.new(func(ci: Control) -> void:
			InventoryGrid.paint_key(ci, Rect2(1, floorf(ci.size.y * 0.5) - 7, 14, 14), key), Vector2(16, 18)))
		row.add_child(StreetStyle.label(item[1], 12, StreetStyle.MUTED))
	return row


## "3 baggies to a block".
func _per_block(item: String) -> String:
	return Ledger.label(item, phone.state.inventory.stack_limit(phone.state, item)) + " to a block"
