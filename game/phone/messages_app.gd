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
			_face(ci, who, 36.0), Vector2(36, 36))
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
	app_mark.visible = thread.is_empty()
	_header_avatar.queue_redraw()
	if thread.is_empty():
		title_label.text = "Messages"
		subtitle_label.hide()
		_list(now)
		_scroll.set_deferred("scroll_vertical", 0)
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
		_content.add_child(panel(StreetStyle.label("No messages yet.", 15, StreetStyle.MUTED)))
	var contacts: Dictionary = Messenger.shared().contacts
	for id: String in order:
		var who: ContactDef = contacts.get(id)
		var unread := Messenger.unread(state, id)
		var tint := who.color if who else accent
		var rim := StreetStyle.LINE.lerp(tint, 0.55 if unread > 0 else 0.2)
		var fill := StreetStyle.PANEL.lerp(tint, 0.07) if unread > 0 else StreetStyle.PANEL
		var row := Button.new()
		row.name = "Chat_" + id
		row.custom_minimum_size.y = 86
		row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		row.add_theme_stylebox_override("normal", StreetStyle.box(fill, 14, rim, 2, 4, StreetStyle.INK))
		row.add_theme_stylebox_override("hover", StreetStyle.box(fill.lightened(0.06), 14, rim, 2, 4, StreetStyle.INK))
		row.add_theme_stylebox_override("pressed", StreetStyle.box(fill.darkened(0.1), 14, rim, 2, 1, StreetStyle.INK, 15, 3))
		var focus := StreetStyle.box(Color.TRANSPARENT, 14, StreetStyle.PAPER, 2)
		focus.draw_center = false
		row.add_theme_stylebox_override("focus", focus)
		var line := StreetStyle.row(10)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var pad := StreetStyle.margin(line, 9, 7, 10, 11)
		pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(pad)
		pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var portrait := avatar(who, 52)
		portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(portrait)
		var words := StreetStyle.column(2)
		words.mouse_filter = Control.MOUSE_FILTER_IGNORE
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var heading := StreetStyle.row(5)
		heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var contact := StreetStyle.label(who.title if who else id, 19, StreetStyle.PAPER, StreetStyle.DISPLAY)
		contact.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		contact.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		heading.add_child(contact)
		var time := StreetStyle.kicker(stamp(int(last[id].at), now), StreetStyle.MUTED)
		time.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		heading.add_child(time)
		words.add_child(heading)
		var preview := StreetStyle.label(str(last[id].text), 13, StreetStyle.PAPER if unread > 0 else StreetStyle.MUTED)
		preview.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		preview.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		preview.max_lines_visible = 2
		words.add_child(preview)
		line.add_child(words)
		if unread > 0:
			line.add_child(StreetStyle.badge(str(unread), StreetStyle.PINK))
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
	var tint := who.color if who else accent
	subtitle_label.text = who.role.to_upper() if who else ""
	subtitle_label.visible = not subtitle_label.text.is_empty()
	subtitle_label.add_theme_color_override("font_color", tint)
	var width := text_width() - 48.0
	var previous := -1
	var newest: Control
	for text in state.inbox:
		if text.contact != thread:
			continue
		var new_group := previous < 0 or int(text.at) - previous > 900
		if new_group:
			var when := StreetStyle.badge(stamp(int(text.at), now), StreetStyle.MUTED)
			when.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			_content.add_child(when)
		previous = int(text.at)
		var line := StreetStyle.row(8)
		var face := avatar(who, 36) if new_group else Control.new()
		face.custom_minimum_size.x = 36
		face.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		line.add_child(face)
		var bubble := PanelContainer.new()
		var look := StreetStyle.box(StreetStyle.PANEL.lerp(tint, 0.08), 10, StreetStyle.LINE.lerp(tint, 0.52), 1, 3, StreetStyle.INK, 14)
		bubble.add_theme_stylebox_override("panel", look)
		bubble.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var card := StreetStyle.column(8)
		var words := StreetStyle.label(str(text.text), 16, StreetStyle.PAPER)
		card.add_child(StreetStyle.wrap(words, width - 22.0))
		if not str(text.get("link", "")).is_empty():
			var link: String = text.link
			var tone := StreetStyle.MINT if link.begins_with("maps:") else tint
			var chip := StreetStyle.pill(str(text.get("link_label", "Open")) + "  ›", tone, tone, 14, true)
			chip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			var label_width := StreetStyle.BODY.get_string_size(chip.text, HORIZONTAL_ALIGNMENT_LEFT, -1, StreetStyle.caption_size(14, true)).x
			chip.custom_minimum_size.x = minf(width - 24.0, ceilf(label_width) + 22.0)
			chip.custom_minimum_size.y = 44
			chip.pressed.connect(func() -> void: phone.follow(link))
			card.add_child(chip)
			link_buttons.append(chip)
		bubble.add_child(StreetStyle.margin(card, 11, 9, 11, 11))
		line.add_child(bubble)
		_content.add_child(line)
		newest = line
	if Messenger.unread(state, thread) > 0:
		phone.runner.mark_read(thread)
		phone.home.refresh(now)
	if newest:
		_reveal_latest(newest)


func _reveal_latest(message: Control) -> void:
	# A notification can open a thread before the app's transition shows it.
	if not is_visible_in_tree():
		await visibility_changed
	await get_tree().process_frame
	if is_visible_in_tree() and is_instance_valid(message) and _scroll.is_ancestor_of(message):
		_scroll.ensure_control_visible(message)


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
	var tone := who.color if who else StreetStyle.VIOLET
	var base := Rect2(((ci.size - Vector2(side, side)) * 0.5).floor(), Vector2(side, side))
	ci.draw_style_box(StreetStyle.box(StreetStyle.INK.lerp(tone, 0.22), 8, tone.darkened(0.38), 2, 3, StreetStyle.INK), base)
	var tex: Texture2D = who.portrait if who else null
	if tex == null:
		_disc(ci, tone, who.title.left(1) if who else "?", side - 9.0)
		return
	var drawn := tex.get_size() * maxf(1.0, floorf((side - 4.0) / tex.get_size().x))
	ci.draw_texture_rect(tex, Rect2(((ci.size - drawn) * 0.5).floor() - Vector2(0, 1), drawn), false)


## A contact's round avatar: their colour and initial.
static func _disc(ci: Control, tint: Color, initial: String, side: float) -> void:
	var c := (ci.size * 0.5).floor()
	PinLayer.disc(ci, c, int(side * 0.5), tint)
	var font: Font = StreetStyle.PIXEL
	var px := 16 if side >= 28.0 else 8
	var w := font.get_string_size(initial, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	ci.draw_string(font, Vector2(floorf(c.x - w * 0.5) + px / 8, c.y + px / 2), initial, HORIZONTAL_ALIGNMENT_LEFT, -1, px, StreetStyle.INK)
