extends Control
## The main screen: header, the city map, the card for the selected place and
## the Map / Inventory tabs. Game rules live in the Job classes and JobRunner;
## this script shows the state and turns taps into start and collect.

const StreetStyle = preload("res://game/skin.gd")
const Board = preload("res://game/map_board.gd")
const TUTORIAL := ["tut_meet", "tut_pickup", "tut_sale"]
## Suggested next stop once the tutorial's first sale is done.
const AFTER_TUTORIAL := "tide_pier"
const RECEIPT_HINT := "Tap a pin on the map to see its jobs."

## Folder for the save slots. Tests point this somewhere temporary.
var save_dir := "user://"
## A fixed unix time for tests; -1 uses the device clock.
var now_override := -1

var store: SaveStore
var state: GameState
var catalog: Dictionary
var runner: JobRunner
var events: GameEvents
var selected := ""
var tab := "map"
## Receipt shown on the card right after a collection.
var notice := ""

var safe := MarginContainer.new()
var board: Control
var body := VBoxContainer.new()
var card := PanelContainer.new()
var card_content := VBoxContainer.new()
var inventory := ScrollContainer.new()
var inventory_content := VBoxContainer.new()
var wallet: Label
var level_label: Label
## The card's main button: the first job that can be started or collected.
var action_button: Button
## Contract uid -> its countdown label on the card.
var clock_labels: Dictionary = {}
## The block grid on the Inventory tab, and perk id -> its Learn button.
var inventory_grid: InventoryGrid
var perk_buttons: Dictionary = {}
var nav_buttons: Dictionary = {}
var credits: AcceptDialog
var _last_second := -1
var _announced: Dictionary = {}


func _ready() -> void:
	catalog = Catalog.load_jobs()
	store = SaveStore.new(save_dir)
	state = store.load_state()
	events = GameEvents.new()
	add_child(events)
	runner = JobRunner.new(state, catalog, events, store.save)
	var background := ColorRect.new()
	background.color = StreetStyle.INK
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(safe)
	safe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	body.add_theme_constant_override("separation", 0)
	safe.add_child(body)
	_build_header()
	board = Board.new()
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.custom_minimum_size.y = 150
	body.add_child(board)
	board.place_pressed.connect(_select)
	var edge := ColorRect.new()
	edge.color = StreetStyle.CORAL
	edge.custom_minimum_size.y = 2
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(edge)
	card.add_theme_stylebox_override("panel", StreetStyle.box(StreetStyle.PANEL))
	body.add_child(card)
	card_content.add_theme_constant_override("separation", 6)
	card.add_child(StreetStyle.margin(card_content, 16, 10, 16, 12))
	inventory.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inventory.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(inventory)
	inventory_content.add_theme_constant_override("separation", 12)
	var padding := StreetStyle.margin(inventory_content, 18, 16, 18, 18)
	padding.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inventory.add_child(padding)
	_build_nav()
	resized.connect(_safe_area)
	_safe_area()
	selected = _opening_place()
	_refresh()
	if not selected.is_empty():
		board.focus(selected, true)


func _now() -> int:
	return now_override if now_override >= 0 else floori(Time.get_unix_time_from_system())


## Where to open: a job ready to collect, the next tutorial step, a running job, or nowhere.
func _opening_place() -> String:
	var now := _now()
	for deal in state.contracts:
		if now >= int(deal.due):
			return deal.place
	var step := _tutorial_step()
	if step >= 0:
		return catalog[TUTORIAL[step]].place
	return state.contracts[0].place if not state.contracts.is_empty() else ""


func _tutorial_step() -> int:
	for k in TUTORIAL.size():
		if not state.flags.get("done:" + TUTORIAL[k], false):
			return k
	return -1


func _safe_area() -> void:
	if OS.get_name() != "Android" or get_window().size.x <= 0:
		return
	var rect := DisplayServer.get_display_safe_area()
	var win := get_window().size
	var ratio := size / Vector2(win)
	safe.add_theme_constant_override("margin_left", roundi(maxi(rect.position.x, 0) * ratio.x))
	safe.add_theme_constant_override("margin_top", roundi(maxi(rect.position.y, 0) * ratio.y))
	safe.add_theme_constant_override("margin_right", roundi(maxi(win.x - rect.end.x, 0) * ratio.x))
	safe.add_theme_constant_override("margin_bottom", roundi(maxi(win.y - rect.end.y, 0) * ratio.y))


