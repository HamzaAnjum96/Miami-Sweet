extends SceneTree
## Writes the hand-drawn outline of Marea (our fictional Miami) to
## data/city/marea.tres. Mainland to the west with downtown on a river,
## Marea Bay with island chains and causeways, a long barrier beach to the
## east, a port island, a mansion key and a southern key over a long bridge.
##   godot --headless --script res://tools/marea_city.gd

const R := [Vector2(-10, 1212), Vector2(60, 1205), Vector2(120, 1186), Vector2(180, 1171),
	Vector2(240, 1179), Vector2(300, 1165), Vector2(360, 1150), Vector2(420, 1138),
	Vector2(483, 1124), Vector2(505, 1122)]


func _initialize() -> void:
	var c := CityData.new()
	var mainland := _poly([0, 0, 548, 0, 545, 80, 540, 160, 533, 240, 526, 310, 518, 380, 510, 430,
		506, 445, 503, 500, 500, 560, 497, 620, 494, 690, 490, 760, 487, 820, 486, 862, 489, 910,
		493, 960, 497, 995, 508, 1003, 516, 1018, 516, 1040, 508, 1052, 492, 1058, 488, 1066,
		486, 1095, 483, 1116, 481, 1135, 483, 1160, 485, 1182, 480, 1210, 474, 1250, 468, 1290,
		462, 1330, 452, 1380, 440, 1430, 426, 1480, 413, 1530, 405, 1570, 412, 1592, 404, 1612,
		392, 1640, 378, 1690, 362, 1740, 342, 1795, 320, 1850, 298, 1910, 276, 1970, 268, 2000, 0, 2000])
	var sea_side := [905, 0, 903, 120, 900, 260, 897, 400, 895, 540, 893, 680, 891, 820, 889, 960,
		886, 1080, 880, 1170, 870, 1230]
	var sol := _poly(sea_side + [855, 1266, 834, 1280, 812, 1272, 797, 1248, 788, 1205, 782, 1150,
		778, 1100, 774, 1040, 771, 980, 768, 915, 765, 860, 764, 840, 767, 790, 771, 720, 773, 650,
		771, 580, 768, 500, 766, 440, 767, 410, 771, 350, 777, 270, 782, 190, 786, 100, 790, 0])
	var cargo := _poly([520, 1166, 600, 1158, 680, 1162, 732, 1172, 742, 1188, 728, 1200, 680, 1208,
		600, 1212, 528, 1206, 514, 1188])
	var coral := _poly([655, 1560, 700, 1545, 742, 1568, 772, 1615, 786, 1690, 778, 1765, 750, 1835,
		708, 1878, 670, 1862, 650, 1805, 646, 1725, 648, 1640])
	c.land = [mainland, sol, cargo, coral, _ellipse(Vector2(640, 1105), 30, 14),
		_ellipse(Vector2(550, 1068), 24, 11), _ellipse(Vector2(598, 1415), 20, 32, 0.5)]
	for x in [540, 590, 640, 690, 735]:
		c.land.append(_ellipse(Vector2(x, 862 - (x - 486) * 12.0 / 279.0), 17, 9))
	c.ocean = _poly(sea_side + [858, 1270, 880, 1400, 820, 1560, 800, 1700, 800, 2600, 1600, 2600, 1600, -600, 905, -600])
	c.river = PackedVector2Array(R)
	c.highways = [
		_poly([325, -10, 330, 300, 334, 600, 330, 850, 326, 1000, 330, 1150, 322, 1300, 300, 1500, 268, 1700, 240, 2010]),
		_poly([-10, 1012, 150, 1012, 326, 1004, 420, 1030, 488, 1066]),
		_poly([330, 472, 420, 456, 506, 445]),
		_poly([834, -10, 832, 600, 828, 1000, 820, 1240])]
	c.parks = [_poly([492, 998, 507, 1004, 515, 1018, 515, 1040, 507, 1051, 492, 1056, 488, 1040, 489, 1010]),
		_poly([790, 560, 845, 555, 850, 660, 793, 668]),
		_poly([380, 1555, 404, 1570, 410, 1592, 402, 1612, 378, 1605, 370, 1580]),
		_poly([665, 1600, 740, 1590, 770, 1660, 765, 1760, 730, 1830, 690, 1840, 660, 1780, 655, 1680]),
		_poly([238, 1288, 262, 1288, 262, 1306, 238, 1306])]
	var beach: Array = []
	for k in range(0, sea_side.size(), 2):
		beach.append(Vector2(sea_side[k], sea_side[k + 1]))
	var inner := beach.map(func(p: Vector2) -> Vector2: return p + Vector2(-13, 0))
	inner.reverse()
	c.beaches = [PackedVector2Array(beach + inner)]
	c.airfield = _poly([10, 650, 150, 650, 150, 995, 10, 995])
	c.runways = [_poly([25, 700, 140, 700]), _poly([25, 945, 140, 945]), _poly([45, 690, 118, 975])]

	var la_loma := [150, 930, 335, 930, 335, 1156, 300, 1165, 240, 1179, 180, 1171, 150, 1177]
	var rio := [335, 930, 600, 930, 600, 1112, 483, 1124, 420, 1138, 360, 1150, 335, 1156]
	var marea := [150, 1177, 180, 1171, 240, 1179, 300, 1165, 335, 1156, 335, 1420, 150, 1420]
	var cristal := [335, 1156, 360, 1150, 420, 1138, 483, 1124, 600, 1112, 600, 1420, 335, 1420]
	c.districts = [
		_district("north_shore", "North Shore", [0, 0, 600, 0, 600, 640, 0, 640], 10, "#2f2746", Vector2(24, 24), 2, Vector2(260, 300)),
		_district("palmetto_field", "Palmetto Field", [0, 640, 150, 640, 150, 1000, 0, 1000], 10, "#262338", Vector2.ZERO, 0, Vector2(80, 820)),
		_district("mural_row", "Mural Row", [150, 640, 600, 640, 600, 930, 150, 930], 2, "#4a2b58", Vector2(30, 26), 3, Vector2(390, 662)),
		_district("la_loma", "La Loma", la_loma, 4, "#3a2c50", Vector2(22, 22), 2, Vector2(240, 1000)),
		_district("rio_centro", "Río Centro", rio, 1, "#4b3a6e", Vector2(20, 20), 7, Vector2(410, 950)),
		_district("little_marea", "Little Marea", marea, 1, "#5a3348", Vector2(24, 16), 2, Vector2(245, 1330)),
		_district("cristal", "Cristal", cristal, 3, "#3d4f73", Vector2(22, 28), 8, Vector2(400, 1345), 18),
		_district("westside", "Westside", [0, 1000, 150, 1000, 150, 1420, 0, 1420], 10, "#2f2746", Vector2(26, 22), 2, Vector2(75, 1300)),
		_district("mango_grove", "Mango Grove", [150, 1420, 600, 1420, 600, 1760, 150, 1760], 10, "#2f4a45", Vector2(26, 26), 1.5, Vector2(290, 1590), 32),
		_district("south_pines", "South Pines", [0, 1420, 150, 1420, 150, 1760, 600, 1760, 600, 2000, 0, 2000], 10, "#2f2746", Vector2(28, 24), 1.5, Vector2(150, 1880)),
		_district("north_sol", "North Sol", [740, 0, 920, 0, 920, 450, 740, 450], 10, "#3c3058", Vector2(20, 28), 3, Vector2(828, 230)),
		_district("mid_sol", "Mid Sol", [740, 450, 920, 450, 920, 900, 740, 900], 7, "#3b3a63", Vector2(22, 34), 6, Vector2(828, 720)),
		_district("south_sol", "South Sol", [740, 900, 920, 900, 920, 1300, 740, 1300], 5, "#6a3d5e", Vector2(16, 26), 2.5, Vector2(826, 990)),
		_district("cargo_key", "Cargo Key", [500, 1150, 760, 1150, 760, 1220, 500, 1220], 4, "#2b4a55", Vector2(36, 14), 2.5, Vector2(630, 1236)),
		_district("starling_key", "Starling Key", [600, 1085, 690, 1085, 690, 1125, 600, 1125], 9, "#4f4566", Vector2(20, 22), 2, Vector2(640, 1134)),
		_district("venetia_isles", "Venetia Isles", [515, 840, 760, 840, 760, 875, 515, 875], 6, "#5a3f66", Vector2(12, 9), 1.5, Vector2(640, 812)),
		_district("gull_isle", "", [520, 1050, 580, 1050, 580, 1085, 520, 1085], 5, "#3c3058", Vector2(14, 12), 1.5, Vector2.ZERO),
		_district("pelican_key", "", [570, 1380, 630, 1380, 630, 1450, 570, 1450], 10, "#2f4a45", Vector2(18, 18), 1.5, Vector2.ZERO),
		_district("coral_key", "Coral Key", [640, 1540, 800, 1540, 800, 1890, 640, 1890], 10, "#2f4f3f", Vector2(30, 30), 1.5, Vector2(715, 1710))]
	var grove: DistrictDef = c.districts[8]
	grove.empty_lots = 0.2
	var key: DistrictDef = c.districts[18]
	key.empty_lots = 0.4
	for d: DistrictDef in c.districts:
		if d.id in ["rio_centro", "cristal", "mid_sol"]:
			d.street = 6.0
			d.avenue_every = 3
	c.causeways = [
		_bridge("tide_pier_jetty", "", [515, 1030, 550, 1030], 1),
		_bridge("tide_causeway", "Tide Causeway", [488, 1066, 550, 1066, 620, 1070, 690, 1084, 740, 1112, 784, 1152], 5),
		_bridge("venetia_causeway", "Venetia Causeway", [486, 862, 765, 850], 6),
		_bridge("north_causeway", "North Causeway", [506, 445, 766, 428], 10),
		_bridge("port_bridge", "Port Bridge", [485, 1182, 516, 1186], 4),
		_bridge("starling_bridge", "", [640, 1072, 640, 1092], 9),
		_bridge("coral_bridge", "Coral Bridge", [466, 1300, 520, 1330, 575, 1380, 622, 1450, 655, 1530, 668, 1556], 10)]
	c.places = [
		_place("night_window", "Night Window", "little_marea", 245, 1262, "meet"),
		_place("tide_pier", "Tide Pier", "rio_centro", 547, 1030, "pickup"),
		_place("palm_arcade", "Palm Arcade", "rio_centro", 430, 1000, "sale"),
		_place("halo_lobby", "Halo Lobby", "cristal", 430, 1270, "sale"),
		_place("violet_yard", "Violet Yard", "mural_row", 265, 770, "rival"),
		_place("lockup", "Lock-up", "mural_row", 470, 720, "garage"),
		_place("safe_house", "Safe House", "mural_row", 205, 880, "den"),
		_place("stash_flat", "Stash Flat", "la_loma", 250, 1060, "den"),
		_place("marco_wharf", "Marco's Wharf", "cargo_key", 705, 1186, "pickup"),
		_place("warehouse", "Warehouse", "cargo_key", 565, 1188, "den"),
		_place("sunset_motors", "Sunset Motors", "cristal", 385, 1395, "car"),
		_place("body_shop", "Body Shop", "little_marea", 190, 1385, "garage"),
		_place("club_azul", "Club Azul", "south_sol", 845, 1150, "sale"),
		_place("hotel_mirage", "Hotel Mirage", "mid_sol", 855, 790, "sale"),
		_place("lantern_steps", "Lantern Steps", "venetia_isles", 640, 855, "drop"),
		_place("starling_estate", "Starling Estate", "starling_key", 640, 1105, "sale")]
	c.water_labels = {"MAREA BAY": Vector2(640, 640), "ATLANTIC": Vector2(900, 1790)}
	var err := ResourceSaver.save(c, "res://data/city/marea.tres")
	print("Saved Marea: %d districts, %d places (error %d)" % [c.districts.size(), c.places.size(), err])
	quit()


