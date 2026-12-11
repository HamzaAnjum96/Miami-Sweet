extends SceneTree

const Progress=preload("res://game/progress.gd")
const Jobs=preload("res://game/jobs.gd")
const Scene=preload("res://game/main.tscn")
var failed := 0
var checks := 0
var directory := ""

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, message: String) -> void:
	checks+=1
	if not condition:
		failed+=1
		printerr("FAIL: "+message)

func _run() -> void:
	directory="user://test-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))
	var game:=Progress.new(directory)
	check(game.data.cash==0 and game.data.bricks==0 and game.data.baggies==0,"fresh street inventory")
	check(not game.tutorial_action("sale"),"out-of-order tutorial is refused")
	check(game.tutorial_action("meet") and not game.tutorial_action("meet"),"meet once")
	check(game.tutorial_action("pickup") and game.data.baggies==1,"pickup gives one baggie")
	game=Progress.new(directory)
	check(game.data.tutorial==2 and game.data.baggies==1,"resume the tutorial at the buyer")
	check(game.tutorial_action("sale"),"first sale")
	check(not game.tutorial_action("sale") and game.data.cash==45 and game.data.baggies==0,"sale pays once")
	check(not game.start("sale",1000) and not game.start("drop",1000),"missing stock")
	check(game.start("pickup",1000),"start a quoted pickup")
	check(not game.start("rival",1001) and not game.claim("pickup",1015),"one active job and no early claim")
	game=Progress.new(directory)
	check(game.data.active.due==1016,"saved due time")
	check(game.claim("pickup",40400),"job is ready after time away")
	check(game.data.baggies==2 and game.data.cash==57,"correct pickup stock and payout")
	game=Progress.new(directory)
	check(not game.claim("pickup",40401) and game.data.cash==57,"no duplicate claim after restart")
	check(game.start("sale",40500) and game.data.baggies==1,"sale reserves stock")
	check(game.claim("sale",40520) and game.data.cash==105 and game.data.baggies==1,"reserved stock charged once")
	check(Jobs.level(game.data.jobs_done)==2,"level two after three completed jobs")
	for id in Jobs.IDS:
		for tier in range(2,Jobs.THRESHOLDS.size()+1):
			var old:=Jobs.quote(id,tier-1)
			var new_quote:=Jobs.quote(id,tier)
			check(new_quote.seconds>old.seconds and new_quote.cash>old.cash,id+" duration and payout increase")
	check(game.start("rival",50000) and game.claim("rival",60000) and game.data.bricks==1,"rival job gains a brick")
	check(game.start("drop",70000) and game.data.bricks==0 and game.claim("drop",71000),"drop consumes one brick")
	check(game.start("meet",72000) and game.claim("meet",73000),"repeatable contact")
	var file:=FileAccess.open(directory.path_join("street-%d.save"%game.slot),FileAccess.WRITE)
	file.store_string("interrupted")
	file.close()
	game=Progress.new(directory)
	check(not game.locked and game.data.active.id=="meet","prior save recovered after interrupted latest write")
	var ui_dir:=directory.path_join("ui")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ui_dir))
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
	root.size=Vector2i(360,640)
	var ui=Scene.instantiate()
	ui.progress=Progress.new(ui_dir)
	root.add_child(ui)
	await process_frame
	await process_frame
	for id in Jobs.INTRO:
		ui.board.markers[id].pressed.emit()
		ui.action_button.pressed.emit()
		await process_frame
	check(ui.progress.data.cash==45 and ui.progress.data.jobs_done==1,"real buttons complete tutorial")
	ui.nav_buttons["inventory"].pressed.emit()
	check(ui.inventory.visible and not ui.board.visible,"inventory from normal navigation")
	ui._show_credits()
	check(ui.credits.visible,"licences screen can open")
	ui.credits.hide()
	ui.nav_buttons["map"].pressed.emit()
	ui.board.markers["pickup"].pressed.emit()
	ui.action_button.pressed.emit()
	await process_frame
	check(ui.progress.data.active.id=="pickup" and ui.clock_label!=null,"start and view timed job via UI")
	for point in Jobs.IDS:
		var button:Button=ui.board.markers[point]
		check(button.size.x>=48 and button.size.y>=48,"target size for "+point)
	for dimensions in [Vector2i(320,568),Vector2i(360,640),Vector2i(390,780)]:
		root.size=dimensions
		ui.size=Vector2(dimensions)
		await process_frame
		await process_frame
		var panel_rect: Rect2=ui.card.get_global_rect()
		var board_rect: Rect2=ui.board.get_global_rect()
		check(board_rect.end.y<=panel_rect.position.y+1 and board_rect.size.y>=140,"fixed map and card do not overlap")
		check(panel_rect.end.x<=dimensions.x+1 and panel_rect.end.y+48<=dimensions.y+1,"controls fit the phone viewport")
		print(dimensions," map ",board_rect,"; job card ",panel_rect)
	ui.queue_free()
	await process_frame
	for folder in [ui_dir,directory]:
		for nm in DirAccess.get_files_at(folder):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(folder.path_join(nm)))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(folder))
	print("%d checks, %d failed" % [checks,failed])
	quit(1 if failed else 0)
