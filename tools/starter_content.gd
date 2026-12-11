extends SceneTree
## Writes the starter jobs to data/jobs as .tres files, the way a designer
## would author them in the Inspector. Run once:
##   godot --headless --script res://tools/starter_content.gd
## All numbers are prototype values for playtesting.

const JOBS := "res://data/jobs"
const GATES := "res://data/gates"
const ASSETS := "res://data/assets"
const ITEMS := "res://data/items"
const PERKS := "res://data/perks"


func _initialize() -> void:
	for folder in [JOBS, GATES, ASSETS, ITEMS, PERKS]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
		for file in DirAccess.get_files_at(folder):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(folder.path_join(file)))

	var met_lio := _flag("done:tut_meet", "Meet Lio first")
	var picked := _flag("done:tut_pickup", "Pick up the sugar first")
	var trained := _flag("done:tut_sale", "Finish your first sale")
	var met_marco := _flag("met_marco", "Meet Marco at the wharf")
	var has_garage := OwnsRequirement.new()
	has_garage.kind = AssetDef.Kind.GARAGE
	_save(has_garage, GATES.path_join("has_garage.tres"))

	# What you carry: a baggie shares a block with 2 more, a brick fills one.
	_item("baggie", "Sugar baggie", "Sugar baggies", "bag", 3)
	_item("brick", "Sugar brick", "Sugar bricks", "brick", 1)

	# Perks: one point per level after the first.
	_perk("deep_pockets", "Deep Pockets", "A jacket with room for more.", 2, 3, 1, 1, {})
	_perk("tight_packing", "Tight Packing", "Pack baggies flatter so more share a block.", 3, 2, 1, 0, {"baggie": 1})
	_perk("brick_strap", "Brick Strap", "Strap two bricks into the space of one.", 6, 1, 2, 0, {"brick": 1})

	# Dens add stash space, and the better ones pack tighter.
	var stash_flat := _asset("stash_flat", "Stash Flat", AssetDef.Kind.DEN, 1, "", 1, {})
	var safe_house := _asset("safe_house", "Safe House", AssetDef.Kind.DEN, 2, "", 2, {"baggie": 1})
	var warehouse := _asset("warehouse", "Cargo Key Warehouse", AssetDef.Kind.DEN, 4, "", 3, {"brick": 1})
	var lockup := _asset("lockup", "Lock-up", AssetDef.Kind.GARAGE, 1)
	var body_shop := _asset("body_shop", "Body Shop", AssetDef.Kind.GARAGE, 3)
	var car := _asset("car", "Car", AssetDef.Kind.VEHICLE, 0, "car")
	var van := _asset("van", "Van", AssetDef.Kind.VEHICLE, 0, "van")

	# Tutorial: three instant story beats. Lio fronts the first baggie.
	var j = _job(ContactJob.new(), "tut_meet", "Meet Lio", "night_window", 1, 0, 5)
	j.once = true
	j.sets_flag = "met_lio"
	j.verb = "Meet Lio"
	j.blurb = "Lio has a buyer and one small job for you. Meet her at the Night Window."
	_save_job(j)
	j = _job(PickupJob.new(), "tut_pickup", "Pick up the sugar", "tide_pier", 1, 0, 5, [met_lio])
	j.once = true
	j.price = 0
	j.amount = 1
	j.verb = "Collect 1 baggie"
	j.blurb = "One filled baggie is waiting under your name at the pier. Lio's covering it."
	_save_job(j)
	j = _job(SaleJob.new(), "tut_sale", "Make your first sale", "palm_arcade", 1, 0, 10, [picked])
	j.once = true
	j.price_each = 45
	j.verb = "Sell for $45"
	j.blurb = "The buyer is at Palm Arcade. Hand over the baggie and collect $45."
	_save_job(j)

	# Level 1: buy a few baggies, sell them on the corner.
	j = _job(ContactJob.new(), "lio_catch_up", "Catch up with Lio", "night_window", 1, 30, 4, [trained])
	j.pay = 10
	_save_job(j)
	j = _job(PickupJob.new(), "pier_pickup", "Baggie pickup", "tide_pier", 1, 20, 3, [trained])
	j.price = 30
	j.amount = 3
	_save_job(j)
	j = _job(SaleJob.new(), "arcade_sale", "Corner sale", "palm_arcade", 1, 15, 3, [trained])
	j.price_each = 20
	j.turf = "violet"
	_save_job(j)

	# Level 2-3: bigger buys and sales, and the first street jobs.
	j = _job(PickupJob.new(), "pier_ten", "Ten-pack", "tide_pier", 2, 60, 8)
	j.price = 90
	j.amount = 10
	_save_job(j)
	j = _job(StealJob.new(), "violet_stash", "Lift the Violet stash", "violet_yard", 2, 45, 8)
	j.amount = 3
	j.base_odds = 0.75
	_save_job(j)
	j = _job(SaleJob.new(), "halo_bundle", "Office bundle", "halo_lobby", 3, 90, 10)
	j.amount = 5
	j.price_each = 22
	_save_job(j)
	j = _job(AttackJob.new(), "violet_lookout", "Rattle the Violet lookout", "violet_yard", 3, 60, 12)
	j.target = "violet"
	j.pay = 60
	j.base_odds = 0.65
	j.bust_fine = 25
	_save_job(j)

	# Level 4: bricks and the first den.
	j = _job(ContactJob.new(), "meet_marco", "Meet Marco", "marco_wharf", 4, 30, 10)
	j.once = true
	j.sets_flag = "met_marco"
	_save_job(j)
	j = _job(PickupJob.new(), "marco_brick", "Brick from Marco", "marco_wharf", 4, 180, 15, [met_marco])
	j.price = 140
	j.item = "brick"
	j.amount = 1
	_save_job(j)
	_save_job(_buy("buy_stash_flat", "Rent the Stash Flat", "stash_flat", 4, 600, 60, stash_flat, true))
	_save_job(_split("split_flat", "stash_flat", 4, 360))

	# Level 5: a garage and a car open the causeway to Sol Beach.
	_save_job(_buy("buy_lockup", "Rent the Lock-up", "lockup", 5, 1500, 90, lockup, true))
	_save_job(_buy("buy_car", "Buy a car", "sunset_motors", 5, 1200, 60, car, false, [has_garage]))
	j = _job(SaleJob.new(), "club_supply", "Club Azul supply", "club_azul", 5, 480, 30)
	j.amount = 10
	j.price_each = 30
	j.vehicle = "car"
	_save_job(j)

	# Level 6-7: brick drops, a bigger den, hotel supply.
	j = _job(SaleJob.new(), "lantern_drop", "Lantern Steps drop", "lantern_steps", 6, 300, 30)
	j.item = "brick"
	j.price_each = 300
	j.vehicle = "car"
	_save_job(j)
	j = _job(StealJob.new(), "violet_van", "Hit the Violet van", "violet_yard", 6, 360, 40)
	j.item = "brick"
	j.amount = 1
	j.base_odds = 0.55
	j.bust_fine = 100
	j.vehicle = "car"
	_save_job(j)
	_save_job(_buy("buy_safe_house", "Buy the Safe House", "safe_house", 7, 3000, 120, safe_house, true))
	_save_job(_split("split_safe", "safe_house", 7, 300))
	j = _job(SaleJob.new(), "hotel_supply", "Hotel Mirage supply", "hotel_mirage", 7, 720, 45)
	j.amount = 15
	j.price_each = 32
	j.vehicle = "car"
	_save_job(j)

	# Level 8-10: vans, bulk hauls, high rollers, the warehouse.
	_save_job(_buy("buy_body_shop", "Buy the Body Shop", "body_shop", 8, 7500, 180, body_shop, true))
	_save_job(_buy("buy_van", "Buy a van", "sunset_motors", 8, 4500, 90, van, false, [has_garage]))
	j = _job(PickupJob.new(), "van_haul", "Van haul", "marco_wharf", 8, 600, 40, [met_marco])
	j.price = 390
	j.item = "brick"
	j.amount = 3
	j.vehicle = "van"
	_save_job(j)
	j = _job(SaleJob.new(), "starling_party", "Starling Key party", "starling_estate", 9, 1500, 80)
	j.amount = 20
	j.price_each = 36
	j.vehicle = "car"
	_save_job(j)
	_save_job(_buy("buy_warehouse", "Buy the Cargo Key warehouse", "warehouse", 10, 15000, 300, warehouse, true))
	_save_job(_split("split_warehouse", "warehouse", 10, 240))

	print("Wrote %d jobs" % DirAccess.get_files_at(JOBS).size())
	quit()


