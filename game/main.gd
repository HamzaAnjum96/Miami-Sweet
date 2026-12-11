extends Control

const StreetStyle=preload("res://game/skin.gd")
const Jobs=preload("res://game/jobs.gd")
const Progress=preload("res://game/progress.gd")
const Board=preload("res://game/map_board.gd")
var progress: RefCounted
var selected := ""
var tab := "map"
var safe := MarginContainer.new()
var board: Control
var body := VBoxContainer.new()
var card := PanelContainer.new()
var card_content := VBoxContainer.new()
var inventory := ScrollContainer.new()
var inventory_content := VBoxContainer.new()
var wallet: Label
var level_label: Label
var action_button: Button
var clock_label: Label
var nav_buttons: Dictionary={}
var last_second := -1
var was_ready := false
var credits: AcceptDialog

func _ready() -> void:
	if progress == null:
		progress=Progress.new()
	selected=progress.current_spot()
	var background:=ColorRect.new()
	background.color=StreetStyle.INK
	background.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(safe)
	safe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	body.add_theme_constant_override("separation",0)
	safe.add_child(body)
	_build_header()
	board=Board.new()
	board.size_flags_vertical=Control.SIZE_EXPAND_FILL
	board.custom_minimum_size.y=140
	body.add_child(board)
	board.spot_pressed.connect(_select)
	card.add_theme_stylebox_override("panel",StreetStyle.box(StreetStyle.PANEL))
	body.add_child(card)
	card_content.add_theme_constant_override("separation",4)
	card.add_child(StreetStyle.margin(card_content,16,10,16,10))
	inventory.size_flags_vertical=Control.SIZE_EXPAND_FILL
	inventory.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(inventory)
	inventory_content.add_theme_constant_override("separation",12)
	var padding:=StreetStyle.margin(inventory_content,18,16,18,18)
	padding.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	inventory.add_child(padding)
	_build_nav()
	resized.connect(_safe_area)
	_safe_area()
	_refresh()

func _safe_area() -> void:
	if OS.get_name()!="Android" or get_window().size.x<=0:
		return
	var rect:=DisplayServer.get_display_safe_area()
	var win:=get_window().size
	var ratio:=size/Vector2(win)
	safe.add_theme_constant_override("margin_left",roundi(maxi(rect.position.x,0)*ratio.x))
	safe.add_theme_constant_override("margin_top",roundi(maxi(rect.position.y,0)*ratio.y))
	safe.add_theme_constant_override("margin_right",roundi(maxi(win.x-rect.end.x,0)*ratio.x))
	safe.add_theme_constant_override("margin_bottom",roundi(maxi(win.y-rect.end.y,0)*ratio.y))

func _build_header() -> void:
	var row:=StreetStyle.row(9)
	body.add_child(StreetStyle.margin(row,15,9,16,8))
	var emblem:=TextureRect.new()
	emblem.texture=preload("res://assets/icon.svg")
	emblem.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	emblem.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	emblem.custom_minimum_size=Vector2(43,43)
	row.add_child(emblem)
	var names:=StreetStyle.column(-3)
	names.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	row.add_child(names)
	names.add_child(StreetStyle.label("MIAMI SWEET",29,StreetStyle.PAPER,StreetStyle.DISPLAY))
	level_label=StreetStyle.label("",11,StreetStyle.CORAL)
	names.add_child(level_label)
	var money:=StreetStyle.column(-3)
	row.add_child(money)
	var caption:=StreetStyle.label("WALLET",12,StreetStyle.MUTED,StreetStyle.DISPLAY)
	caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	money.add_child(caption)
	wallet=StreetStyle.label("",25,StreetStyle.MINT,StreetStyle.DISPLAY)
	wallet.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	money.add_child(wallet)

func _build_nav() -> void:
	var nav:=StreetStyle.row(6)
	body.add_child(StreetStyle.margin(nav,10,3,10,3))
	for item in [["map","Map"],["inventory","Inventory"]]:
		var key: String=item[0]
		var b:=StreetStyle.button(item[1],StreetStyle.INK,StreetStyle.PAPER)
		b.name=key.capitalize()+"Tab"
		b.icon=StreetStyle.ICONS[key]
		b.add_theme_constant_override("icon_max_width",18)
		b.add_theme_constant_override("h_separation",7)
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.pressed.connect(_open_tab.bind(key))
		nav.add_child(b)
		nav_buttons[key]=b

func _open_tab(value: String) -> void:
	tab=value
	_refresh()

func _select(id: String) -> void:
	selected=id
	tab="map"
	_refresh()

func _now() -> int:
	return floori(Time.get_unix_time_from_system())

