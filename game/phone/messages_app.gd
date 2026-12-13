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
		_content.add_theme_constant_override("separation", 3)
		_list(now)
		_scroll.set_deferred("scroll_vertical", 0)
	else:
		_content.add_theme_constant_override("separation", 9)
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
		var fill := StreetStyle.PANEL.lerp(tint, 0.07) if unread > 0 else StreetStyle.PANEL
		var row := Button.new()
		row.name = "Chat_" + id
		row.custom_minimum_size.y = 72
		StreetStyle.style_row(row, fill)
		var rail := Painted.new(func(ci: Control) -> void:
			ci.draw_rect(Rect2(0, 0, 2, ci.size.y), tint if unread > 0 else StreetStyle.LINE))
		row.add_child(rail)
		rail.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var line := StreetStyle.row(10)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		StreetStyle.button_content(row, line, 10, 5, 10, 5)
		var portrait := avatar(who, 44)
		portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(portrait)
		var words := StreetStyle.column(2)
		words.mouse_filter = Control.MOUSE_FILTER_IGNORE
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var heading := StreetStyle.row(5)
		heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var contact := StreetStyle.label(who.title if who else id, 16, StreetStyle.PAPER, StreetStyle.PIXEL)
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
	var width := text_width() - 43.0
	var previous := -1
	var newest: Control
	for text in state.inbox:
		if text.contact != thread:
			continue
		var new_group := previous < 0 or int(text.at) - previous > 900
		previous = int(text.at)
		var line := StreetStyle.row(9)
		var face := avatar(who, 34) if new_group else Control.new()
		face.custom_minimum_size.x = 34
		face.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		line.add_child(face)
		var bubble := PanelContainer.new()
		bubble.add_theme_stylebox_override("panel", StreetStyle.box(StreetStyle.PANEL.lerp(tint, 0.035), 4))
		bubble.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var band := StreetStyle.row(0)
		var edge := ColorRect.new()
		edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		edge.color = tint if new_group else StreetStyle.PANEL.lerp(tint, 0.42)
		edge.custom_minimum_size.x = 2
		band.add_child(edge)
		var card := StreetStyle.column(6)
		if new_group:
			card.add_child(StreetStyle.kicker(stamp(int(text.at), now), tint.lightened(0.12)))
		var words := StreetStyle.label(str(text.text), 16, StreetStyle.PAPER)
		card.add_child(StreetStyle.wrap(words, width - 23.0))
		if not str(text.get("link", "")).is_empty():
			var link: String = text.link
			card.add_child(_message_link(link, str(text.get("link_label", "Open")), tint))
		var pad := StreetStyle.margin(card, 10, 8, 10, 8)
		pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		band.add_child(pad)
		bubble.add_child(band)
		line.add_child(bubble)
		_content.add_child(line)
		newest = line
	if Messenger.unread(state, thread) > 0:
		phone.runner.mark_read(thread)
		phone.home.refresh(now)
	if newest:
		_reveal_latest(newest)


func _message_link(link: String, caption: String, tint: Color) -> Button:
	var map_link := link.begins_with("maps:")
	var tone := StreetStyle.MINT if map_link else tint
	var key := Button.new()
	key.custom_minimum_size.y = 44
	key.accessibility_name = caption
	StreetStyle.style_button(key, StreetStyle.NIGHT.lerp(tone, 0.13), tone)
	var line := StreetStyle.row(7)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if map_link:
		line.add_child(StreetStyle.icon("map", 16, tone, 1))
	var ordinary := caption.length() > 17
	var label := StreetStyle.label(caption, 14 if ordinary else 16, tone,
		StreetStyle.BODY_MEDIUM if ordinary else StreetStyle.PIXEL)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.add_child(label)
	var arrow := StreetStyle.label("→", 16, tone, StreetStyle.PIXEL)
	arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(arrow)
	StreetStyle.button_content(key, line, 8, 1, 7, 2)
	key.pressed.connect(func() -> void: phone.follow(link))
	link_buttons.append(key)
	return key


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
	ci.draw_style_box(StreetStyle.box(StreetStyle.INK.lerp(tone, 0.22), 6, tone.darkened(0.42), 1), base)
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
