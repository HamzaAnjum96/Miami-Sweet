extends PhoneApp
## Messages: chats with your contacts. The tutorial, tips, new work and
## events arrive here. A chip under a text opens what it's about; it never
## starts anything by itself.

## The open chat's contact id, or "" for the list of chats.
var thread := ""
## Contact id -> its row in the list.
var rows: Dictionary = {}
## The chips under texts in the open chat.
var link_buttons: Array[Button] = []
var _scroll: ScrollContainer
var _content: VBoxContainer
var _header_avatar: Painted


func build() -> void:
	var page := scroll_page()
	_scroll = page[0]
	_content = page[1]
	_header_avatar = Painted.new(func(ci: Control) -> void:
		var who: ContactDef = Messenger.shared().contacts.get(thread)
		if who:
			_face(ci, who, 32.0), Vector2(32, 32))
	_header_avatar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_header_avatar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(_header_avatar)
	header.move_child(_header_avatar, 1)


func opened(payload: Dictionary) -> void:
	var contact: String = payload.get("contact", "")
	if not contact.is_empty():
		thread = contact


func handle_back() -> bool:
	if thread.is_empty():
		return false
	thread = ""
	refresh(phone.now())
	return true


func reset() -> void:
	thread = ""


func refresh(now: int) -> void:
	StreetStyle.clear(_content)
	rows.clear()
	link_buttons.clear()
	_header_avatar.visible = not thread.is_empty()
	_header_avatar.queue_redraw()
	if thread.is_empty():
		title_label.text = "Messages"
		_list(now)
	else:
		_chat(now)


func _list(now: int) -> void:
	var state: GameState = phone.state
	var last: Dictionary = {}
	for text in state.inbox:
		last[text.contact] = text
	var order: Array = last.keys()
	order.sort_custom(func(a: String, b: String) -> bool:
		return int(last[a].at) > int(last[b].at) or (int(last[a].at) == int(last[b].at) and str(last[a].uid) > str(last[b].uid)))
	if order.is_empty():
		_content.add_child(StreetStyle.wrap(StreetStyle.label("No messages yet.", 15, StreetStyle.MUTED), text_width()))
	var contacts: Dictionary = Messenger.shared().contacts
	for id: String in order:
		var who: ContactDef = contacts.get(id)
		var unread := Messenger.unread(state, id)
		var row := Button.new()
		row.name = "Chat_" + id
		row.custom_minimum_size.y = 64
		for key in ["normal", "hover", "pressed", "focus"]:
			var look := StreetStyle.box(StreetStyle.PANEL if key != "pressed" else StreetStyle.SURFACE, 8,
				StreetStyle.MINT if key == "focus" else StreetStyle.LINE, 2 if key == "focus" else 1)
			row.add_theme_stylebox_override(key, look)
		var line := StreetStyle.row(12)
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_child(StreetStyle.margin(line, 10, 0, 12, 0))
		line.get_parent().set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		line.add_child(avatar(who, 48))
		var words := StreetStyle.column(0)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		words.add_child(StreetStyle.label(who.title if who else id, 17, StreetStyle.PAPER, StreetStyle.BODY_MEDIUM))
		var preview := StreetStyle.label(str(last[id].text), 16, StreetStyle.PAPER if unread > 0 else StreetStyle.MUTED)
		preview.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		preview.clip_text = true
		words.add_child(preview)
		line.add_child(words)
		var side := StreetStyle.column(3)
		side.alignment = BoxContainer.ALIGNMENT_CENTER
		side.add_child(StreetStyle.label(stamp(int(last[id].at), now), 11, StreetStyle.MUTED))
		if unread > 0:
			side.add_child(Painted.new(func(ci: Control) -> void:
				PinLayer.disc(ci, Vector2(ci.size.x - 4, 3), 2, StreetStyle.ALERT), Vector2(12, 6)))
		line.add_child(side)
		row.accessibility_name = "%s, %s%s" % [who.title if who else id, str(last[id].text), ", unread" if unread > 0 else ""]
		row.pressed.connect(func() -> void:
			thread = id
			refresh(phone.now()))
		_content.add_child(row)
		rows[id] = row


