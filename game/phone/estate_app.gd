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
	_content.add_child(section("Listings from Dina Reyes"))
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
	var layout := StreetStyle.column(0)
	var card := PanelContainer.new()
	card.name = "Listing_" + job.id
	var edge := StreetStyle.PANEL.lerp(StreetStyle.CORAL if chosen else StreetStyle.LINE, 0.6)
	card.add_theme_stylebox_override("panel", StreetStyle.box(StreetStyle.PANEL, 6, edge, 1))
	card.add_child(layout)
	layout.add_child(StreetStyle.margin(_art(asset, chosen), 2, 2, 2, 0))
	var content := StreetStyle.column(8)
	layout.add_child(StreetStyle.margin(content, 12, 10, 12, 12))
	var width := text_width() - 24.0
	var affordable := state.cash >= job.price
	var price := StreetStyle.label(Ledger.money(job.price), 16, StreetStyle.MINT if affordable else StreetStyle.PAPER, StreetStyle.PIXEL)
	price.name = "ListingPrice"
	StreetStyle.fit_pixel(price, 16, width)
	price.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var price_width := StreetStyle.PIXEL.get_string_size(price.text, HORIZONTAL_ALIGNMENT_LEFT, -1, price.get_theme_font_size("font_size")).x
	var inline_price := price_width <= width * 0.48
	var heading: BoxContainer = StreetStyle.row(8) if inline_price else StreetStyle.column(3)
	var name_label := StreetStyle.wrap(StreetStyle.label(asset.title, 16, StreetStyle.PAPER, StreetStyle.PIXEL),
		width - (price_width + 8.0 if inline_price else 0.0))
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(name_label)
	heading.add_child(price)
	content.add_child(heading)
	var location := PackedStringArray()
	if district:
		location.append(district.title)
	if place and place.title != asset.title:
		location.append(place.title)
	if not location.is_empty():
		content.add_child(StreetStyle.wrap(StreetStyle.label("  ·  ".join(location), 8, StreetStyle.MUTED, StreetStyle.PIXEL), width))
	var feature := ""
	if asset.kind == AssetDef.Kind.DEN:
		feature = "%d room%s for den work" % [asset.capacity, "" if asset.capacity == 1 else "s"]
	else:
		feature = "%d bay%s for vehicles" % [asset.capacity, "" if asset.capacity == 1 else "s"]
	if not asset.inventory_effect().is_empty():
		feature += "  ·  " + asset.inventory_effect()
	var facts := StreetStyle.column(5)
	var kind_icon := "den" if asset.kind == AssetDef.Kind.DEN else "garage"
	for fact in [[kind_icon, feature], ["clock", "Closing takes " + Ledger.duration(job.seconds)]]:
		var line := StreetStyle.row(7)
		line.add_child(StreetStyle.icon(fact[0], 16, StreetStyle.GOLD, 1))
		var caption := StreetStyle.wrap(StreetStyle.label(fact[1], 13, StreetStyle.PAPER), width - 36.0)
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(caption)
		facts.add_child(line)
	var rule := ColorRect.new()
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rule.color = StreetStyle.PANEL.lerp(StreetStyle.LINE, 0.6)
	rule.custom_minimum_size.y = 1
	content.add_child(rule)
	content.add_child(facts)

	var deal := {}
	for c in state.contracts:
		if c.job == job.id:
			deal = c
	var actions := StreetStyle.row(10)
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
			main = StreetStyle.button("Buy", StreetStyle.GOLD, StreetStyle.INK, 16)
			main.accessibility_name = "Buy %s for %s" % [asset.title, price.text]
			var id := job.id
			main.pressed.connect(func() -> void:
				var result: String = phone.start_job(id)
				if result.is_empty():
					refresh(phone.now()))
		else:
			main = StreetStyle.button("Locked  ·  " + why if why.begins_with("Reach") else why, StreetStyle.SURFACE, StreetStyle.MUTED, 15)
			StreetStyle.set_type(main, StreetStyle.BODY_MEDIUM, 13)
			main.disabled = true
	if main:
		main.custom_minimum_size.y = 44
		main.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		actions.add_child(main)
		buy_buttons[job.id] = main
	var on_map := StreetStyle.pill("Map", StreetStyle.MINT, StreetStyle.MINT, 16, true)
	on_map.custom_minimum_size = Vector2(72, 44)
	on_map.accessibility_name = "Show %s on the map" % asset.title
	var place_id := job.place
	on_map.pressed.connect(func() -> void: phone.follow("maps:" + place_id))
	actions.add_child(on_map)
	return card


## The property in its street, cut from the map in the light the map has now,
## with a FROM MAPS tag when Maps sent you here. One map pixel is one unit.
func _art(asset: AssetDef, chosen: bool) -> Control:
	var art := StreetStyle.picture(listing_picture(asset, phone.local_hour(phone.now())), 122, 1)
	art.name = "Picture"
	var kind := StreetStyle.badge("Den" if asset.kind == AssetDef.Kind.DEN else "Garage", StreetStyle.GOLD)
	art.add_child(kind)
	kind.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT, Control.PRESET_MODE_MINSIZE, 7)
	if chosen:
		var tag := StreetStyle.badge("From Maps", StreetStyle.CORAL)
		art.add_child(tag)
		tag.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 8)
		tag.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	return art


## The listing picture for an hour: the baked time of day that lights the map most then.
static func listing_picture(asset: AssetDef, hour: float) -> Texture2D:
	if asset.listing_times.size() != 4:
		return asset.listing_art
	var weights := IsoLight.key_weights(hour)
	var best := 0
	for k in 4:
		if weights[k] > weights[best]:
			best = k
	return asset.listing_times[best]