func _process(_delta: float) -> void:
	if progress==null or progress.data.active.is_empty():
		return
	var now:=_now()
	if last_second==now:
		return
	last_second=now
	var remaining:=maxi(0,int(progress.data.active.due)-now)
	if (remaining==0)!=was_ready:
		_refresh()
	elif is_instance_valid(clock_label) and remaining>0:
		clock_label.text="Ready in %s" % Jobs.duration(remaining)

func _refresh() -> void:
	var data: Dictionary=progress.data
	var tier:=Jobs.level(int(data.jobs_done))
	wallet.text="$%d" % int(data.cash)
	level_label.text="Level %d  ·  %d/%d jobs" % [tier,int(data.jobs_done),int(Jobs.THRESHOLDS[tier])] if tier<Jobs.THRESHOLDS.size() else "Level %d  ·  %d jobs" % [tier,int(data.jobs_done)]
	var is_map:=tab=="map"
	board.visible=is_map
	card.visible=is_map
	inventory.visible=not is_map
	for key in nav_buttons:
		var b: Button=nav_buttons[key]
		b.add_theme_stylebox_override("normal",StreetStyle.box(StreetStyle.SURFACE if key==tab else StreetStyle.INK,9))
		b.add_theme_color_override("font_color",StreetStyle.MINT if key==tab else StreetStyle.MUTED)
	var in_tutorial:bool=int(data.tutorial)<Jobs.INTRO.size()
	var has_job:bool=not data.active.is_empty()
	was_ready=has_job and _now()>=int(data.active.due)
	var goal: String=progress.current_spot() if in_tutorial or has_job else ""
	board.show_state(selected,goal,was_ready,in_tutorial)
	clock_label=null
	action_button=null
	if is_map:
		_build_card(data,in_tutorial)
	else:
		_build_inventory(data)

func _heading(parent: VBoxContainer, kicker: String, title: String, copy: String) -> void:
	parent.add_child(StreetStyle.label(kicker,13,StreetStyle.CORAL,StreetStyle.DISPLAY))
	parent.add_child(StreetStyle.label(title,28,StreetStyle.PAPER,StreetStyle.DISPLAY))
	var desc:=StreetStyle.label(copy,14,StreetStyle.MUTED)
	desc.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(desc)

func _card_button(caption: String, handler: Callable, enabled:=true) -> void:
	var b:=StreetStyle.button(caption,StreetStyle.CORAL,StreetStyle.INK,16)
	b.name="JobAction"
	b.disabled=not enabled
	if handler.is_valid():
		b.pressed.connect(handler)
	card_content.add_child(b)
	action_button=b

func _build_card(data: Dictionary, in_tutorial: bool) -> void:
	StreetStyle.clear(card_content)
	if progress.locked:
		_heading(card_content,"SAVE","Progress unavailable",progress.error)
		return
	if in_tutorial:
		var step:=int(data.tutorial)
		var id: String=Jobs.INTRO[step]
		var info: Dictionary=Jobs.INTRO_TEXT[step]
		if selected!=id:
			_heading(card_content,"FIRST JOB   /   %d OF 3" % (step+1),"Next stop: "+str(Jobs.JOBS[id].place),data.receipt if selected.is_empty() else "Finish your first job to open this activity.")
			_card_button("Select "+str(Jobs.JOBS[id].place),_select.bind(id))
		else:
			_heading(card_content,"FIRST JOB   /   %d OF 3     ·     %s" % [step+1,str(Jobs.JOBS[id].place).to_upper()],info.name,info.description)
			_card_button(info.verb,_intro.bind(id,int(data.revision)))
	elif selected.is_empty():
		_heading(card_content,"JOB RECEIPT","Choose your next job",data.receipt)
		_card_button("View a pickup",_select.bind("pickup"))
	elif not data.active.is_empty() and data.active.id==selected:
		_active_card(data)
	else:
		_offer_card(data)
	if not progress.error.is_empty():
		var msg:=StreetStyle.label(progress.error,12,StreetStyle.GOLD)
		msg.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		card_content.add_child(msg)

func _active_card(data: Dictionary) -> void:
	var job: Dictionary=data.active
	var remaining:=maxi(0,int(job.due)-_now())
	var cap:=("READY TO COLLECT" if remaining==0 else "IN PROGRESS")+"     ·     "+str(Jobs.JOBS[selected].place).to_upper()
	_heading(card_content,cap,Jobs.JOBS[selected].name,_quote_line(job))
	if remaining>0:
		clock_label=StreetStyle.label("Ready in %s" % Jobs.duration(remaining),14,StreetStyle.MINT)
		card_content.add_child(clock_label)
	else:
		_card_button("Collect reward",_claim.bind(selected,int(data.revision)))

