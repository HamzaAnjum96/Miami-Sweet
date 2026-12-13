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
const CONTACTS := "res://data/contacts"
const MESSAGES := "res://data/messages"
const EVENTS := "res://data/events"


func _initialize() -> void:
	for folder in [JOBS, GATES, ASSETS, ITEMS, PERKS, CONTACTS, MESSAGES, EVENTS]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
		for file in DirAccess.get_files_at(folder):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(folder.path_join(file)))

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
	var warehouse := _asset("warehouse", "Dodge Island Warehouse", AssetDef.Kind.DEN, 4, "", 3, {"brick": 1})
	var lockup := _asset("lockup", "Lock-up", AssetDef.Kind.GARAGE, 1)
	var body_shop := _asset("body_shop", "Body Shop", AssetDef.Kind.GARAGE, 3)
	var car := _asset("car", "Car", AssetDef.Kind.VEHICLE, 0, "car")
	var van := _asset("van", "Van", AssetDef.Kind.VEHICLE, 0, "van")

	# Three independent starter offers. Lio fronts one sample.
	var j = _job(ContactJob.new(), "tut_meet", "Meet Lio", "night_window", 1, 0, 5)
	j.once = true
	j.sets_flag = "met_lio"
	j.verb = "Meet Lio"
	j.blurb = "Lio knows the nearby suppliers and buyers. Ask her what's open."
	_save_job(j)
	j = _job(PickupJob.new(), "tut_pickup", "Pick up the sugar", "tide_pier", 1, 0, 5)
	j.once = true
	j.price = 0
	j.amount = 1
	j.verb = "Collect 1 baggie"
	j.blurb = "One filled baggie is waiting under your name at the pier. Lio's covering it."
	_save_job(j)
	j = _job(SaleJob.new(), "tut_sale", "One-time arcade offer", "palm_arcade", 1, 0, 10)
	j.once = true
	j.price_each = 45
	j.verb = "Sell for $45"
	j.blurb = "This buyer pays $45 for one sugar baggie from your Stash."
	_save_job(j)

	# Level 1: buy a few baggies, sell them on the corner.
	j = _job(ContactJob.new(), "lio_catch_up", "Catch up with Lio", "night_window", 1, 30, 4)
	j.pay = 10
	_save_job(j)
	j = _job(PickupJob.new(), "pier_pickup", "Baggie pickup", "tide_pier", 1, 20, 3)
	j.price = 30
	j.amount = 3
	_save_job(j)
	j = _job(SaleJob.new(), "arcade_sale", "Corner sale", "palm_arcade", 1, 15, 3)
	j.price_each = 20
	j.turf = "violet"
	_save_job(j)
	j = _job(PickupJob.new(), "window_stock", "Night Window two-pack", "night_window", 1, 15, 2)
	j.price = 22
	j.amount = 2
	j.placement_notes = "Stock is sold from a walk-up window on a mainland street."
	_save_job(j)
	j = _job(SaleJob.new(), "pier_counter_sale", "Sell to the pier counter", "tide_pier", 1, 12, 3)
	j.price_each = 19
	j.placement_notes = "A small resale counter close to the public pier entrance."
	_save_job(j)

	# Level 2-3: bigger buys and sales, and the first street jobs.
	j = _job(PickupJob.new(), "pier_ten", "Ten-pack", "tide_pier", 2, 60, 8)
	j.price = 90
	j.amount = 10
	j.contact = "lio"
	j.pitch = "Ten-pack at {place}: {pay} for {get}. Fewer trips."
	_save_job(j)
	j = _job(StealJob.new(), "violet_stash", "Lift the Violet stash", "violet_yard", 2, 45, 8)
	j.amount = 3
	j.base_odds = 0.75
	j.contact = "nico"
	j.pitch = "The Violet crew left a stash at {place}. Lift it. Odds are {odds} it goes clean."
	_save_job(j)
	j = _job(SaleJob.new(), "halo_bundle", "Office bundle", "halo_lobby", 3, 90, 10)
	j.amount = 5
	j.price_each = 22
	j.contact = "lio"
	j.pitch = "Office crowd at {place} wants {need}. Pays {get}."
	_save_job(j)
	j = _job(AttackJob.new(), "violet_lookout", "Rattle the Violet lookout", "violet_yard", 3, 60, 12)
	j.target = "violet"
	j.pay = 60
	j.base_odds = 0.65
	j.bust_fine = 25
	j.contact = "nico"
	j.pitch = "Rattle the Violet lookout at {place}. Their corner goes quiet and the arcade pays more."
	_save_job(j)

	# Level 4: bricks and the first den.
	j = _job(ContactJob.new(), "meet_marco", "Meet Marco", "marco_wharf", 4, 30, 10)
	j.once = true
	j.sets_flag = "met_marco"
	j.contact = "lio"
	j.pitch = "Someone you should meet: Marco, at {place} on Dodge Island. He deals in bricks."
	_save_job(j)
	j = _job(PickupJob.new(), "marco_brick", "Brick from Marco", "marco_wharf", 4, 180, 15)
	j.price = 140
	j.item = "brick"
	j.amount = 1
	j.contact = "marco"
	j.pitch = "Bricks are in. {pay} each. Split one in a den and it's 20 baggies."
	_save_job(j)
	_save_job(_pitched(_buy("buy_stash_flat", "Rent the Stash Flat", "stash_flat", 4, 600, 60, stash_flat, true), "dina", "Dina Reyes, real estate. A flat just came up in Overtown, room to split bricks. {pay}."))
	_save_job(_split("split_flat", "stash_flat", 4, 360))

	# Level 5: a garage and a car open the MacArthur Causeway to South Beach.
	_save_job(_pitched(_buy("buy_lockup", "Rent the Lock-up", "lockup", 5, 1500, 90, lockup, true), "dina", "A lock-up in Wynwood. One bay, quiet street. {pay}."))
	_save_job(_pitched(_buy("buy_car", "Buy a car", "sunset_motors", 5, 1200, 60, car, false, [has_garage]), "sunset", "Sunset Motors. Cars for people who don't ask questions. {pay}."))
	j = _job(SaleJob.new(), "club_supply", "Club Azul supply", "club_azul", 5, 480, 30)
	j.amount = 10
	j.price_each = 30
	j.vehicle = "car"
	j.contact = "nico"
	j.pitch = "Club Azul in South Beach wants {need} a night. Bring the car. Pays {get}."
	_save_job(j)

	# Level 6-7: brick drops, a bigger den, hotel supply.
	j = _job(SaleJob.new(), "lantern_drop", "Lantern Steps drop", "lantern_steps", 6, 300, 30)
	j.item = "brick"
	j.price_each = 300
	j.vehicle = "car"
	j.contact = "marco"
	j.pitch = "A buyer at {place} takes a whole brick for {get}."
	_save_job(j)
	j = _job(StealJob.new(), "violet_van", "Hit the Violet van", "violet_yard", 6, 360, 40)
	j.item = "brick"
	j.amount = 1
	j.base_odds = 0.55
	j.bust_fine = 100
	j.vehicle = "car"
	j.contact = "nico"
	j.pitch = "The Violet van parks at {place} overnight. There's a brick in the back."
	_save_job(j)
	_save_job(_pitched(_buy("buy_safe_house", "Buy the Safe House", "safe_house", 7, 3000, 120, safe_house, true), "dina", "Safe house in Allapattah. Two rooms and more stash space. {pay}."))
	_save_job(_split("split_safe", "safe_house", 7, 300))
	j = _job(SaleJob.new(), "hotel_supply", "Hotel Mirage supply", "hotel_mirage", 7, 720, 45)
	j.amount = 15
	j.price_each = 32
	j.vehicle = "car"
	j.contact = "lio"
	j.pitch = "Hotel Mirage on Mid-Beach. {need} for the guests, {get} for you."
	_save_job(j)

	# Level 8-10: vans, bulk hauls, high rollers, the warehouse.
	_save_job(_pitched(_buy("buy_body_shop", "Buy the Body Shop", "body_shop", 8, 7500, 180, body_shop, true), "dina", "A body shop in Allapattah. Three bays. {pay}."))
	_save_job(_pitched(_buy("buy_van", "Buy a van", "sunset_motors", 8, 4500, 90, van, false, [has_garage]), "sunset", "Vans just came in. {pay}. Room for bulk."))
	j = _job(PickupJob.new(), "van_haul", "Van haul", "marco_wharf", 8, 600, 40)
	j.price = 390
	j.item = "brick"
	j.amount = 3
	j.vehicle = "van"
	j.contact = "marco"
	j.pitch = "Three bricks at a time if you bring a van. {pay}."
	_save_job(j)
	j = _job(SaleJob.new(), "starling_party", "Star Island party", "starling_estate", 9, 1500, 80)
	j.amount = 20
	j.price_each = 36
	j.vehicle = "car"
	j.contact = "lio"
	j.pitch = "Party at {place} on Star Island. They want {need}. Pays {get}."
	_save_job(j)
	_save_job(_pitched(_buy("buy_warehouse", "Buy the Dodge Island warehouse", "warehouse", 10, 15000, 300, warehouse, true), "dina", "The big one: a warehouse on Dodge Island. Four rooms. {pay}."))
	_save_job(_split("split_warehouse", "warehouse", 10, 240))

	_contacts()
	_messages()
	_events()
	print("Wrote %d jobs, %d texts, %d events" % [DirAccess.get_files_at(JOBS).size(),
		DirAccess.get_files_at(MESSAGES).size(), DirAccess.get_files_at(EVENTS).size()])
	quit()