func _build_header() -> void:
	var row := StreetStyle.row(9)
	body.add_child(StreetStyle.margin(row, 15, 9, 16, 8))
	var emblem := TextureRect.new()
	emblem.texture = preload("res://assets/icon.svg")
	emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	emblem.custom_minimum_size = Vector2(43, 43)
	row.add_child(emblem)
	var names := StreetStyle.column(-3)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(names)
	names.add_child(StreetStyle.label("MIAMI SWEET", 29, StreetStyle.PAPER, StreetStyle.DISPLAY))
	level_label = StreetStyle.label("", 11, StreetStyle.CORAL)
	names.add_child(level_label)
	var money := StreetStyle.column(-3)
	row.add_child(money)
	var caption := StreetStyle.label("WALLET", 12, StreetStyle.MUTED, StreetStyle.DISPLAY)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	money.add_child(caption)
	wallet = StreetStyle.label("", 25, StreetStyle.MINT, StreetStyle.DISPLAY)
	wallet.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	money.add_child(wallet)


func _build_nav() -> void:
	var nav := StreetStyle.row(6)
	body.add_child(StreetStyle.margin(nav, 10, 3, 10, 3))
	for item in [["map", "Map"], ["inventory", "Inventory"]]:
		var key: String = item[0]
		var b := StreetStyle.button(item[1], StreetStyle.INK, StreetStyle.PAPER)
		b.name = key.capitalize() + "Tab"
		b.icon = StreetStyle.ICONS[key]
		b.add_theme_constant_override("icon_max_width", 18)
		b.add_theme_constant_override("h_separation", 7)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_open_tab.bind(key))
		nav.add_child(b)
		nav_buttons[key] = b


func _open_tab(value: String) -> void:
	tab = value
	_refresh()


func _select(id: String) -> void:
	selected = id
	tab = "map"
	notice = ""
	board.focus(id)
	_refresh()


func _process(_delta: float) -> void:
	var now := _now()
	if now == _last_second or state.contracts.is_empty():
		return
	_last_second = now
	var newly_ready := false
	for deal in state.contracts:
		if now >= int(deal.due) and not _announced.has(deal.uid):
			_announced[deal.uid] = true
			events.job_ready.emit(deal)
			newly_ready = true
	if newly_ready:
		_refresh()
		return
	_show_pins(now)
	for deal in state.contracts:
		var clock: Label = clock_labels.get(deal.uid)
		if is_instance_valid(clock):
			clock.text = "Ready in " + Ledger.duration(maxi(0, int(deal.due) - now))


func _refresh() -> void:
	var now := _now()
	var lvl := state.level()
	wallet.text = "$%d" % state.cash
	level_label.text = "Level %d  ·  %d/%d rep" % [lvl, state.rep, GameState.LEVELS[lvl]] \
		if lvl < GameState.LEVELS.size() else "Level %d  ·  %d rep" % [lvl, state.rep]
	if state.perk_points() > 0:
		level_label.text += "  ·  %d perk point%s" % [state.perk_points(), "" if state.perk_points() == 1 else "s"]
	nav_buttons["inventory"].text = "Inventory  %d/%d" % [state.inventory.used(state), state.inventory.capacity(state)]
	var is_map := tab == "map"
	board.visible = is_map
	card.visible = is_map
	inventory.visible = not is_map
	for key: String in nav_buttons:
		var b: Button = nav_buttons[key]
		b.add_theme_stylebox_override("normal", StreetStyle.box(StreetStyle.SURFACE if key == tab else StreetStyle.INK, 9))
		b.add_theme_color_override("font_color", StreetStyle.MINT if key == tab else StreetStyle.MUTED)
	_show_pins(now)
	clock_labels.clear()
	action_button = null
	if is_map:
		_build_card(now)
	else:
		_build_inventory(now)


func _show_pins(now: int) -> void:
	var states := {}
	var progress := {}
	for p in board.city.places:
		states[p.id] = JobBoard.pin(p.id, state, catalog, now)
	for deal in state.contracts:
		progress[deal.place] = clampf(float(now - int(deal.started)) / maxf(1.0, float(deal.seconds)), 0.0, 1.0)
	board.show_state(states, progress, selected, state.level())


