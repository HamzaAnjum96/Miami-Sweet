extends PhoneApp
## Real Estate: dens and garages for sale. Buying works like any job: pay,
## wait for the closing, collect the keys. Maps opens a listing here when
## you tap a den or garage you don't own, and Back returns to the map.
## Owned dens show their equipment and offer a way back to accepted work.

## The listing to bring forward (a job id), e.g. from Maps or a text.
var highlight := ""
## Job id -> the listing's card and its main button.
var cards: Dictionary = {}
var buy_buttons: Dictionary = {}
var _scroll: ScrollContainer
var _content: VBoxContainer
var _countdowns: Dictionary = {}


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
	_countdowns.clear()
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
	for countdown: Array in _countdowns.values():
		var label: Label = countdown[0]
		if is_instance_valid(label):
			label.text = _timing(countdown[1], countdown[2], now)


func _card(job: AcquireJob, now: int) -> PanelContainer:
	var state: GameState = phone.state
	var city: CityData = phone.apps["maps"].board.city
	var place := city.place(job.place)
	var district := city.district(place.district) if place else null
	var asset := job.asset
	var owned := job.once and state.owns_def(asset.id)
	var owned_den := state.den_at(job.place) if owned and asset.kind == AssetDef.Kind.DEN else {}
	var activity := _den_activity(state, job.place) if not owned_den.is_empty() else {}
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
	var den_owned := not owned_den.is_empty()
	var badge := StreetStyle.label("Owned" if den_owned else Ledger.money(job.price), 16,
		StreetStyle.MINT if den_owned or affordable else StreetStyle.PAPER, StreetStyle.PIXEL)
	badge.name = "OwnedDen" if den_owned else "ListingPrice"
	StreetStyle.fit_pixel(badge, 16, width)
	badge.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var badge_width := StreetStyle.PIXEL.get_string_size(badge.text, HORIZONTAL_ALIGNMENT_LEFT, -1, badge.get_theme_font_size("font_size")).x
	var inline_badge := badge_width <= width * 0.48
	var heading: BoxContainer = StreetStyle.row(8) if inline_badge else StreetStyle.column(3)
	var name_label := StreetStyle.wrap(StreetStyle.label(asset.title, 16, StreetStyle.PAPER, StreetStyle.PIXEL),
		width - (badge_width + 8.0 if inline_badge else 0.0))
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(name_label)
	heading.add_child(badge)
	content.add_child(heading)
	var location := PackedStringArray()
	if district:
		location.append(district.title)
	if place and place.title != asset.title:
		location.append(place.title)
	if not location.is_empty():
		content.add_child(StreetStyle.wrap(StreetStyle.label("  ·  ".join(location), 8, StreetStyle.MUTED, StreetStyle.PIXEL), width))
	var feature := ""
	if den_owned:
		var station := str(owned_den.get("station", ""))
		feature = ProductionCatalog.STATIONS.get(station, "Basic bench")
		var batches := int(owned_den.get("batches", 1))
		if ProductionCatalog.STATIONS.has(station) and batches > 1:
			feature += "  ·  %d× batches" % batches
	elif asset.kind == AssetDef.Kind.DEN:
		feature = "Production site"
	else:
		feature = "%d bay%s for vehicles" % [asset.capacity, "" if asset.capacity == 1 else "s"]
	if not asset.inventory_effect().is_empty():
		feature += "  ·  " + asset.inventory_effect()
	var facts := StreetStyle.column(5)
	var kind_icon := "den" if asset.kind == AssetDef.Kind.DEN else "garage"
	var equipment := StreetStyle.label(feature, 13, StreetStyle.PAPER)
	if den_owned:
		equipment.name = "DenEquipment"
	facts.add_child(_fact(kind_icon, equipment, width))
	if not den_owned:
		facts.add_child(_fact("clock", StreetStyle.label("Closing takes " + Ledger.duration(job.seconds), 13, StreetStyle.PAPER), width))
	elif not activity.is_empty():
		var work := SavedJob.for_display(phone.catalog, activity)
		var status := _countdown(work.title, activity, now)
		status.name = "DenJob"
		facts.add_child(_fact("clock", status, width))
	var rule := ColorRect.new()
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rule.color = StreetStyle.PANEL.lerp(StreetStyle.LINE, 0.6)
	rule.custom_minimum_size.y = 1
	content.add_child(rule)
	content.add_child(facts)
	if den_owned:
		content.add_child(_den_map_button(job, activity, now))
		return card

	var deal := {}
	for c in state.contracts:
		if c.job == job.id:
			deal = c
	var actions := StreetStyle.row(10)
	content.add_child(actions)
	var main: Button
	if owned:
		var ownership := StreetStyle.kicker("OWNED", StreetStyle.MINT, 15)
		ownership.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ownership.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		actions.add_child(ownership)
	elif not deal.is_empty() and now >= int(deal.due):
		main = StreetStyle.button("Collect keys", StreetStyle.MINT, StreetStyle.INK, 16)
		var uid: String = deal.uid
		main.pressed.connect(func() -> void:
			phone.collect(uid)
			refresh(phone.now()))
	elif not deal.is_empty():
		var clock := _countdown("Closing", deal, now)
		clock.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		clock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		actions.add_child(clock)
	else:
		var lock := job.lock(state)
		var why := str(lock.reason) if not lock.is_empty() else job.blocked_reason(state)
		if why.is_empty():
			main = StreetStyle.button("Buy", StreetStyle.GOLD, StreetStyle.INK, 16)
			main.accessibility_name = "Buy %s for %s" % [asset.title, badge.text]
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


func _fact(icon: String, caption: Label, width: float) -> Control:
	var line := StreetStyle.row(7)
	line.add_child(StreetStyle.icon(icon, 16, StreetStyle.GOLD, 1))
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(StreetStyle.wrap(caption, width - 36.0))
	return line


func _countdown(title: String, deal: Dictionary, now: int) -> Label:
	var due := int(deal.due)
	var label := StreetStyle.label(_timing(title, due, now), 13, StreetStyle.MINT if due <= now else StreetStyle.GOLD)
	if due > now:
		_countdowns[deal.uid] = [label, title, due]
	return label


func _timing(title: String, due: int, now: int) -> String:
	var status := "Ready to collect" if due <= now else "ready in " + Ledger.duration(due - now)
	return "%s  ·  %s" % [title, status]


func _den_activity(state: GameState, site: String) -> Dictionary:
	var activity := {}
	for deal in state.contracts:
		if ActionContract.site(deal) == site and (activity.is_empty() or int(deal.due) < int(activity.due)):
			activity = deal
	return activity


func _den_map_button(listing: AcquireJob, deal: Dictionary, now: int) -> Button:
	var idle := deal.is_empty()
	var caption := "Open in Maps" if idle else "View job"
	var fill := StreetStyle.MINT if not idle and int(deal.due) <= now else StreetStyle.VIOLET
	var key := StreetStyle.button(caption, fill, StreetStyle.INK, 16)
	key.name = "DenMap"
	key.custom_minimum_size.y = 44
	key.accessibility_name = ("Open %s in Maps" if idle else "View the job at %s") % listing.asset.title
	var link: String = "maps:" + listing.place if idle else phone.contract_link(deal)
	key.pressed.connect(func() -> void:
		highlight = listing.id
		phone.follow(link))
	return key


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