func _poly(xy: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in range(0, xy.size(), 2):
		out.append(Vector2(xy[k], xy[k + 1]))
	return out


func _ellipse(center: Vector2, rx: float, ry: float, turn := 0.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in 20:
		var a := TAU * k / 20.0
		out.append(center + Vector2(cos(a) * rx, sin(a) * ry).rotated(turn))
	return out


func _district(id: String, title: String, outline: Array, unlock: int, tint: String, block: Vector2,
		height: float, label_at: Vector2, angle := 0.0) -> DistrictDef:
	var d := DistrictDef.new()
	d.id = id
	d.title = title
	d.outline = _poly(outline)
	d.unlock_level = unlock
	d.tint = Color(tint)
	d.block = block
	d.height = height
	d.label_at = label_at
	d.grid_angle = angle
	return d


func _bridge(id: String, title: String, path: Array, unlock: int) -> CausewayDef:
	var b := CausewayDef.new()
	b.id = id
	b.title = title
	b.path = _poly(path)
	b.unlock_level = unlock
	return b


func _place(id: String, title: String, district: String, x: float, y: float, icon: String) -> PlaceDef:
	var p := PlaceDef.new()
	p.id = id
	p.title = title
	p.district = district
	p.position = Vector2(x, y)
	p.icon = icon
	return p