func _pitched(job: Job, contact: String, pitch: String) -> Job:
	job.contact = contact
	job.pitch = pitch
	return job


func _contacts() -> void:
	for c in [["lio", "Lio", "Fixer", "#ff9f89"], ["nico", "Nico", "Street", "#b59cf2"],
			["marco", "Marco", "Bricks, Dodge Island", "#ffd59d"], ["dina", "Dina Reyes", "Real estate", "#85e6cd"],
			["sunset", "Sunset Motors", "Cars", "#fb7da3"], ["rosa", "Tía Rosa", "Bake sales", "#f6b26b"]]:
		var contact := ContactDef.new()
		contact.id = c[0]
		contact.title = c[1]
		contact.role = c[2]
		contact.color = Color(c[3])
		_save(contact, CONTACTS.path_join(contact.id + ".tres"))


func _messages() -> void:
	_text("welcome", "lio", "Lio here. Stop by the Night Window for leads or paid work. The city's open for business.",
		MessageDef.Trigger.START, "", 1, "maps:night_window", "Open in Maps")
	_text("tut_pickup", "lio", "There's a free baggie at Tide Pier. Keep it in Stash or sell it when you find a buyer.",
		MessageDef.Trigger.FLAG, "done:tut_meet", 1, "maps:tide_pier:tut_pickup", "Open in Maps")
	_text("tut_sale", "lio", "One buyer at Palm Arcade offers $45 for a baggie. Take it if you feel like selling.",
		MessageDef.Trigger.FLAG, "done:tut_pickup", 1, "maps:palm_arcade:tut_sale", "Open in Maps")
	_text("tut_done", "lio", "The arcade paid up. Keep stock or make another sale whenever it suits you. Each offer in Maps shows the price.",
		MessageDef.Trigger.FLAG, "done:tut_sale", 1, "maps:tide_pier:pier_pickup", "Open in Maps")
	_text("stash_tip", "nico", "Your stock shares one Stash. Open Targets there to see what you're working toward across town.",
		MessageDef.Trigger.FLAG, "done:tut_sale", 1, "stash", "Open Stash", 1)
	_text("perk_tip", "nico", "Level 2. That's a perk point. Spend it in your Stash.",
		MessageDef.Trigger.LEVEL, "", 2, "stash", "Open Stash")
	_text("rosa_hello", "rosa", "Tía Rosa here. I run the bake sales. When there's something on, sweets sell for more. Check your Calendar.",
		MessageDef.Trigger.LEVEL, "", 2, "calendar", "Open Calendar", 1)
	_text("den_tip", "marco", "Split a brick in a den and you get 20 baggies. No den yet? Dina has places.",
		MessageDef.Trigger.FLAG, "met_marco", 1, "estate:buy_stash_flat", "View listing")


