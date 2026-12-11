extends SceneTree
## Renders two previews of the vector city with the real job board:
## the whole city mid-game, and the phone screen right after the tutorial.
## Needs a display (not --headless); on a server use xvfb-run:
##   xvfb-run godot --rendering-driver opengl3 --script res://tools/map_preview.gd
## Writes build/previews/map-overview.png and map-phone.png.

const StreetStyle = preload("res://game/skin.gd")
const OUT := "res://build/previews"

var jobs := {}


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var city: CityData = load("res://data/city/marea.tres")
	var catalog := Catalog.load_jobs()
	jobs = catalog
	var started := Time.get_ticks_usec()
	var baked := CityGenerator.bake(city)
	print("Baked %d blocks and %d avenue segments in %d ms" % [baked.blocks.size(), baked.avenues.size(),
		(Time.get_ticks_usec() - started) / 1000])

	# Whole city at level 5: a car runs club supply, the den's split is ready.
	var mid := GameState.new()
	mid.rep = 420
	mid.cash = 2380
	for flag in ["done:tut_meet", "done:tut_pickup", "done:tut_sale", "met_lio", "met_marco"]:
		mid.flags[flag] = true
	for id in ["stash_flat", "lockup", "car"]:
		var place: String = {"stash_flat": "stash_flat", "lockup": "lockup", "car": "sunset_motors"}[id]
		mid.add_asset(load("res://data/assets/%s.tres" % id), place)
	mid.stock = {"baggie": 14, "brick": 1}
	var run := JobRunner.new(mid, catalog, GameEvents.new(), func(_s: GameState) -> bool: return true)
	run.start("split_flat", 1000)
	run.start("club_supply", 1200)
	await _render(city, baked, mid, 1500, Vector2i(1000, 2000), Vector2(500, 1000), 1.0, 1.25, OUT + "/map-overview.png", false)

	# Phone, level 1, just after the first sale. Tide Pier selected.
	var fresh := GameState.new()
	var run2 := JobRunner.new(fresh, catalog, GameEvents.new(), func(_s: GameState) -> bool: return true)
	for id in ["tut_meet", "tut_pickup", "tut_sale"]:
		run2.start(id, 10)
		run2.settle(fresh.contracts[0].uid, 10)
	await _render(city, baked, fresh, 20, Vector2i(780, 1560), Vector2(396, 1147), 1.56, 2.0, OUT + "/map-phone.png", true)
	quit()


func _render(city: CityData, baked: Dictionary, state: GameState, now: int, pixels: Vector2i,
		center: Vector2, zoom: float, pin_scale: float, path: String, phone: bool) -> void:
	var vp := SubViewport.new()
	vp.size = pixels
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var view := CityMapView.new()
	view.city = city
	view.baked = baked
	view.level = state.level()
	vp.add_child(view)
	var pins := PinLayer.new()
	pins.city = city
	pins.zoom = zoom / pin_scale
	for p in city.places:
		pins.states[p.id] = JobBoard.pin(p.id, state, jobs, now)
		for c in state.contracts:
			if c.place == p.id:
				pins.progress[p.id] = clampf(float(now - int(c.started)) / maxf(1.0, float(c.seconds)), 0.0, 1.0)
	if phone:
		pins.selected = "tide_pier"
	vp.add_child(pins)
	var cam := Camera2D.new()
	cam.position = center
	cam.zoom = Vector2.ONE * zoom
	vp.add_child(cam)
	cam.make_current()
	if phone:
		var layer := CanvasLayer.new()
		vp.add_child(layer)
		var ui := _phone_ui(state)
		ui.scale = Vector2(2, 2)
		layer.add_child(ui)
	for k in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(ProjectSettings.globalize_path(path))
	print("Saved ", path)
	vp.queue_free()


