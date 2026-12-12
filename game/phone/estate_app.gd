extends PhoneApp
## Real Estate: dens and garages for sale. Buying works like any job: pay,
## wait for the closing, collect the keys. Maps opens a listing here when
## you tap a den or garage you don't own, and Back returns to the map.

## The listing to bring forward (a job id), e.g. from Maps or a text.
var highlight := ""
## Job id -> the listing's card and its main button.
var cards: Dictionary = {}
var buy_buttons: Dictionary = {}
var _scroll: ScrollContainer
var _content: VBoxContainer
var _closing: Dictionary = {}


func build() -> void:
	var page := scroll_page()
	_scroll = page[0]
	_content = page[1]


func opened(payload: Dictionary) -> void:
	highlight = payload.get("listing", "")


func reset() -> void:
	highlight = ""


func listings() -> Array[AcquireJob]:
	var out: Array[AcquireJob] = []
	for job: Job in phone.catalog.values():
		if job is AcquireJob and (job as AcquireJob).asset.kind != AssetDef.Kind.VEHICLE:
			out.append(job)
	out.sort_custom(func(a: AcquireJob, b: AcquireJob) -> bool:
		return a.min_level < b.min_level or (a.min_level == b.min_level and a.price < b.price))
	return out


func refresh(now: int) -> void:
	StreetStyle.clear(_content)
	cards.clear()
	buy_buttons.clear()
	_closing.clear()
	_content.add_child(StreetStyle.wrap(StreetStyle.label("Dens to split bricks and stash more; garages to keep vehicles. Listings from Dina Reyes.",
		13, StreetStyle.MUTED), text_width()))
	for job in listings():
		var card := _card(job, now)
		_content.add_child(card)
		cards[job.id] = card
	if cards.has(highlight):
		call_deferred("_bring_forward")


func _bring_forward() -> void:
	var card: Control = cards.get(highlight)
	if is_instance_valid(card) and _scroll.is_ancestor_of(card):
		_scroll.ensure_control_visible(card)


func tick(now: int) -> void:
	for uid: String in _closing:
		var label: Label = _closing[uid][0]
		if is_instance_valid(label):
			label.text = "Closing  ·  ready in " + Ledger.duration(maxi(0, int(_closing[uid][1]) - now))


func _card(job: AcquireJob, now: int) -> PanelContainer:
	var state: GameState = phone.state
	var city: CityData = phone.apps["maps"].board.city
	var place := city.place(job.place)
	var district := city.district(place.district) if place else null
	var asset := job.asset
	var chosen := job.id == highlight
	var content := StreetStyle.column(6)
	var card := PanelContainer.new()
	card.name = "Listing_" + job.id
	card.add_theme_stylebox_override("panel", StreetStyle.box(StreetStyle.PANEL, 16,
		StreetStyle.CORAL if chosen else StreetStyle.LINE, 2 if chosen else 1))
	card.add_child(StreetStyle.margin(content, 12, 12, 12, 14))
	content.add_child(_art(asset, chosen))
	var title_row := StreetStyle.row(8)
	var width := text_width() - 24.0
	var affordable := state.cash >= job.price
	var price := StreetStyle.label(StreetStyle.money(job.price), 24, StreetStyle.MINT if affordable else StreetStyle.PAPER, StreetStyle.DISPLAY)
	var name_label := StreetStyle.label(asset.title, 24, StreetStyle.PAPER, StreetStyle.DISPLAY)
	StreetStyle.wrap(name_label, width - price.get_combined_minimum_size().x - 8.0)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(name_label)
	title_row.add_child(price)
	content.add_child(title_row)
	content.add_child(StreetStyle.wrap(StreetStyle.label("%s  ·  %s" % [district.title if district else "",
		place.title if place else ""], 13, StreetStyle.MUTED), width))
	var features := PackedStringArray()
	if asset.kind == AssetDef.Kind.DEN:
		features.append("%d room%s for den work" % [asset.capacity, "" if asset.capacity == 1 else "s"])
	else:
		features.append("%d bay%s for vehicles" % [asset.capacity, "" if asset.capacity == 1 else "s"])
	if not asset.inventory_effect().is_empty():
		features.append(asset.inventory_effect())
	features.append("closing takes " + Ledger.duration(job.seconds))
	content.add_child(StreetStyle.wrap(StreetStyle.label("  ·  ".join(features), 13, StreetStyle.PAPER), width))

	var deal := {}
	for c in state.contracts:
		if c.job == job.id:
			deal = c
	var actions := StreetStyle.row(8)
	content.add_child(actions)
	var main: Button
	if state.owns_def(asset.id) and job.once:
		var owned := StreetStyle.kicker("OWNED", StreetStyle.MINT, 15)
		owned.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		owned.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		actions.add_child(owned)
	elif not deal.is_empty() and now >= int(deal.due):
		main = StreetStyle.button("Collect keys", StreetStyle.MINT, StreetStyle.INK, 16)
		var uid: String = deal.uid
		main.pressed.connect(func() -> void:
			phone.collect(uid)
			refresh(phone.now()))
	elif not deal.is_empty():
		var clock := StreetStyle.label("Closing  ·  ready in " + Ledger.duration(maxi(0, int(deal.due) - now)), 14, StreetStyle.GOLD)
		clock.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		clock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		actions.add_child(clock)
		_closing[deal.uid] = [clock, int(deal.due)]
	else:
		var lock := job.lock(state)
		var why := str(lock.reason) if not lock.is_empty() else job.blocked_reason(state)
		if why.is_empty():
			main = StreetStyle.button("Buy for " + StreetStyle.money(job.price), StreetStyle.CORAL, StreetStyle.INK, 16)
			var id := job.id
			main.pressed.connect(func() -> void:
				var result: String = phone.start_job(id)
				if result.is_empty():
					refresh(phone.now()))
		else:
			main = StreetStyle.button("Locked  ·  " + why if why.begins_with("Reach") else why, StreetStyle.SURFACE, StreetStyle.MUTED, 15)
			main.disabled = true
	if main:
		main.custom_minimum_size.y = 48
		main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		actions.add_child(main)
		buy_buttons[job.id] = main
	var on_map := StreetStyle.pill("Map", StreetStyle.PAPER, StreetStyle.PAPER, 13, true)
	on_map.custom_minimum_size = Vector2(64, 48)
	on_map.accessibility_name = "Show %s on the map" % asset.title
	var place_id := job.place
	on_map.pressed.connect(func() -> void: phone.follow("maps:" + place_id))
	actions.add_child(on_map)
	return card


## Draws the listing at an integer scale so the artwork stays sharp.
func _art(asset: AssetDef, chosen: bool) -> Control:
	var art := Painted.new(func(ci: Control) -> void:
		ci.draw_rect(Rect2(Vector2.ZERO, ci.size), Color("#211932"))
		if asset.listing_art:
			var native := asset.listing_art.get_size()
			var step := maxf(1.0, floorf(minf(ci.size.x / native.x, ci.size.y / native.y)))
			var extent := native * step
			ci.draw_texture_rect(asset.listing_art, Rect2(((ci.size - extent) * 0.5).round(), extent), false)
		if chosen:
			var tag := "FROM MAPS"
			var font := StreetStyle.DISPLAY
			var width := font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
			ci.draw_rect(Rect2(ci.size.x - width - 22, 10, width + 14, 22), StreetStyle.CORAL)
			ci.draw_string(font, Vector2(ci.size.x - width - 15, 26), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 13,
				StreetStyle.INK), Vector2(0, 104))
	art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return art