func _build_card(now: int) -> void:
	StreetStyle.clear(card_content)
	if store.locked:
		_heading("SAVE", "Progress unavailable", store.error)
		return
	if selected.is_empty():
		_heading("MAREA", "Pick a place", state.receipt if not state.receipt.is_empty() else RECEIPT_HINT)
		return
	var place: PlaceDef = board.city.place(selected)
	var step := _tutorial_step()
	var kicker: String = place.title.to_upper()
	if step >= 0:
		kicker = "FIRST JOB   /   %d OF 3     ·     %s" % [step + 1, kicker]
	card_content.add_child(StreetStyle.label(kicker, 13, StreetStyle.CORAL, StreetStyle.DISPLAY))
	if not notice.is_empty():
		var done := StreetStyle.label(notice, 13, StreetStyle.MINT)
		_wrap(done)
		card_content.add_child(done)
	var rows := JobBoard.at(selected, state, catalog, now)
	if rows.is_empty():
		var empty := StreetStyle.label("Nothing for you here right now.", 14, StreetStyle.MUTED)
		card_content.add_child(empty)
	for k in mini(rows.size(), 3):
		_job_row(rows[k], now, k == 0)
	if not store.error.is_empty():
		var msg := StreetStyle.label(store.error, 12, StreetStyle.GOLD)
		_wrap(msg)
		card_content.add_child(msg)


func _job_row(row: Dictionary, now: int, first: bool) -> void:
	var job: Job = row.job
	var status: int = row.status
	var locked := status == JobBoard.Status.LOCKED
	var top := StreetStyle.row(8)
	card_content.add_child(top)
	var title := StreetStyle.label(job.title, 26 if first else 20, StreetStyle.MUTED if locked else StreetStyle.PAPER, StreetStyle.DISPLAY)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_wrap(title)
	top.add_child(title)
	top.add_child(StreetStyle.label(job.kind(), 12, StreetStyle.MUTED, StreetStyle.DISPLAY))
	if locked:
		card_content.add_child(StreetStyle.label("Locked  ·  " + str(row.reason), 13, StreetStyle.MUTED))
		return
	if first and not job.blurb.is_empty() and status != JobBoard.Status.READY:
		var blurb := StreetStyle.label(job.blurb, 13, StreetStyle.MUTED)
		_wrap(blurb)
		card_content.add_child(blurb)
	var deal: Dictionary = row.get("contract", job.quote(state))
	var terms := _terms(deal, job)
	if not terms.is_empty():
		var line := StreetStyle.label(terms, 13, StreetStyle.MINT)
		_wrap(line)
		card_content.add_child(line)
	match status:
		JobBoard.Status.READY:
			_button("Collect", _collect.bind(str(deal.uid), state.revision), StreetStyle.MINT)
		JobBoard.Status.RUNNING:
			var clock := StreetStyle.label("Ready in " + Ledger.duration(maxi(0, int(deal.due) - now)), 15, StreetStyle.MINT)
			card_content.add_child(clock)
			clock_labels[deal.uid] = clock
		JobBoard.Status.AVAILABLE:
			_button(job.action(), _start.bind(job.id, state.revision), StreetStyle.CORAL)
		JobBoard.Status.BLOCKED:
			var b := _button(str(row.reason), Callable(), StreetStyle.SURFACE)
			b.disabled = true


## "Pay $30  →  get 3 baggies  ·  20 sec  ·  75% clean"
func _terms(deal: Dictionary, job: Job) -> String:
	var parts := PackedStringArray()
	var pay := Ledger.describe(deal.cost, "")
	var get_text := Ledger.describe(deal.reward, "")
	if not pay.is_empty():
		parts.append("Pay " + pay)
	if not get_text.is_empty():
		parts.append(("→  get " if not pay.is_empty() else "Get ") + get_text)
	if int(deal.seconds) > 0:
		parts.append(Ledger.duration(int(deal.seconds)))
	if job is StreetJob:
		parts.append("%d%% clean" % roundi(float(deal.odds) * 100.0))
	return "   ".join(parts)


## Wraps a label at the card's current width from the start. A new wrapping
## label with no width yet would ask for one word per line for a frame,
## which can push the tabs off a small screen.
func _wrap(label: Label) -> void:
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size.x = maxf(card_content.size.x, 240.0)


