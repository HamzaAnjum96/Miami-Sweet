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
	card.add_theme_stylebox_override("panel", StreetStyle.box(StreetStyle.PANEL, 8,
		StreetStyle.CORAL if chosen else StreetStyle.LINE, 2 if chosen else 1))
	card.add_child(StreetStyle.margin(content, 6, 5, 6, 6))
	content.add_child(_art(asset, chosen))
	var title_row := StreetStyle.row(4)
	var name_label := StreetStyle.label(asset.title, 24, StreetStyle.PAPER, StreetStyle.DISPLAY)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Long names wrap so the price keeps its place on a narrow phone.
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_row.add_child(name_label)
	var affordable := state.cash >= job.price
	title_row.add_child(StreetStyle.label(StreetStyle.money(job.price), 24, StreetStyle.MINT if affordable else StreetStyle.PAPER, StreetStyle.DISPLAY))
	content.add_child(title_row)
	content.add_child(StreetStyle.wrap(StreetStyle.label("%s  ·  %s" % [district.title if district else "", place.title if place else ""],
		13, StreetStyle.MUTED), text_width() - 24.0))
	var features := PackedStringArray()
	if asset.kind == AssetDef.Kind.DEN:
		features.append("%d room%s for den work" % [asset.capacity, "" if asset.capacity == 1 else "s"])
	else:
		features.append("%d bay%s for vehicles" % [asset.capacity, "" if asset.capacity == 1 else "s"])
	if not asset.inventory_effect().is_empty():
		features.append(asset.inventory_effect())
	features.append("closing takes " + Ledger.duration(job.seconds))
	content.add_child(StreetStyle.wrap(StreetStyle.label("  ·  ".join(features), 13, StreetStyle.PAPER), text_width() - 24.0))

	var deal := {}
	for c in state.contracts:
		if c.job == job.id:
			deal = c
	var actions := StreetStyle.row(4)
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
		main.custom_minimum_size.y = 32
		main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		actions.add_child(main)
		buy_buttons[job.id] = main
	var on_map := StreetStyle.pill("Map", StreetStyle.PAPER, StreetStyle.PAPER, 13, true)
	on_map.custom_minimum_size = Vector2(40, 32)
	on_map.accessibility_name = "Show %s on the map" % asset.title
	var place_id := job.place
	on_map.pressed.connect(func() -> void: phone.follow("maps:" + place_id))
	actions.add_child(on_map)
	return card


## A little drawing of the property: a block of flats for a den, a roller
## door for a garage, against an evening sky.
func _art(asset: AssetDef, chosen: bool) -> Control:
	var is_den := asset.kind == AssetDef.Kind.DEN
	var tall := asset.capacity
	return Painted.new(func(ci: Control) -> void:
		var w := floorf(ci.size.x)
		var h := floorf(ci.size.y)
		var bands := [Color("#2a1846"), Color("#4a2058"), Color("#8a2f66"), Color("#d4587a"), Color("#ff9f6b")]
		for k in bands.size():
			ci.draw_rect(Rect2(0, floorf(h * 0.8 * k / bands.size()), w, ceilf(h * 0.8 / bands.size())), bands[k])
		PinLayer.disc(ci, Vector2(floorf(w * 0.78), floorf(h * 0.66)), int(h * 0.2), Color("#ffc37a"))
		for k in 3:
			ci.draw_rect(Rect2(floorf(w * 0.78) - h * 0.2, floorf(h * 0.6) + k * 3, h * 0.4 + 1, 1), Color("#d4587a"))
		ci.draw_rect(Rect2(0, floorf(h * 0.8), w, h - floorf(h * 0.8)), Color("#160f2a"))
		var base := floorf(h * 0.8)
		if is_den:
			var bw := floorf(w * (0.24 + 0.05 * tall))
			var bh := floorf(h * (0.36 + 0.1 * tall))
			var x := floorf(w * 0.12)
			ci.draw_rect(Rect2(x, base - bh, bw, bh), Color("#241c35"))
			ci.draw_rect(Rect2(x, base - bh, bw, 1), Color("#4a3d73"))
			for row in floori((bh - 4) / 4.0):
				for col in floori((bw - 3) / 4.0):
					var lit := (row * 3 + col * 5) % 4 != 0
					ci.draw_rect(Rect2(x + 3 + col * 4, base - bh + 3 + row * 4, 2, 2),
						Color("#ffd38c") if lit else Color("#3a2d52"))
		else:
			var gw := floorf(w * 0.42)
			var x := floorf(w * 0.1)
			ci.draw_rect(Rect2(x, floorf(h * 0.36), gw, base - floorf(h * 0.36)), Color("#241c35"))
			var door_w := floorf((gw - 4) / tall)
			for k in tall:
				var door := Rect2(x + 2 + k * door_w, floorf(h * 0.5), door_w - 2, base - floorf(h * 0.5))
				ci.draw_rect(door, Color("#3a2d52"))
				for sy in range(int(door.position.y) + 2, int(door.end.y), 3):
					ci.draw_rect(Rect2(door.position.x, sy, door.size.x, 1), Color("#57465f"))
		if chosen:
			var tag := "FROM MAPS"
			var f: Font = StreetStyle.SMALL
			var tw := ceilf(f.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x)
			ci.draw_rect(Rect2(w - tw - 10, 4, tw + 6, 11), StreetStyle.CORAL)
			ci.draw_string(f, Vector2(w - tw - 7, 13), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, StreetStyle.INK), Vector2(0, 56))
