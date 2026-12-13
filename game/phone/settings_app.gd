extends PhoneApp
## Settings: motion, haptics, notifications, text size, credits and starting over.

## Setting key -> its CheckButton.
var toggles: Dictionary = {}
var _readouts: Dictionary = {}
var credits: AcceptDialog
var confirm: ConfirmationDialog
var reset_button: Button


func build() -> void:
	var content: VBoxContainer = scroll_page()[1]
	content.add_child(section("Display"))
	_settings_group(content, [
		["large_text", "Large text", "Larger text in the phone apps.", "text_size", StreetStyle.VIOLET],
		["reduce_motion", "Reduce motion", "Stills the wallpaper, map activity and transitions.", "motion", StreetStyle.MINT],
	])
	content.add_child(section("Feedback"))
	_settings_group(content, [
		["banners", "Notifications", "Banners for new texts and jobs ready to collect.", "bell", StreetStyle.PINK],
		["haptics", "Haptics", "A short buzz when you start or collect a job.", "haptic", StreetStyle.GOLD],
	])
	content.add_child(section("Game data"))
	var actions := StreetStyle.column(8)
	var licence := StreetStyle.button("Credits and licences", StreetStyle.SURFACE, StreetStyle.PAPER, 15)
	licence.custom_minimum_size.y = 44
	licence.pressed.connect(show_credits)
	actions.add_child(licence)
	reset_button = StreetStyle.pill("Reset progress", StreetStyle.CORAL, StreetStyle.CORAL, 15, true)
	reset_button.custom_minimum_size.y = 44
	reset_button.pressed.connect(_ask_reset)
	actions.add_child(reset_button)
	content.add_child(panel(actions))
	var version := StreetStyle.kicker("Miami Sweet  " + str(ProjectSettings.get_setting("application/config/version", "")), StreetStyle.MUTED)
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(version)


func _settings_group(content: VBoxContainer, options: Array) -> void:
	var rows := StreetStyle.column(10)
	for item in options:
		if rows.get_child_count() > 0:
			var divider := ColorRect.new()
			divider.color = StreetStyle.LINE
			divider.custom_minimum_size.y = 1
			divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rows.add_child(divider)
		var row := StreetStyle.row(10)
		var key: String = item[0]
		row.add_child(StreetStyle.emblem(item[3], 40, item[4]))
		var words := StreetStyle.column(1)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		words.add_child(StreetStyle.wrap(StreetStyle.label(item[1], 17, StreetStyle.PAPER, StreetStyle.DISPLAY), text_width() - 140.0))
		words.add_child(StreetStyle.wrap(StreetStyle.label(item[2], 12, StreetStyle.MUTED), text_width() - 140.0))
		row.add_child(words)
		var control := StreetStyle.column(0)
		control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var toggle := CheckButton.new()
		toggle.name = key.to_pascal_case()
		toggle.accessibility_name = item[1]
		toggle.custom_minimum_size = Vector2(62, 44)
		toggle.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_pixel_switch(toggle)
		toggle.toggled.connect(func(on: bool) -> void:
			phone.set_setting(key, on)
			refresh(phone.now()))
		control.add_child(toggle)
		var readout := StreetStyle.kicker("", StreetStyle.MUTED)
		readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		control.add_child(readout)
		toggles[key] = toggle
		_readouts[key] = readout
		row.add_child(control)
		rows.add_child(row)
	content.add_child(panel(rows))


func refresh(_now: int) -> void:
	for key: String in toggles:
		var on := bool(phone.settings[key])
		toggles[key].set_pressed_no_signal(on)
		_readouts[key].text = "ON" if on else "OFF"
		_readouts[key].add_theme_color_override("font_color", StreetStyle.MINT if on else StreetStyle.MUTED)


## A pixel on/off switch in place of the default toggle art.
static func _pixel_switch(toggle: CheckButton) -> void:
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		toggle.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var focus := StreetStyle.box(Color.TRANSPARENT, 8, StreetStyle.MINT, 1)
	focus.draw_center = false
	toggle.add_theme_stylebox_override("focus", focus)
	for state in [["checked", true], ["unchecked", false], ["checked_disabled", true], ["unchecked_disabled", false]]:
		var on: bool = state[1]
		var img := Image.create_empty(29, 16, false, Image.FORMAT_RGBA8)
		img.fill(Color.TRANSPARENT)
		img.fill_rect(Rect2i(2, 1, 25, 15), StreetStyle.INK)
		img.fill_rect(Rect2i(0, 3, 29, 11), StreetStyle.INK)
		var track := StreetStyle.MINT.darkened(0.45) if on else StreetStyle.SURFACE
		img.fill_rect(Rect2i(2, 3, 25, 11), track)
		img.fill_rect(Rect2i(3, 2, 23, 1), track.lightened(0.3))
		img.fill_rect(Rect2i(3, 13, 23, 1), track.darkened(0.28))
		var knob := 16 if on else 2
		var cap := StreetStyle.MINT.lightened(0.33) if on else StreetStyle.VIOLET
		img.fill_rect(Rect2i(knob, 3, 11, 11), StreetStyle.INK)
		img.fill_rect(Rect2i(knob + 1, 3, 9, 9), cap)
		img.fill_rect(Rect2i(knob + 2, 3, 7, 1), StreetStyle.PAPER)
		img.fill_rect(Rect2i(knob + 1, 11, 9, 2), cap.darkened(0.35))
		img.fill_rect(Rect2i(knob + 4, 6, 3, 2), cap.darkened(0.24))
		img.resize(58, 32, Image.INTERPOLATE_NEAREST)
		toggle.add_theme_icon_override(state[0], ImageTexture.create_from_image(img))


func close_dialogs() -> bool:
	for dialog in [credits, confirm]:
		if is_instance_valid(dialog) and dialog.visible:
			dialog.hide()
			return true
	return false


func _ask_reset() -> void:
	if not is_instance_valid(confirm):
		confirm = ConfirmationDialog.new()
		confirm.title = "Reset progress?"
		confirm.dialog_text = "This deletes your cash, stock, property and texts, and starts a new game. It can't be undone."
		confirm.ok_button_text = "Reset"
		confirm.dialog_autowrap = true
		confirm.confirmed.connect(func() -> void: phone.reset_progress())
		add_child(confirm)
	confirm.popup_centered(Vector2i(mini(int(size.x) - 16, 320), 200))


func show_credits() -> void:
	var extent := Vector2i(mini(int(size.x) - 16, 330), mini(int(size.y) - 30, 520))
	if is_instance_valid(credits):
		credits.popup_centered(extent)
		return
	credits = AcceptDialog.new()
	credits.title = "Credits and licences"
	add_child(credits)
	var copy := TextEdit.new()
	copy.editable = false
	copy.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	copy.custom_minimum_size.y = minf(extent.y - 80.0, 420.0)
	copy.text = "Miami Sweet\nAll businesses and people in this game are invented.\n\nGodot Engine\n" + Engine.get_license_text()
	for part in Engine.get_copyright_info():
		copy.text += "\n\n" + str(part["name"])
		for info in part["parts"]:
			for line in info["copyright"]:
				copy.text += "\n" + str(line)
			copy.text += "\n" + str(info["license"])
	var licences := Engine.get_license_info()
	for key in licences:
		copy.text += "\n\n" + str(key) + "\n" + str(licences[key])
	for path in ["res://assets/fonts/DMSans-OFL.txt", "res://assets/fonts/BarlowCondensed-OFL.txt"]:
		copy.text += "\n\n" + FileAccess.get_file_as_string(path)
	credits.add_child(copy)
	credits.popup_centered(extent)