## Header, job card and tabs in the existing Miami Sweet style.
func _phone_ui(state: GameState) -> Control:
	var ui := Control.new()
	ui.size = Vector2(390, 780)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top := ColorRect.new()
	top.color = StreetStyle.INK
	top.size = Vector2(390, 64)
	ui.add_child(top)
	var emblem := TextureRect.new()
	emblem.texture = preload("res://assets/icon.svg")
	emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	emblem.position = Vector2(15, 11)
	emblem.size = Vector2(42, 42)
	ui.add_child(emblem)
	var title := StreetStyle.label("MIAMI SWEET", 29, StreetStyle.PAPER, StreetStyle.DISPLAY)
	title.position = Vector2(66, 6)
	ui.add_child(title)
	var lvl := StreetStyle.label("Level %d  ·  %d/%d rep" % [state.level(), state.rep, GameState.LEVELS[state.level()]], 11, StreetStyle.CORAL)
	lvl.position = Vector2(67, 41)
	ui.add_child(lvl)
	var cap := StreetStyle.label("WALLET", 12, StreetStyle.MUTED, StreetStyle.DISPLAY)
	cap.position = Vector2(318, 8)
	ui.add_child(cap)
	var wallet := StreetStyle.label("$%d" % state.cash, 25, StreetStyle.MINT, StreetStyle.DISPLAY)
	wallet.position = Vector2(326, 24)
	ui.add_child(wallet)

	var card := Panel.new()
	card.add_theme_stylebox_override("panel", StreetStyle.box(StreetStyle.PANEL, 0, StreetStyle.LINE, 0))
	card.position = Vector2(0, 520)
	card.size = Vector2(390, 204)
	ui.add_child(card)
	var edge := ColorRect.new()
	edge.color = StreetStyle.CORAL
	edge.position = Vector2(0, 518)
	edge.size = Vector2(390, 2)
	ui.add_child(edge)
	var job: Job = jobs["pier_pickup"]
	var deal := job.quote(state)
	var kicker := StreetStyle.label("%s     ·     TIDE PIER" % job.kind(), 13, StreetStyle.CORAL, StreetStyle.DISPLAY)
	kicker.position = Vector2(18, 532)
	ui.add_child(kicker)
	var name_label := StreetStyle.label(job.title, 30, StreetStyle.PAPER, StreetStyle.DISPLAY)
	name_label.position = Vector2(18, 548)
	ui.add_child(name_label)
	var facts := [["YOU PAY", "$%d" % int(deal.cost.cash)], ["YOU GET", Ledger.describe(deal.reward, "")],
		["TAKES", "%d sec" % deal.seconds]]
	for k in facts.size():
		var box := Panel.new()
		box.add_theme_stylebox_override("panel", StreetStyle.box(StreetStyle.INK, 9, StreetStyle.LINE, 1))
		box.position = Vector2(18 + k * 120, 594)
		box.size = Vector2(112, 50)
		ui.add_child(box)
		var small := StreetStyle.label(facts[k][0], 10, StreetStyle.MUTED, StreetStyle.DISPLAY)
		small.position = Vector2(28 + k * 120, 600)
		ui.add_child(small)
		var big := StreetStyle.label(facts[k][1], 17, StreetStyle.MINT if k == 1 else StreetStyle.PAPER)
		big.position = Vector2(28 + k * 120, 616)
		ui.add_child(big)
	var go := StreetStyle.button("Start pickup", StreetStyle.CORAL, StreetStyle.INK, 16)
	go.position = Vector2(18, 656)
	go.size = Vector2(354, 52)
	ui.add_child(go)

	var nav := ColorRect.new()
	nav.color = StreetStyle.INK
	nav.position = Vector2(0, 724)
	nav.size = Vector2(390, 56)
	ui.add_child(nav)
	for k in 2:
		var tab := StreetStyle.label(["Map", "Inventory"][k], 13, StreetStyle.CORAL if k == 0 else StreetStyle.MUTED)
		tab.position = Vector2(80 + k * 190, 744)
		ui.add_child(tab)
	return ui
