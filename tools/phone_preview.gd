extends SceneTree
## Plays the phone in an offscreen window and saves a screenshot of each
## app, for design review. Needs a display; on a server:
##   xvfb-run godot --rendering-driver opengl3 --script res://tools/phone_preview.gd
## Writes build/previews/phone-*.png. With LARGE_TEXT=1 in the environment it
## turns on Settings > Large text and writes phone-*-large.png instead.

const OUT := "res://build/previews"
const Scene = preload("res://game/main.tscn")

var ui: Control
var vp: SubViewport
## Added to every file name (-large with Large text).
var suffix := ""


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var folder := "user://preview-%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	EventCalendar.shared().utc_offset = 0
	var now := Time.get_unix_time_from_datetime_string("2026-12-11T21:00:00")
	await _open(folder, now, Vector2i(360, 800))
	if OS.get_environment("LARGE_TEXT") == "1":
		ui.set_setting("large_text", true)
		suffix = "-large"
	await _shot("phone-01-home")
	# Keep transient banners from covering controls in subsequent review shots.
	ui.settings.banners = false
	ui.find_child("Banner", true, false).hide()
	await _shot("phone-17-launcher")
	ui.open_app("maps")
	await _shot("phone-02-maps-first")
	for k in 3:
		ui.apps["maps"].action_button.pressed.emit()
		await process_frame
	await _settle(30)
	await _shot("phone-03-maps-pier")
	ui.go_home()
	await _shot("phone-04-home-after")
	ui.open_app("messages")
	await _shot("phone-05-messages")
	ui.apps["messages"].rows["lio"].pressed.emit()
	await _shot("phone-06-thread")
	ui.go_home()
	# A progressed player, as in the review: 3,600 rep and $25,000.
	ui.state.rep = 3600
	ui.state.cash = 25000
	ui.state.flags["met_marco"] = true
	ui.runner.tick(now)
	ui.refresh()
	ui.open_app("calendar")
	await _shot("phone-07-calendar")
	ui.follow("maps:violet_yard")
	await _settle(30)
	await _shot("phone-08-violet")
	ui.follow("maps:stash_flat")
	await _settle(30)
	await _shot("phone-09-den-unowned")
	ui.apps["maps"].action_button.pressed.emit()
	await _shot("phone-10-estate")
	ui.open_app("settings")
	await _shot("phone-12-settings")
	ui.now_override = Time.get_unix_time_from_datetime_string("2026-10-30T12:00:00")
	ui.go_home()
	ui.refresh()
	await _shot("phone-14-halloween-home")
	ui.follow("maps:palm_arcade")
	await _settle(30)
	await _shot("phone-15-halloween-map")
	ui.apps["maps"].fold(true)
	await _settle(30)
	await _shot("phone-16-folded")
	# Only the Stash shot needs incoming stock. Leave the progressed save
	# untouched for the compact run and keep the event clock consistent.
	ui.runner.store = func(_state: GameState) -> bool: return true
	ui.state.stock["baggie"] = 3
	ui.state.stock["brick"] = 1
	ui.start_job("pier_pickup")
	ui.open_app("stash")
	await _shot("phone-11-stash")
	vp.queue_free()
	await process_frame
	# The compact phone from the review, on the same progressed save.
	await _open(folder, now, Vector2i(360, 640))
	ui.settings.banners = false
	ui.find_child("Banner", true, false).hide()
	await _shot("phone-18-compact")
	ui.follow("maps:violet_yard")
	await _settle(30)
	await _shot("phone-13-violet-short")
	quit()


func _open(folder: String, now: int, extent: Vector2i) -> void:
	vp = SubViewport.new()
	vp.size = extent * 3
	vp.size_2d_override = extent
	vp.size_2d_override_stretch = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	ui = Scene.instantiate()
	ui.save_dir = folder
	ui.now_override = now
	vp.add_child(ui)
	await _settle(10)


func _settle(frames: int) -> void:
	for k in frames:
		await process_frame


func _shot(file: String) -> void:
	await _settle(24)
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT.path_join(file + suffix + ".png")))
	print("Saved ", file + suffix)