func _offer_card(data: Dictionary) -> void:
	var job: Dictionary=Jobs.JOBS[selected]
	var tier:=Jobs.level(data.jobs_done)
	var q:=Jobs.quote(selected,tier)
	_heading(card_content,"LEVEL %d JOB     ·     %s" % [tier,str(job.place).to_upper()],job.name,job.description)
	var costs:=StreetStyle.label("%s   ·   %s" % [Jobs.duration(int(q.seconds)),_quote_line(q)],13,StreetStyle.MINT)
	costs.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	card_content.add_child(costs)
	if not data.active.is_empty():
		_card_button("View current job",_select.bind(str(data.active.id)))
	else:
		var missing: String=progress.missing_stock(q)
		if missing.is_empty():
			_card_button(job.verb,_start.bind(selected,int(data.revision)))
		else:
			_card_button(missing,_select.bind("pickup" if int(q.baggies)<0 else "rival"))

func _quote_line(q: Dictionary) -> String:
	var parts:=PackedStringArray(["+$%d" % int(q.cash)])
	for pair in [["baggies","baggie"],["bricks","brick"]]:
		var change:=int(q[pair[0]])
		if change!=0:
			parts.append("%s%s" % ["+" if change>0 else "−",Jobs.stock_label(absi(change),pair[1])])
	return "   /   ".join(parts)

func _intro(id: String, revision: int) -> void:
	if int(progress.data.revision)!=revision:
		return
	if progress.tutorial_action(id):
		selected=""
	_refresh()

func _start(id: String, revision: int) -> void:
	if int(progress.data.revision)==revision:
		progress.start(id,_now())
	_refresh()

func _claim(id: String, revision: int) -> void:
	if int(progress.data.revision)==revision and progress.claim(id,_now()):
		selected=""
	_refresh()

func _build_inventory(data: Dictionary) -> void:
	StreetStyle.clear(inventory_content)
	inventory_content.add_child(StreetStyle.label("Inventory",32,StreetStyle.PAPER,StreetStyle.DISPLAY))
	for pack in [["bag","Sugar baggies","baggies"],["brick","Sugar bricks","bricks"]]:
		var line:=StreetStyle.row(14)
		line.add_child(StreetStyle.icon(pack[0],30,StreetStyle.MINT))
		var name_label:=StreetStyle.label(pack[1],17)
		name_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		line.add_child(name_label)
		line.add_child(StreetStyle.label(str(data[pack[2]]),26,StreetStyle.GOLD,StreetStyle.DISPLAY))
		var panel:=PanelContainer.new()
		panel.add_theme_stylebox_override("panel",StreetStyle.box(StreetStyle.PANEL,12,StreetStyle.LINE,1))
		panel.add_child(StreetStyle.margin(line,15,9,15,9))
		inventory_content.add_child(panel)
	inventory_content.add_child(StreetStyle.label("LAST RECEIPT",14,StreetStyle.CORAL,StreetStyle.DISPLAY))
	var receipt:=StreetStyle.label("Your first job starts at the Night Window." if str(data.receipt).is_empty() else str(data.receipt),15)
	receipt.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	inventory_content.add_child(receipt)
	if not data.active.is_empty():
		var b:=StreetStyle.button("View current job",StreetStyle.SURFACE,StreetStyle.PAPER)
		b.pressed.connect(_select.bind(str(data.active.id)))
		inventory_content.add_child(b)
	var licence:=StreetStyle.button("Credits and licences",StreetStyle.SURFACE,StreetStyle.MUTED,13)
	licence.pressed.connect(_show_credits)
	inventory_content.add_child(licence)

func _show_credits() -> void:
	if is_instance_valid(credits):
		credits.popup_centered()
		return
	credits=AcceptDialog.new()
	credits.title="Credits and licences"
	add_child(credits)
	var copy:=TextEdit.new()
	copy.editable=false
	copy.wrap_mode=TextEdit.LINE_WRAPPING_BOUNDARY
	copy.custom_minimum_size=Vector2(250,280)
	copy.text="Miami Sweet\n\nGodot Engine\n"+Engine.get_license_text()
	for part in Engine.get_copyright_info():
		copy.text+="\n\n"+str(part["name"])
		for info in part["parts"]:
			for line in info["copyright"]:
				copy.text+="\n"+str(line)
			copy.text+="\n"+str(info["license"])
	var licences:=Engine.get_license_info()
	for key in licences:
		copy.text+="\n\n"+str(key)+"\n"+str(licences[key])
	for path in ["res://assets/fonts/Barlow-OFL.txt","res://assets/fonts/DM-Sans-OFL.txt"]:
		copy.text+="\n\n"+FileAccess.get_file_as_string(path)
	credits.add_child(copy)
	credits.popup_centered(Vector2i(300,350))

func _notification(what: int) -> void:
	if what==NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree():
		if is_instance_valid(credits) and credits.visible:
			credits.hide()
		elif tab=="inventory":
			_open_tab("map")
		else:
			get_tree().quit()