func _job(job: Job, id: String, title: String, place: String, level: int, seconds: int,
		rep: int, gates: Array[Requirement] = []) -> Job:
	job.id = id
	job.title = title
	job.place = place
	job.min_level = level
	job.seconds = seconds
	job.rep = rep
	job.requirements = gates
	return job


func _buy(id: String, title: String, place: String, level: int, price: int, seconds: int,
		asset: AssetDef, once: bool, gates: Array[Requirement] = []) -> AcquireJob:
	var j := _job(AcquireJob.new(), id, title, place, level, seconds, 15, gates) as AcquireJob
	j.asset = asset
	j.price = price
	j.once = once
	return j


func _split(id: String, place: String, level: int, seconds: int) -> ProcessJob:
	return _job(ProcessJob.new(), id, "Split a brick", place, level, seconds, 10) as ProcessJob


func _flag(flag: String, hint: String) -> FlagRequirement:
	var gate := FlagRequirement.new()
	gate.flag = flag
	gate.hint = hint
	_save(gate, GATES.path_join(flag.replace(":", "_") + ".tres"))
	return gate


func _asset(id: String, title: String, kind: AssetDef.Kind, capacity: int, vehicle_type := "",
		rows := 0, stacks := {}) -> AssetDef:
	var a := AssetDef.new()
	a.id = id
	a.title = title
	a.kind = kind
	a.capacity = capacity
	a.vehicle_type = vehicle_type
	a.inventory_rows = rows
	a.stack_bonus = stacks
	_save(a, ASSETS.path_join(id + ".tres"))
	return a


func _item(id: String, title: String, plural: String, icon: String, stack: int) -> void:
	var item := ItemDef.new()
	item.id = id
	item.title = title
	item.plural = plural
	item.icon = icon
	item.stack = stack
	_save(item, ITEMS.path_join(id + ".tres"))


func _perk(id: String, title: String, blurb: String, level: int, ranks: int, cost: int, rows: int,
		stacks: Dictionary) -> void:
	var perk := PerkDef.new()
	perk.id = id
	perk.title = title
	perk.blurb = blurb
	perk.min_level = level
	perk.max_rank = ranks
	perk.cost = cost
	perk.rows = rows
	perk.stack_bonus = stacks
	_save(perk, PERKS.path_join(id + ".tres"))


func _save_job(job: Job) -> void:
	_save(job, JOBS.path_join(job.id + ".tres"))


func _save(res: Resource, path: String) -> void:
	var err := ResourceSaver.save(res, path)
	assert(err == OK, "Could not save " + path)
	res.take_over_path(path)
