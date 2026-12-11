extends SceneTree
## Writes data/city/miami.tres: Miami condensed to a portrait map of fewer,
## larger blocks. Neighbourhoods, water, streets, causeways and parks keep
## their real names; every business on the map is invented.
##   godot --headless --script res://tools/miami_city.gd
## Units are map units on a 1000 x 2000 sheet. North is up.

const OUT := "res://data/city/miami.tres"
const RIVER := [Vector2(-10, 1000), Vector2(40, 1012), Vector2(90, 1035), Vector2(140, 1058), Vector2(185, 1072),
	Vector2(225, 1088), Vector2(262, 1100), Vector2(296, 1116), Vector2(330, 1128), Vector2(362, 1140),
	Vector2(390, 1150), Vector2(412, 1152)]


func _initialize() -> void:
	var city := CityData.new()
	city.size = Vector2(1000, 2000)
	var mainland := _poly([430, 0, 428, 80, 424, 170, 420, 260, 418, 330, 414, 400, 410, 480, 407, 560, 405, 640,
		404, 705, 402, 780, 400, 850, 397, 925, 399, 960, 404, 985, 412, 998, 421, 1010, 424, 1030, 421, 1050,
		412, 1066, 403, 1078, 402, 1095, 400, 1120, 398, 1145, 397, 1158, 394, 1185, 390, 1210, 384, 1240,
		377, 1270, 370, 1300, 361, 1330, 350, 1365, 336, 1400, 320, 1440, 300, 1485, 280, 1525, 262, 1555,
		270, 1565, 266, 1580, 252, 1585, 240, 1610, 226, 1650, 210, 1700, 190, 1760, 168, 1830, 146, 1900,
		124, 1960, 110, 2000, 0, 2000, 0, 0])
	var beach_sea := [918, 0, 914, 120, 910, 240, 906, 360, 902, 480, 898, 600, 894, 720, 890, 840, 887, 950,
		884, 1050, 879, 1130, 872, 1175, 862, 1203, 846, 1216, 826, 1219, 808, 1210]
	var beach_bay := [796, 1190, 786, 1160, 776, 1130, 764, 1112, 760, 1080, 757, 1040, 757, 1000, 760, 960,
		771, 930, 770, 900, 766, 870, 768, 830, 774, 790, 779, 750, 782, 715, 786, 670, 790, 620, 794, 560,
		798, 500, 802, 440, 806, 380, 809, 340, 812, 280, 815, 200, 818, 120, 820, 40, 821, 0]
	var miami_beach := _poly(beach_sea + beach_bay)
	var key_biscayne := _poly([604, 1505, 630, 1495, 652, 1510, 668, 1550, 680, 1610, 686, 1680, 682, 1750,
		670, 1810, 650, 1855, 628, 1872, 608, 1860, 598, 1820, 596, 1760, 600, 1700, 598, 1640, 594, 1580, 596, 1530])
	city.land = [mainland, miami_beach,
		_poly([430, 975, 450, 966, 476, 968, 490, 980, 486, 996, 464, 1004, 440, 1000, 430, 990]),  # Watson Island
		_ellipse(Vector2(598, 1018), 26, 7, -0.25),  # Palm Island
		_ellipse(Vector2(634, 1000), 22, 7, -0.25),  # Hibiscus Island
		_ellipse(Vector2(690, 1050), 30, 12, -0.2),  # Star Island
		_poly([430, 1088, 470, 1083, 530, 1086, 590, 1092, 640, 1100, 672, 1110, 680, 1120, 660, 1128, 600, 1126,
			540, 1122, 480, 1118, 436, 1112, 430, 1100]),  # Dodge Island
		_ellipse(Vector2(742, 845), 12, 7), _ellipse(Vector2(744, 868), 12, 7),  # Sunset Islands
		_ellipse(Vector2(760, 640), 14, 22),  # La Gorce Island
		_ellipse(Vector2(590, 336), 30, 10), _ellipse(Vector2(640, 340), 22, 9),  # North Bay Village
		_poly([772, 1250, 800, 1240, 826, 1246, 834, 1262, 818, 1278, 790, 1280, 772, 1268]),  # Fisher Island
		_ellipse(Vector2(420, 1176), 16, 11),  # Brickell Key
		_poly([470, 1385, 510, 1370, 555, 1378, 590, 1400, 600, 1430, 580, 1460, 540, 1470, 500, 1462, 474, 1440,
			462, 1410]),  # Virginia Key
		key_biscayne]
	for x in [448, 500, 552, 604, 656]:  # The Venetian Islands
		city.land.append(_ellipse(Vector2(x, 924 + (x - 448) * 0.02), 20, 8))
	city.land.append(_ellipse(Vector2(730, 929), 26, 10))  # Belle Isle
	city.ocean = _poly(beach_sea.slice(0, 28) + [870, 1236, 850, 1290, 760, 1330, 650, 1372, 606, 1440, 630, 1490,
		652, 1510, 668, 1550, 680, 1610, 686, 1680, 682, 1750, 670, 1810, 650, 1855, 628, 1872, 560, 2000,
		1100, 2000, 1100, -600, 918, -600])
	city.waterways = [PackedVector2Array(RIVER),
		_poly([808, 410, 835, 430, 843, 470, 847, 560, 849, 650, 847, 740, 842, 800]),  # Indian Creek
		_poly([842, 800, 805, 828, 768, 842])]  # Collins Canal
	city.waterway_widths = PackedFloat32Array([9, 6, 5])

	city.roads = [
		_road("I-95", RoadDef.Kind.HIGHWAY, "95", [258, -10, 258, 300, 256, 600, 255, 850, 255, 960, 262, 1100, 275, 1250]),
		_road("US 1", RoadDef.Kind.HIGHWAY, "1", [275, 1250, 250, 1400, 205, 1560, 160, 1720, 110, 1880, 75, 2010]),
		_road("I-395", RoadDef.Kind.HIGHWAY, "395", [255, 948, 320, 955, 380, 962, 400, 965]),
		_road("SR 836", RoadDef.Kind.HIGHWAY, "836", [-10, 905, 120, 915, 255, 948]),
		_road("I-195", RoadDef.Kind.HIGHWAY, "195", [256, 705, 330, 707, 404, 708]),
		_road("SR 112", RoadDef.Kind.HIGHWAY, "112", [-10, 568, 150, 566, 256, 562]),
		_road("Biscayne Blvd", RoadDef.Kind.MAIN, "", [395, 0, 392, 300, 388, 600, 385, 700, 382, 900, 384, 960,
			392, 990, 394, 1060, 391, 1140]),
		_road("Brickell Ave", RoadDef.Kind.MAIN, "", [388, 1158, 381, 1215, 366, 1280, 352, 1330]),
		_road("S Bayshore Dr", RoadDef.Kind.MAIN, "", [352, 1336, 324, 1412, 290, 1488, 256, 1546]),
		_road("Calle Ocho", RoadDef.Kind.MAIN, "", [0, 1222, 150, 1222, 300, 1222, 334, 1219]),
		_road("Flagler St", RoadDef.Kind.MAIN, "", [300, 1108, 396, 1110]),
		_road("NE 79th St", RoadDef.Kind.MAIN, "", [0, 335, 418, 331]),
		_road("Coral Way", RoadDef.Kind.MAIN, "", [0, 1300, 150, 1300, 300, 1298]),
		_road("Collins Ave", RoadDef.Kind.MAIN, "", [866, 0, 862, 300, 866, 440, 870, 600, 872, 800, 866, 980,
			858, 1100, 852, 1190]),
		_road("Ocean Dr", RoadDef.Kind.MAIN, "", [872, 1020, 868, 1100, 857, 1172]),
		_road("Alton Rd", RoadDef.Kind.MAIN, "", [780, 1110, 776, 1000, 780, 900, 788, 800, 796, 700, 804, 600]),
		_road("5th St", RoadDef.Kind.MAIN, "", [764, 1112, 866, 1112]),
		_road("41st St", RoadDef.Kind.MAIN, "", [782, 713, 880, 713]),
		_road("Lincoln Rd", RoadDef.Kind.MAIN, "", [764, 1012, 870, 1012]),
		_road("Crandon Blvd", RoadDef.Kind.MAIN, "", [606, 1505, 630, 1600, 640, 1700, 636, 1800]),
		_road("", RoadDef.Kind.MAIN, "", [464, 1395, 530, 1420, 596, 1445])]

	city.parks = [
		_poly([388, 1046, 419, 1048, 412, 1064, 402, 1078, 388, 1078]),  # Bayfront Park
		_poly([382, 966, 398, 962, 402, 982, 384, 986]),  # Museum Park
		_poly([386, 846, 399, 846, 398, 866, 386, 866]),  # Margaret Pace Park
		_poly([226, 1228, 240, 1228, 240, 1238, 226, 1238]),  # Domino Park
		_poly([790, 1048, 816, 1048, 816, 1078, 790, 1078]),  # Flamingo Park
		_poly([826, 1196, 856, 1190, 850, 1208, 828, 1212]),  # South Pointe Park
		_poly([812, 540, 838, 540, 838, 640, 812, 640]),  # golf course, Mid-Beach
		_poly([822, 130, 854, 130, 854, 240, 822, 240]),  # golf course, North Beach
		_poly([612, 1520, 645, 1516, 655, 1575, 616, 1585]),  # Crandon Park
		_poly([602, 1790, 660, 1790, 652, 1846, 630, 1862, 606, 1850]),  # Cape Florida
		_poly([556, 1388, 582, 1400, 588, 1428, 570, 1438, 552, 1420]),  # Virginia Key Beach
		_poly([250, 1520, 272, 1522, 266, 1540, 250, 1540])]  # Peacock Park
	city.beaches = [
		_poly([918, 0, 914, 120, 910, 240, 906, 360, 902, 480, 898, 600, 894, 720, 890, 840, 887, 950, 884, 1050,
			879, 1130, 872, 1175, 863, 1172, 870, 1128, 875, 1050, 878, 950, 881, 840, 885, 720, 889, 600,
			893, 480, 897, 360, 901, 240, 905, 120, 909, 0]),
		_poly([652, 1510, 668, 1550, 680, 1610, 686, 1680, 682, 1750, 670, 1810, 650, 1855, 643, 1851, 663, 1806,
			675, 1750, 679, 1680, 673, 1612, 661, 1553, 646, 1514]),
		_poly([590, 1400, 600, 1430, 580, 1460, 574, 1456, 594, 1430, 585, 1404])]
	city.airfield = _poly([8, 575, 146, 575, 146, 842, 8, 842])
	city.runways = [_poly([20, 612, 134, 604]), _poly([20, 700, 134, 692]), _poly([24, 800, 134, 796])]
	city.yards = [Rect2(445, 1092, 190, 22)]
	city.piers = [_poly([312, 1462, 338, 1456]), _poly([306, 1474, 334, 1468]), _poly([300, 1486, 328, 1480]),
		_poly([781, 1148, 758, 1150]), _poly([786, 1163, 763, 1166]), _poly([791, 1178, 768, 1182])]
	city.lighthouses = PackedVector2Array([Vector2(630, 1862)])

	var allapattah := _poly([-20, 850, 150, 850, 150, 700, 255, 700]) + _river(255, -20)
	var mid_beach := _poly([756, 420, 940, 420, 940, 850, 756, 850, 756, 680, 740, 680, 740, 600, 756, 600])
	city.districts = [
		_district("little_haiti", "Little Haiti", _rect(-20, -20, 255, 560), 10, "#3f3452", Vector2(26, 24), 1.6, Vector2(128, 290), 0.0, 0.06),
		_district("upper_east_side", "Upper East Side", _rect(255, -20, 440, 560), 10, "#3e3a5e", Vector2(24, 24), 2.0, Vector2(338, 240), 0.0, 0.08),
		_district("design_district", "Design District", _rect(150, 560, 440, 700), 10, "#5a4470", Vector2(22, 22), 3.0, Vector2(300, 618)),
		_district("airport", "Miami International", _rect(-20, 560, 150, 850), 10, "#2b2740", Vector2.ZERO, 0.0, Vector2(77, 862)),
		_district("allapattah", "Allapattah", allapattah, 7, "#433856", Vector2(26, 22), 2.0, Vector2(118, 975)),
		_district("wynwood", "Wynwood", _rect(255, 700, 330, 900), 2, "#6a3d5e", Vector2(26, 20), 2.2, Vector2(292, 735)),
		_district("edgewater", "Edgewater", _rect(330, 700, 426, 955), 2, "#55457c", Vector2(20, 20), 6.0, Vector2(366, 790)),
		_district("overtown", "Overtown", _poly([255, 900, 330, 900]) + _river(330, 255), 4, "#4a3a62", Vector2(22, 22), 3.0, Vector2(292, 960)),
		_district("downtown", "Downtown", _poly([330, 955, 426, 955]) + _river(426, 330), 1, "#5b4680", Vector2(18, 18), 8.0, Vector2(364, 1000), 0.0, 0.03, 3),
		_district("little_havana", "Little Havana", _river(-20, 285) + _poly([285, 1345, -20, 1345]), 1, "#6b3f52", Vector2(24, 16), 2.2, Vector2(130, 1175)),
		_district("brickell", "Brickell", _river(285, 440) + _poly([440, 1345, 285, 1345]), 3, "#4a5a86", Vector2(18, 22), 9.0, Vector2(318, 1300), 20.0, 0.04, 3),
		_district("coral_gables", "Coral Gables", _rect(-20, 1345, 150, 2020), 10, "#3a4a48", Vector2(28, 26), 1.6, Vector2(72, 1560), 0.0, 0.12),
		_district("coconut_grove", "Coconut Grove", _rect(150, 1345, 455, 2020), 10, "#2f4a45", Vector2(26, 26), 1.3, Vector2(225, 1500), 35.0, 0.18),
		_district("north_beach", "North Beach", _rect(756, -20, 940, 420), 10, "#4a4068", Vector2(20, 28), 3.0, Vector2(868, 300)),
		_district("mid_beach", "Mid-Beach", mid_beach, 7, "#5a4a7a", Vector2(22, 34), 6.0, Vector2(868, 520), 0.0, 0.04, 3),
		_district("south_beach", "South Beach", _rect(756, 850, 940, 1232), 5, "#6c4a78", Vector2(18, 26), 3.0, Vector2(822, 960), 0.0, 0.04, 3),
		_district("watson_island", "Watson Island", _rect(428, 958, 496, 1008), 5, "#3c4a5e", Vector2(22, 22), 1.5, Vector2(462, 952), 0.0, 0.45),
		_district("venetian_islands", "Venetian Islands", _rect(427, 910, 756, 944), 6, "#55507a", Vector2(16, 14), 1.5, Vector2(600, 900), 0.0, 0.25),
		_district("palm_hibiscus", "Palm & Hibiscus", _rect(568, 988, 662, 1032), 9, "#5a5078", Vector2(16, 12), 1.2, Vector2(612, 982), 0.0, 0.3),
		_district("star_island", "Star Island", _rect(655, 1034, 726, 1068), 9, "#5a5078", Vector2(16, 12), 1.2, Vector2(694, 1028), 0.0, 0.3),
		_district("dodge_island", "Dodge Island", _rect(428, 1078, 686, 1134), 4, "#3a3a50", Vector2(34, 18), 1.2, Vector2(560, 1142), 0.0, 0.35),
		_district("sunset_islands", "Sunset Islands", _rect(726, 834, 756, 878), 7, "#5a5078", Vector2(14, 12), 1.2, Vector2(736, 826), 0.0, 0.3),
		_district("north_bay_village", "North Bay Village", _rect(555, 320, 668, 354), 10, "#4a4566", Vector2(16, 14), 3.0, Vector2(612, 312)),
		_district("fisher_island", "Fisher Island", _rect(766, 1234, 840, 1286), 10, "#5a5078", Vector2(18, 16), 2.0, Vector2(803, 1296), 0.0, 0.3),
		_district("virginia_key", "Virginia Key", _rect(456, 1362, 606, 1478), 10, "#2f4a45", Vector2(30, 24), 1.0, Vector2(522, 1428), 0.0, 0.55),
		_district("key_biscayne", "Key Biscayne", _rect(588, 1488, 694, 1880), 10, "#3f4a5c", Vector2(22, 24), 2.0, Vector2(640, 1690), 0.0, 0.25)]
	for d in city.districts:
		if d.block.x > 0.0 and d.block.x <= 18.0:
			d.street = 4.0
			d.avenue = 7.0

	city.causeways = [
		_bridge("tide_pier", "Tide Pier", [422, 1030, 452, 1030], 1),
		_bridge("macarthur", "MacArthur Causeway", [400, 965, 430, 978, 490, 986, 560, 1018, 640, 1053, 700, 1080, 764, 1112], 5),
		_bridge("venetian", "Venetian Causeway", [397, 925, 771, 930], 6),
		_bridge("julia_tuttle", "Julia Tuttle Causeway", [404, 708, 600, 711, 782, 714], 7),
		_bridge("seventy_ninth", "79th Street Causeway", [418, 331, 560, 334, 665, 340, 809, 340], 10),
		_bridge("port_blvd", "Port Boulevard", [402, 1095, 432, 1097], 4),
		_bridge("rickenbacker", "Rickenbacker Causeway", [361, 1330, 410, 1352, 464, 1395], 10),
		_bridge("bear_cut", "Bear Cut Bridge", [596, 1445, 606, 1500], 10),
		_bridge("brickell_key", "Brickell Key Bridge", [392, 1176, 405, 1176], 3),
		_bridge("star_island", "Star Island Bridge", [690, 1062, 692, 1080], 9),
		_bridge("palm_island", "Palm Island Bridge", [598, 1037, 598, 1025], 9),
		_bridge("hibiscus_island", "Hibiscus Island Bridge", [612, 1013, 622, 1006], 9)]

	city.places = [
		_place("night_window", "Night Window", "little_havana", 220, 1218, "meet"),
		_place("tide_pier", "Tide Pier", "downtown", 448, 1030, "pickup"),
		_place("palm_arcade", "Palm Arcade", "downtown", 352, 1062, "sale"),
		_place("halo_lobby", "Halo Lobby", "brickell", 360, 1250, "sale"),
		_place("violet_yard", "Violet Yard", "wynwood", 290, 790, "rival"),
		_place("lockup", "Lock-up", "wynwood", 300, 860, "garage"),
		_place("safe_house", "Safe House", "allapattah", 120, 960, "den"),
		_place("stash_flat", "Stash Flat", "overtown", 280, 1010, "den"),
		_place("marco_wharf", "Marco's Wharf", "dodge_island", 640, 1112, "pickup"),
		_place("warehouse", "Port Warehouse", "dodge_island", 480, 1103, "den"),
		_place("sunset_motors", "Sunset Motors", "little_havana", 110, 1280, "car"),
		_place("body_shop", "Body Shop", "allapattah", 60, 930, "garage"),
		_place("club_azul", "Club Azul", "south_beach", 858, 1060, "sale"),
		_place("hotel_mirage", "Hotel Mirage", "mid_beach", 872, 640, "sale"),
		_place("lantern_steps", "Lantern Steps", "venetian_islands", 552, 922, "drop"),
		_place("starling_estate", "Starling Estate", "star_island", 690, 1050, "sale")]

	city.landmarks = [
		_mark("BISCAYNE BAY", LandmarkDef.Kind.WATER, 600, 800),
		_mark("BISCAYNE BAY", LandmarkDef.Kind.WATER, 440, 1660),
		_mark("ATLANTIC OCEAN", LandmarkDef.Kind.WATER, 850, 1600),
		_mark("MIAMI RIVER", LandmarkDef.Kind.WATER, 180, 1068, 20.0, 1.2),
		_mark("GOVERNMENT CUT", LandmarkDef.Kind.WATER, 800, 1229, -8.0, 1.5),
		_mark("INDIAN CREEK", LandmarkDef.Kind.WATER, 852, 600, 88.0, 1.8),
		_mark("BEAR CUT", LandmarkDef.Kind.WATER, 612, 1478, 0.0, 1.6),
		_mark("Bayfront Park", LandmarkDef.Kind.PARK, 402, 1062, 0.0, 1.6),
		_mark("Museum Park", LandmarkDef.Kind.PARK, 391, 975, 0.0, 1.8),
		_mark("Margaret Pace Park", LandmarkDef.Kind.PARK, 392, 856, 0.0, 2.0),
		_mark("Domino Park", LandmarkDef.Kind.PARK, 233, 1233, 0.0, 2.0),
		_mark("Flamingo Park", LandmarkDef.Kind.PARK, 803, 1063, 0.0, 1.6),
		_mark("Lummus Park", LandmarkDef.Kind.PARK, 877, 1090, -87.0, 1.8),
		_mark("South Pointe Park", LandmarkDef.Kind.PARK, 840, 1202, 0.0, 1.8),
		_mark("Crandon Park", LandmarkDef.Kind.PARK, 630, 1550, 0.0, 1.2),
		_mark("Cape Florida", LandmarkDef.Kind.PARK, 630, 1826, 0.0, 1.2),
		_mark("Virginia Key Beach", LandmarkDef.Kind.PARK, 570, 1415, 0.0, 1.6),
		_mark("Peacock Park", LandmarkDef.Kind.PARK, 259, 1531, 0.0, 2.0),
		_mark("Brickell Key", LandmarkDef.Kind.PLACE, 420, 1176, 0.0, 1.8),
		_mark("Belle Isle", LandmarkDef.Kind.PLACE, 730, 929, 0.0, 1.8),
		_mark("La Gorce Island", LandmarkDef.Kind.PLACE, 760, 640, 0.0, 2.0),
		_mark("Palm Island", LandmarkDef.Kind.PLACE, 598, 1018, 0.0, 2.0),
		_mark("Hibiscus Island", LandmarkDef.Kind.PLACE, 634, 1000, 0.0, 2.0),
		_mark("Dinner Key", LandmarkDef.Kind.PLACE, 318, 1478, 0.0, 1.6)]

	var err := ResourceSaver.save(city, OUT)
	assert(err == OK, "Could not save " + OUT)
	print("Wrote %s: %d districts, %d places, %d roads" % [OUT, city.districts.size(), city.places.size(), city.roads.size()])
	quit()


