class_name PhoneApp
extends Control
## One app on the phone. The shell shows it full screen, passes a deep-link
## payload to opened(), calls refresh() when the game changes and tick()
## once a second while it's on screen.

const StreetStyle = preload("res://game/skin.gd")
const APP_TINT := {"messages": StreetStyle.PINK, "estate": StreetStyle.GOLD, "stash": StreetStyle.VIOLET,
	"calendar": StreetStyle.CORAL, "settings": StreetStyle.MINT}

## The phone shell (game/main.gd).
var phone
var app_id := ""
var title := ""
var accent := StreetStyle.VIOLET
var header: HBoxContainer
var back_button: Button
var title_label: Label
var subtitle_label: Label
var app_mark: Painted
## Everything under the header.
var body := VBoxContainer.new()


func setup(p_phone, id: String, p_title: String) -> void:
	phone = p_phone
	app_id = id
	title = p_title
	accent = APP_TINT.get(id, StreetStyle.VIOLET)
	name = id.capitalize() + "App"
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var background := ColorRect.new()
	background.color = Color(StreetStyle.WIDGET, 0.90) if wants_header() else StreetStyle.NIGHT
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	add_child(column)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if wants_header():
		header = StreetStyle.row(9)
		var title_bar := PanelContainer.new()
		title_bar.add_theme_stylebox_override("panel", StreetStyle.box(StreetStyle.NIGHT))
		title_bar.add_child(StreetStyle.margin(header, 12, 5, 14, 5))
		column.add_child(title_bar)
		column.add_child(Painted.new(func(ci: Control) -> void:
			ci.draw_rect(Rect2(0, 0, ci.size.x, 1), StreetStyle.LINE)
			ci.draw_rect(Rect2(12, 0, 44, 2), accent), Vector2(0, 2)))
		back_button = StreetStyle.button("", StreetStyle.SURFACE, StreetStyle.PAPER)
		back_button.name = "Back"
		back_button.custom_minimum_size = Vector2(44, 44)
		var chevron := Painted.new(func(ci: Control) -> void:
			var c := (ci.size * 0.5).floor() + Vector2(0, -1 + StreetStyle.BUTTON_TRAVEL * int(back_button.is_pressed()))
			for k in 7:
				ci.draw_rect(Rect2(c.x - 1 + absf(k - 3.0) * 2 - 3, c.y - 7 + k * 2, 4, 3), StreetStyle.PAPER))
		back_button.add_child(chevron)
		chevron.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		back_button.accessibility_name = "Back"
		back_button.pressed.connect(func() -> void: phone.back())
		back_button.button_down.connect(chevron.queue_redraw)
		back_button.button_up.connect(chevron.queue_redraw)
		header.add_child(back_button)
		var art: Texture2D = StreetStyle.APP_TILES[id]
		app_mark = Painted.new(func(ci: Control) -> void:
			ci.draw_texture(art, ((ci.size - art.get_size()) * 0.5).floor()), art.get_size())
		app_mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		header.add_child(app_mark)
		var heading := StreetStyle.column(2)
		heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		heading.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		title_label = StreetStyle.label(p_title, 16, StreetStyle.PAPER, StreetStyle.PIXEL)
		title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		heading.add_child(title_label)
		subtitle_label = StreetStyle.kicker("", accent)
		subtitle_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		subtitle_label.hide()
		heading.add_child(subtitle_label)
		header.add_child(heading)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 0)
	column.add_child(body)
	build()


## Apps that fill the screen edge to edge (Maps) skip the title bar.
func wants_header() -> bool:
	return true


## Builds the app's controls once.
func build() -> void:
	pass


## Called with a deep link's payload each time the app is brought up.
func opened(_payload: Dictionary) -> void:
	pass


func refresh(_now: int) -> void:
	pass


func tick(_now: int) -> void:
	pass


## Steps back inside the app (a thread back to the list). False lets the
## phone go back to the previous app.
func handle_back() -> bool:
	return false


## Forgets what the app was showing, after a reset.
func reset() -> void:
	pass


## A scrolling page with padded content, for list-style apps.
func scroll_page() -> Array:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	var content := StreetStyle.column(12)
	var pad := StreetStyle.margin(content, 16, 11, 16, 16)
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(pad)
	return [scroll, content]


## Width available to wrapped text on a padded page.
func text_width(padding := 32.0) -> float:
	return maxf(size.x - padding, 200.0)


func panel(content: Control, fill: Color = StreetStyle.PANEL, border: Color = StreetStyle.LINE) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", StreetStyle.box(fill, 6, border.lerp(fill, 0.45), 1))
	p.add_child(StreetStyle.margin(content, 12, 10, 12, 12))
	return p


func section(caption: String) -> Control:
	var line := StreetStyle.row(9)
	var label := StreetStyle.kicker(caption, accent)
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(label)
	var rule := ColorRect.new()
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rule.color = StreetStyle.PANEL.lerp(accent, 0.42)
	rule.custom_minimum_size.y = 1
	rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(rule)
	return line