func _button(caption: String, handler: Callable, fill: Color) -> Button:
	var b := StreetStyle.button(caption, fill, StreetStyle.INK if fill != StreetStyle.SURFACE else StreetStyle.MUTED, 16)
	b.name = "JobAction"
	if handler.is_valid():
		b.pressed.connect(handler)
		if action_button == null:
			action_button = b
	card_content.add_child(b)
	return b


func _heading(kicker: String, title: String, copy: String) -> void:
	card_content.add_child(StreetStyle.label(kicker, 13, StreetStyle.CORAL, StreetStyle.DISPLAY))
	card_content.add_child(StreetStyle.label(title, 28, StreetStyle.PAPER, StreetStyle.DISPLAY))
	var desc := StreetStyle.label(copy, 14, StreetStyle.MUTED)
	_wrap(desc)
	card_content.add_child(desc)


func _start(id: String, revision: int) -> void:
	if state.revision != revision:
		return
	var now := _now()
	var level_before := state.level()
	notice = ""
	if runner.start(id, now).is_empty() and catalog[id].seconds == 0:
		# Instant jobs, like the tutorial's, collect straight away.
		for deal in state.contracts:
			if deal.job == id:
				runner.settle(deal.uid, now)
				notice = "Done  ·  " + state.receipt
				break
		if id in TUTORIAL:
			var step := _tutorial_step()
			selected = catalog[TUTORIAL[step]].place if step >= 0 else AFTER_TUTORIAL
			board.focus(selected)
	_note_level(level_before)
	_refresh()


func _collect(uid: String, revision: int) -> void:
	if state.revision != revision:
		return
	var level_before := state.level()
	if not runner.settle(uid, _now()).is_empty():
		notice = "Collected  ·  " + state.receipt
	_note_level(level_before)
	_refresh()


func _note_level(before: int) -> void:
	if state.level() > before:
		notice += "\nLevel %d! A perk point is waiting in Inventory." % state.level()


func _learn(perk_id: String, revision: int) -> void:
	if state.revision != revision:
		return
	runner.learn(perk_id)
	_refresh()


