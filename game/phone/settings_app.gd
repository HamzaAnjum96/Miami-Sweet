extends PhoneApp
## Settings: motion, haptics, notifications, credits and starting over.

## Setting key -> its CheckButton.
var toggles: Dictionary = {}
var credits: AcceptDialog
var confirm: ConfirmationDialog
var reset_button: Button


func build() -> void:
	var content: VBoxContainer = scroll_page()[1]
	for item in [["reduce_motion", "Reduce motion", "Stills the wallpaper, map activity and screen transitions."],
			["haptics", "Haptics", "A short buzz when you start or collect a job."],
			["banners", "Notifications", "Banners for new texts and jobs ready to collect."]]:
		var row := StreetStyle.row(12)
		var words := StreetStyle.column(2)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.add_child(StreetStyle.label(item[1], 17))
		words.add_child(StreetStyle.wrap(StreetStyle.label(item[2], 12, StreetStyle.MUTED), 220.0))
		row.add_child(words)
		var toggle := CheckButton.new()
		toggle.name = item[0].to_pascal_case()
		toggle.accessibility_name = item[1]
		toggle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		toggle.custom_minimum_size = Vector2(56, 44)
		var key: String = item[0]
		toggle.toggled.connect(func(on: bool) -> void: phone.set_setting(key, on))
		row.add_child(toggle)
		toggles[key] = toggle
		content.add_child(panel(row))
	var licence := StreetStyle.button("Credits and licences", StreetStyle.SURFACE, StreetStyle.PAPER, 15)
	licence.pressed.connect(show_credits)
	content.add_child(licence)
	reset_button = StreetStyle.pill("Reset progress", StreetStyle.CORAL, StreetStyle.CORAL, 15, true)
	reset_button.custom_minimum_size.y = 48
	reset_button.pressed.connect(_ask_reset)
	content.add_child(reset_button)
	var version := StreetStyle.label("Miami Sweet " + str(ProjectSettings.get_setting("application/config/version", "")), 12, StreetStyle.MUTED)
	content.add_child(version)


func refresh(_now: int) -> void:
	for key: String in toggles:
		toggles[key].set_pressed_no_signal(bool(phone.settings[key]))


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
	confirm.popup_centered(Vector2i(300, 180))


func show_credits() -> void:
	if is_instance_valid(credits):
		credits.popup_centered(Vector2i(300, 380))
		return
	credits = AcceptDialog.new()
	credits.title = "Credits and licences"
	add_child(credits)
	var copy := TextEdit.new()
	copy.editable = false
	copy.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	copy.custom_minimum_size = Vector2(260, 300)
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
	for path in ["res://assets/fonts/Barlow-OFL.txt", "res://assets/fonts/DM-Sans-OFL.txt"]:
		copy.text += "\n\n" + FileAccess.get_file_as_string(path)
	credits.add_child(copy)
	credits.popup_centered(Vector2i(300, 380))