func _chat(now: int) -> void:
	var state: GameState = phone.state
	var who: ContactDef = Messenger.shared().contacts.get(thread)
	title_label.text = who.title if who else thread
	if who and not who.role.is_empty():
		_content.add_child(StreetStyle.kicker(who.role.to_upper(), who.color, 12))
	var width := text_width() * 0.82
	var previous := -1
	for text in state.inbox:
		if text.contact != thread:
			continue
		if previous < 0 or int(text.at) - previous > 900:
			var when := StreetStyle.label(stamp(int(text.at), now), 11, StreetStyle.MUTED)
			when.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_content.add_child(when)
		previous = int(text.at)
		var bubble := PanelContainer.new()
		var look := StreetStyle.box(StreetStyle.SURFACE, 8, Color.TRANSPARENT, 0, 0, Color.TRANSPARENT, 14)
		bubble.add_theme_stylebox_override("panel", look)
		bubble.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		var words := StreetStyle.label(str(text.text), 16, StreetStyle.PAPER)
		var natural := StreetStyle.BODY.get_string_size(words.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		if natural > width - 12.0:
			StreetStyle.wrap(words, width - 12.0)
			words.custom_minimum_size.x = width - 12.0
		bubble.add_child(StreetStyle.margin(words, 6, 2, 6, 3))
		_content.add_child(bubble)
		if not str(text.get("link", "")).is_empty():
			var chip := StreetStyle.pill(str(text.get("link_label", "Open")) + " >", StreetStyle.CORAL, StreetStyle.CORAL, 13, true)
			chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			var link: String = text.link
			chip.pressed.connect(func() -> void: phone.follow(link))
			_content.add_child(chip)
			link_buttons.append(chip)
	if Messenger.unread(state, thread) > 0:
		phone.runner.mark_read(thread)
		phone.home.refresh(now)
	_scroll.call_deferred("set_v_scroll", 1 << 20)


## "21:33" today, "Sat 10:00" this week, "12 Dec" before that.
func stamp(at: int, now: int) -> String:
	var offset: int = phone.calendar.utc_offset
	var t := Time.get_datetime_dict_from_unix_time(at + offset)
	var day := floori((at + offset) / 86400.0)
	var today := floori((now + offset) / 86400.0)
	if day == today:
		return "%02d:%02d" % [t.hour, t.minute]
	if today - day < 6:
		return "%s %02d:%02d" % [EventCalendar.DAYS[t.weekday].left(3), t.hour, t.minute]
	return "%d %s" % [t.day, EventCalendar.MONTHS[t.month - 1]]


static func avatar(who: ContactDef, side: float) -> Control:
	return Painted.new(func(ci: Control) -> void: _face(ci, who, side), Vector2(side, side))


## A contact's portrait at a whole-number scale, or their colour and initial
## when there is no portrait.
static func _face(ci: Control, who: ContactDef, side: float) -> void:
	var tex: Texture2D = who.portrait if who else null
	if tex == null:
		_disc(ci, who.color if who else StreetStyle.MUTED, who.title.left(1) if who else "?", side)
		return
	var drawn := tex.get_size() * maxf(1.0, floorf(side / tex.get_size().x))
	ci.draw_texture_rect(tex, Rect2(((ci.size - drawn) * 0.5).floor(), drawn), false)


## A contact's round avatar: their colour and initial.
static func _disc(ci: Control, tint: Color, initial: String, side: float) -> void:
	var c := (ci.size * 0.5).floor()
	PinLayer.disc(ci, c, int(side * 0.5), tint)
	var font: Font = StreetStyle.PIXEL
	var px := 16 if side >= 28.0 else 8
	var w := font.get_string_size(initial, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	ci.draw_string(font, Vector2(floorf(c.x - w * 0.5) + px / 8, c.y + px / 2), initial, HORIZONTAL_ALIGNMENT_LEFT, -1, px, StreetStyle.INK)