func _build_inventory(now: int) -> void:
	StreetStyle.clear(inventory_content)
	perk_buttons.clear()
	var inv := state.inventory
	inventory_content.add_child(StreetStyle.label("Inventory", 32, StreetStyle.PAPER, StreetStyle.DISPLAY))
	var summary := "%s  ·  %s\n%d of %d blocks used" % [Ledger.label("baggie", state.count("baggie")),
		Ledger.label("brick", state.count("brick")), inv.used(state), inv.capacity(state)]
	if inv.reserved(state) > 0:
		summary += "  ·  %d held for jobs" % inv.reserved(state)
	summary += "\n%s  ·  %s" % [_per_block("baggie"), _per_block("brick")]
	var line := StreetStyle.label(summary, 14, StreetStyle.MUTED)
	_wrap(line)
	inventory_content.add_child(line)
	inventory_grid = InventoryGrid.new()
	inventory_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inventory_content.add_child(inventory_grid)
	inventory_grid.show_cells(inv.layout(state))
	var sources := inv.sources(state)
	if sources.size() > 1:
		var legend := StreetStyle.label("\n".join(sources), 12, StreetStyle.MUTED)
		_wrap(legend)
		inventory_content.add_child(legend)

	var points := state.perk_points()
	inventory_content.add_child(StreetStyle.label("PERKS  ·  %d point%s to spend" % [points, "" if points == 1 else "s"],
		14, StreetStyle.CORAL, StreetStyle.DISPLAY))
	var perks: Array = inv.perks.values()
	perks.sort_custom(func(a: PerkDef, b: PerkDef) -> bool: return a.min_level < b.min_level)
	for perk: PerkDef in perks:
		var row := StreetStyle.row(12)
		var text := StreetStyle.column(1)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.add_child(StreetStyle.label("%s  %d/%d" % [perk.title, state.rank(perk.id), perk.max_rank], 17))
		var effect := StreetStyle.label(perk.effect() + "  ·  " + perk.blurb, 12, StreetStyle.MUTED)
		_wrap(effect)
		text.add_child(effect)
		row.add_child(text)
		var why := perk.blocked_reason(state)
		if why.is_empty():
			var learn := StreetStyle.button("Learn", StreetStyle.CORAL, StreetStyle.INK, 14)
			learn.custom_minimum_size = Vector2(88, 44)
			learn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			learn.pressed.connect(_learn.bind(perk.id, state.revision))
			row.add_child(learn)
			perk_buttons[perk.id] = learn
		else:
			var reason := StreetStyle.label(why, 12, StreetStyle.MINT if why == "Maxed" else StreetStyle.MUTED)
			reason.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(reason)
		inventory_content.add_child(_panel(row))

	if not state.assets.is_empty():
		inventory_content.add_child(StreetStyle.label("YOUR TOOLS", 14, StreetStyle.CORAL, StreetStyle.DISPLAY))
		for asset in state.assets:
			var tool_row := StreetStyle.row(14)
			var name_label := StreetStyle.label(str(asset.get("title", asset.def)), 17)
			name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tool_row.add_child(name_label)
			var what: String = ["%d den slot%s", "%d garage bay%s", "Vehicle"][int(asset.kind)]
			if int(asset.kind) != AssetDef.Kind.VEHICLE:
				what = what % [int(asset.capacity), "" if int(asset.capacity) == 1 else "s"]
			var def: AssetDef = inv.assets.get(asset.def)
			if def and not def.inventory_effect().is_empty():
				what += "\n" + def.inventory_effect()
			var detail := StreetStyle.label(what, 13, StreetStyle.MUTED)
			detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			tool_row.add_child(detail)
			inventory_content.add_child(_panel(tool_row))
	if not state.contracts.is_empty():
		inventory_content.add_child(StreetStyle.label("ON THE JOB", 14, StreetStyle.CORAL, StreetStyle.DISPLAY))
		for deal in state.contracts:
			var job: Job = catalog.get(deal.job)
			var left := int(deal.due) - now
			var b := StreetStyle.button("%s  ·  %s" % [job.title if job else str(deal.job),
				"ready" if left <= 0 else Ledger.duration(left)], StreetStyle.SURFACE, StreetStyle.PAPER)
			b.pressed.connect(_select.bind(str(deal.place)))
			inventory_content.add_child(b)
	inventory_content.add_child(StreetStyle.label("LAST RECEIPT", 14, StreetStyle.CORAL, StreetStyle.DISPLAY))
	var receipt := StreetStyle.label("Your first job starts at the Night Window." if state.receipt.is_empty() else state.receipt, 15)
	_wrap(receipt)
	inventory_content.add_child(receipt)
	var licence := StreetStyle.button("Credits and licences", StreetStyle.SURFACE, StreetStyle.MUTED, 13)
	licence.pressed.connect(_show_credits)
	inventory_content.add_child(licence)


## "3 baggies to a block".
func _per_block(item: String) -> String:
	return Ledger.label(item, state.inventory.stack_limit(state, item)) + " to a block"


func _panel(content: Control) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", StreetStyle.box(StreetStyle.PANEL, 12, StreetStyle.LINE, 1))
	panel.add_child(StreetStyle.margin(content, 15, 9, 15, 9))
	return panel


func _show_credits() -> void:
	if is_instance_valid(credits):
		credits.popup_centered()
		return
	credits = AcceptDialog.new()
	credits.title = "Credits and licences"
	add_child(credits)
	var copy := TextEdit.new()
	copy.editable = false
	copy.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	copy.custom_minimum_size = Vector2(250, 280)
	copy.text = "Miami Sweet\n\nGodot Engine\n" + Engine.get_license_text()
	for part in Engine.get_copyright_info():
		copy.text += "\n\n" + str(part["name"])
		for info in part["parts"]:
			for line in info["copyright"]:
				copy.text += "\n" + str(line)
			copy.text += "\n" + str(info["license"])
	var licences := Engine.get_license_info()
	for key in licences:
		copy.text += "\n\n" + str(key) + "\n" + str(licences[key])
	for path in ["res://assets/fonts/Barlow-OFL.txt", "res://assets/fonts/DM-Sans-OFL.txt"]:
		copy.text += "\n\n" + FileAccess.get_file_as_string(path)
	credits.add_child(copy)
	credits.popup_centered(Vector2i(300, 350))


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree():
		if is_instance_valid(credits) and credits.visible:
			credits.hide()
		elif tab == "inventory":
			_open_tab("map")
		else:
			get_tree().quit()
