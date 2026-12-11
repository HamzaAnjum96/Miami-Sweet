extends Control

signal spot_pressed(id: String)
const StreetStyle=preload("res://game/skin.gd")
const Jobs=preload("res://game/jobs.gd")
const BAY=preload("res://assets/bay.webp")
const POINTS={"meet":Vector2(.325,.425),"pickup":Vector2(.56,.195),"sale":Vector2(.79,.465),"drop":Vector2(.67,.80),"rival":Vector2(.155,.72)}
var markers: Dictionary = {}
var badges: Dictionary = {}
var glyphs: Dictionary = {}

func _ready() -> void:
	clip_contents=true
	name="DistrictMap"
	var coast:=TextureRect.new()
	coast.texture=BAY
	coast.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	coast.stretch_mode=TextureRect.STRETCH_SCALE
	coast.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(coast)
	coast.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_map_label("MAREA BAY",0,12,78)
	_map_label("△ N",1,-46,34)
	for id in Jobs.IDS:
		_add_marker(id)

func _map_label(caption: String, anchor: float, left: int, width: int) -> void:
	var panel:=Panel.new()
	panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel",StreetStyle.box(StreetStyle.INK,5,StreetStyle.LINE,1))
	add_child(panel)
	panel.anchor_left=anchor
	panel.anchor_right=anchor
	panel.offset_left=left
	panel.offset_right=left+width
	panel.offset_top=10
	panel.offset_bottom=35
	var label:=StreetStyle.label(caption,14,StreetStyle.PAPER,StreetStyle.DISPLAY)
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	panel.add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _add_marker(id: String) -> void:
	var button:=Button.new()
	button.name=id
	button.flat=true
	button.accessibility_name=Jobs.JOBS[id].place
	button.tooltip_text=Jobs.JOBS[id].name
	button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed"]:
		button.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	var focus:=StreetStyle.box(Color.TRANSPARENT,9,StreetStyle.MINT,2)
	focus.draw_center=false
	button.add_theme_stylebox_override("focus",focus)
	add_child(button)
	var point:Vector2=POINTS[id]
	button.anchor_left=point.x
	button.anchor_right=point.x
	button.anchor_top=point.y
	button.anchor_bottom=point.y
	button.offset_left=-42
	button.offset_right=42
	button.offset_top=-21
	button.offset_bottom=30
	button.pressed.connect(func():spot_pressed.emit(id))
	var badge:=Panel.new()
	badge.mouse_filter=Control.MOUSE_FILTER_IGNORE
	button.add_child(badge)
	badge.position=Vector2(26,0)
	badge.size=Vector2(32,32)
	var glyph:=StreetStyle.icon(id,20)
	badge.add_child(glyph)
	glyph.position=Vector2(6,6)
	glyph.size=Vector2(20,20)
	var text:=StreetStyle.label(Jobs.JOBS[id].place,11,StreetStyle.PAPER)
	text.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	text.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var tag:=Panel.new()
	tag.add_theme_stylebox_override("panel",StreetStyle.box(Color("#271e35"),5))
	tag.mouse_filter=Control.MOUSE_FILTER_IGNORE
	button.add_child(tag)
	var tw:=minf(84,text.get_minimum_size().x+11)
	tag.position=Vector2((84-tw)/2,31)
	tag.size=Vector2(tw,18)
	tag.add_child(text)
	text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	markers[id]=button
	badges[id]=badge
	glyphs[id]=glyph

func show_state(selected: String, goal: String, ready: bool, tutorial: bool) -> void:
	for id in Jobs.IDS:
		var chosen:bool=id==selected
		var current:bool=id==goal
		var color:=StreetStyle.MINT if current and ready else (StreetStyle.CORAL if chosen or current else StreetStyle.PANEL)
		var border:=StreetStyle.PAPER if chosen else (StreetStyle.MINT if current else StreetStyle.MUTED)
		var frame:=StreetStyle.box(color,16,border,2 if chosen or current else 1)
		if chosen or current:
			frame.shadow_color=Color("#f2849966")
			frame.shadow_size=3
		badges[id].add_theme_stylebox_override("panel",frame)
		glyphs[id].self_modulate=StreetStyle.INK if chosen or current else StreetStyle.PAPER
		markers[id].modulate=Color(1,1,1,.77) if tutorial and not current else Color.WHITE
		var state: String = "ready to collect" if current and ready else ("current job" if current else "point of interest")
		markers[id].accessibility_name="%s, %s, %s" % [Jobs.JOBS[id].place,Jobs.JOBS[id].name,state]