## The river's centreline between two x positions, in that direction.
func _river(from_x: float, to_x: float) -> PackedVector2Array:
	var out := PackedVector2Array([Vector2(from_x, _river_y(from_x))])
	var inner: Array = RIVER.filter(func(p: Vector2) -> bool: return p.x > minf(from_x, to_x) and p.x < maxf(from_x, to_x))
	if from_x > to_x:
		inner.reverse()
	for p: Vector2 in inner:
		out.append(p)
	out.append(Vector2(to_x, _river_y(to_x)))
	return out


func _river_y(x: float) -> float:
	if x <= RIVER[0].x:
		return RIVER[0].y
	for k in range(1, RIVER.size()):
		var a: Vector2 = RIVER[k - 1]
		var b: Vector2 = RIVER[k]
		if x <= b.x:
			return lerpf(a.y, b.y, (x - a.x) / (b.x - a.x))
	return RIVER[-1].y


func _poly(xy: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in range(0, xy.size(), 2):
		out.append(Vector2(xy[k], xy[k + 1]))
	return out


func _rect(x0: float, y0: float, x1: float, y1: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)])


func _ellipse(center: Vector2, rx: float, ry: float, turn := 0.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in 20:
		var a := TAU * k / 20.0
		out.append(center + Vector2(cos(a) * rx, sin(a) * ry).rotated(turn))
	return out


func _district(id: String, title: String, outline: PackedVector2Array, unlock: int, tint: String, block: Vector2,
		height: float, label_at: Vector2, angle := 0.0, empty := 0.04, avenue_every := 4) -> DistrictDef:
	var d := DistrictDef.new()
	d.id = id
	d.title = title
	d.outline = outline
	d.unlock_level = unlock
	d.tint = Color(tint)
	d.block = block
	d.height = height
	d.label_at = label_at
	d.grid_angle = angle
	d.empty_lots = empty
	d.avenue_every = avenue_every
	return d


func _road(title: String, kind: RoadDef.Kind, shield: String, xy: Array) -> RoadDef:
	var r := RoadDef.new()
	r.title = title
	r.kind = kind
	r.shield = shield
	r.path = _poly(xy)
	return r


func _bridge(id: String, title: String, xy: Array, unlock: int) -> CausewayDef:
	var c := CausewayDef.new()
	c.id = id
	c.title = title
	c.path = _poly(xy)
	c.unlock_level = unlock
	return c


func _place(id: String, title: String, district: String, x: float, y: float, icon: String) -> PlaceDef:
	var p := PlaceDef.new()
	p.id = id
	p.title = title
	p.district = district
	p.position = Vector2(x, y)
	p.icon = icon
	return p


func _mark(title: String, kind: LandmarkDef.Kind, x: float, y: float, angle := 0.0, min_zoom := 0.0) -> LandmarkDef:
	var m := LandmarkDef.new()
	m.title = title
	m.kind = kind
	m.position = Vector2(x, y)
	m.angle = angle
	m.min_zoom = min_zoom
	return m