func _text(id: String, contact: String, text: String, trigger: MessageDef.Trigger, flag: String, level: int,
		link: String, label: String, order := 0) -> void:
	var m := MessageDef.new()
	m.id = id
	m.contact = contact
	m.text = text
	m.trigger = trigger
	m.flag = flag
	m.level = level
	m.link = link
	m.link_label = label
	m.order = order
	_save(m, MESSAGES.path_join(id + ".tres"))


func _events() -> void:
	var bake := _event("bake_sale", "Bake sale", "Saturdays, somewhere different each week. Everyone wants sweets.",
		0.4, 0.3, "rosa", "#ffd59d",
		"Bake sale {when} in {where}. Sales there pay {price} more and jobs run {time} faster. Bring stock.",
		"The bake sale is on in {where} until {until}. Sell there while it lasts.")
	bake.repeat = EventDef.Repeat.WEEKLY
	bake.weekday = 6
	bake.start_hour = 10
	bake.hours = 10
	bake.districts = PackedStringArray(["downtown", "brickell", "south_beach", "downtown", "brickell", "mid_beach"])
	bake.rotate = true
	_save(bake, EVENTS.path_join("bake_sale.tres"))
	_yearly(_event("valentines", "Valentine's week", "Sweets for sweethearts.", 0.2, 0.1, "nico", "#fb7da3",
		"Valentine's week starts {when}. Sales pay {price} more all over the city.",
		"Valentine's week is on until {until}. Sales +{price} everywhere."), 2, 10, 2, 16)
	var spring := _event("spring_break", "Spring break", "The beaches fill up.", 0.35, 0.2, "nico", "#85e6cd",
		"Spring break starts {when}. {where} will be packed: sales there pay {price} more.",
		"Spring break is on until {until}. Sell in {where} for {price} more.")
	spring.districts = PackedStringArray(["south_beach", "mid_beach", "north_beach"])
	_yearly(spring, 3, 6, 3, 20)
	_yearly(_event("fourth_of_july", "Fourth of July", "Everyone's at a barbecue; the streets are quiet.", 0.1, 0.3,
		"marco", "#ff9f89", "Fourth of July from {when}. Quiet streets: jobs run {time} faster.",
		"Fourth of July until {until}. Jobs run {time} faster, sales pay {price} more."), 7, 2, 7, 5)
	_yearly(_event("halloween", "Halloween", "Candy season. The whole city has a sweet tooth.", 0.25, 0.25,
		"lio", "#ff9f89", "Halloween week starts {when}. Sales pay {price} more and jobs run {time} faster across the city.",
		"Halloween is on until {until}. Sales +{price}, jobs {time} faster. Go."), 10, 24, 11, 1)
	_yearly(_event("winter_holidays", "Winter holidays", "Parties every night until New Year.", 0.3, 0.2,
		"lio", "#85e6cd", "The holidays start {when}. Parties every night: sales pay {price} more and jobs run {time} faster.",
		"Holiday season until {until}. Sales +{price}, jobs {time} faster."), 12, 18, 1, 2)


func _event(id: String, title: String, blurb: String, price: float, cut: float, contact: String, color: String,
		soon: String, start: String) -> EventDef:
	var e := EventDef.new()
	e.id = id
	e.title = title
	e.blurb = blurb
	e.price_boost = price
	e.time_cut = cut
	e.contact = contact
	e.color = Color(color)
	e.soon_text = soon
	e.start_text = start
	return e


func _yearly(e: EventDef, start_month: int, start_day: int, end_month: int, end_day: int) -> void:
	e.repeat = EventDef.Repeat.YEARLY
	e.start_month = start_month
	e.start_day = start_day
	e.end_month = end_month
	e.end_day = end_day
	_save(e, EVENTS.path_join(e.id + ".tres"))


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
	item.sprite = load("res://assets/pixel/products/%s.png" % id)
	item.small_sprite = load("res://assets/pixel/products/%s_small.png" % id)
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
