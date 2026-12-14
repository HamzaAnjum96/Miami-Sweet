extends SceneTree
## Writes data/city/miami.tres: Greater Miami condensed to a portrait map.
## The city proper keeps its fewer, larger blocks; around it the suburbs, the
## industrial west, the farms of the Redland and Homestead and the Everglades
## carry on to the edges, so the land never stops at a line of water.
## Neighbourhoods, water, streets, causeways and parks keep their real names;
## every business on the map is invented.
##   godot --headless --script res://tools/miami_city.gd
## Units are map units on a 1950 x 3620 sheet. North is up.
##
## Everything below is written in the frame the city was first drawn in, where
## the old 1000 x 2000 sheet started at (0, 0); OFF moves it onto the sheet. So
## the west and north of the old sheet have negative coordinates here.
## Places stay at least 450 map units from the west and north edges: the camera
## keeps the view on land there (see MapCamera), and a place closer than that
## could not be brought into view when zoomed right out.

const OUT := "res://data/city/miami.tres"
const OFF := Vector2(950, 470)
const SIZE := Vector2(1950, 3620)
const RIVER := [Vector2(-10, 1000), Vector2(40, 1012), Vector2(90, 1035), Vector2(140, 1058), Vector2(185, 1072),
	Vector2(225, 1088), Vector2(262, 1100), Vector2(296, 1116), Vector2(330, 1128), Vector2(362, 1140),
	Vector2(390, 1150), Vector2(412, 1152)]
## The mainland's bay shore from the north edge down to Coconut Grove, then on
## down the south bay past Cutler and Black Point, round the mangroves of
## Turkey Point and west along Florida Bay to the west edge.
const BAY_SHORE := [625, -470, 620, -460, 600, -430, 575, -400, 548, -370, 520, -345,
	500, -320, 482, -280, 468, -230, 456, -170, 446, -110, 438, -50, 432, -10,
	430, 0, 428, 80, 424, 170, 420, 260, 418, 330, 414, 400, 410, 480, 407, 560, 405, 640,
	404, 705, 402, 780, 400, 850, 397, 925, 399, 960, 404, 985, 412, 998, 421, 1010, 424, 1030, 421, 1050,
	412, 1066, 403, 1078, 402, 1095, 400, 1120, 398, 1145, 397, 1158, 394, 1185, 390, 1210, 384, 1240,
	377, 1270, 370, 1300, 361, 1330, 350, 1365, 336, 1400, 320, 1440, 300, 1485, 280, 1525, 262, 1555,
	270, 1565, 266, 1580, 252, 1585, 240, 1610, 226, 1650, 210, 1700, 190, 1760, 168, 1830, 146, 1900,
	124, 1960, 110, 2000, 100, 2030, 94, 2058, 86, 2090, 80, 2120, 73, 2158, 66, 2196, 60, 2240, 56, 2282,
	50, 2326, 46, 2370, 42, 2410, 38, 2450, 36, 2486, 40, 2500, 46, 2516, 38, 2530, 32, 2560, 28, 2600,
	24, 2640, 18, 2680, 10, 2720, 2, 2760, -8, 2800, -24, 2842, -46, 2880, -74, 2912, -108, 2938, -150, 2962,
	-198, 2980, -250, 2994, -306, 3008, -362, 3022, -414, 3030, -470, 3046, -526, 3054, -590, 3062,
	-660, 3070, -742, 3082, -820, 3088, -900, 3096, -950, 3099]


func _initialize() -> void:
	var city := CityData.new()
	city.size = SIZE
	_land(city)
	_water(city)
	_roads(city)
	_parks(city)
	_districts(city)
	_causeways(city)
	_places(city)
	_landmarks(city)
	_features(city)
	var err := ResourceSaver.save(city, OUT)
	assert(err == OK, "Could not save " + OUT)
	print("Wrote %s: %d districts, %d places, %d roads" % [OUT, city.districts.size(), city.places.size(), city.roads.size()])
	quit()


func _land(city: CityData) -> void:
	var mainland := _poly([-950, -470] + BAY_SHORE)
	var beach_sea := [925, -318, 924, -250, 922, -180, 920, -100, 919, -40,
		918, 0, 914, 120, 910, 240, 906, 360, 902, 480, 898, 600, 894, 720, 890, 840, 887, 950,
		884, 1050, 879, 1130, 872, 1175, 862, 1203, 846, 1216, 826, 1219, 808, 1210]
	var beach_bay := [796, 1190, 786, 1160, 776, 1130, 764, 1112, 760, 1080, 757, 1040, 757, 1000, 760, 960,
		771, 930, 770, 900, 766, 870, 768, 830, 774, 790, 779, 750, 782, 715, 786, 670, 790, 620, 794, 560,
		798, 500, 802, 440, 806, 380, 809, 340, 812, 280, 815, 200, 818, 120, 820, 40, 821, 0,
		822, -50, 822, -120, 818, -200, 814, -260, 812, -318]
	var miami_beach := _poly(beach_sea + beach_bay)
	var sunny_isles := _poly([928, -470, 927, -440, 926, -400, 926, -342, 800, -342, 795, -400, 791, -440, 789, -470])
	var key_biscayne := _poly([604, 1505, 630, 1495, 652, 1510, 668, 1550, 680, 1610, 686, 1680, 682, 1750,
		670, 1810, 650, 1855, 628, 1872, 608, 1860, 598, 1820, 596, 1760, 600, 1700, 598, 1640, 594, 1580, 596, 1530])
	city.land = [mainland, miami_beach, sunny_isles,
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
		key_biscayne,
		_ellipse(Vector2(782, -66), 18, 11, 0.1), _ellipse(Vector2(786, -112), 15, 10, 0.1),  # Bay Harbor Islands
		_ellipse(Vector2(610, 2150), 9, 6, 0.3),  # Soldier Key
		_ellipse(Vector2(598, 2300), 8, 5, 0.4), _ellipse(Vector2(594, 2330), 10, 5, 0.4),
		_ellipse(Vector2(590, 2362), 7, 4, 0.4),  # Ragged Keys
		_ellipse(Vector2(592, 2462), 14, 9, 0.2),  # Boca Chita Key
		_ellipse(Vector2(584, 2500), 12, 8, 0.3),  # Sands Key
		_poly([586, 2526, 596, 2540, 598, 2600, 594, 2680, 588, 2760, 580, 2830, 570, 2870, 558, 2880, 552, 2860,
			556, 2800, 562, 2720, 568, 2640, 572, 2570, 576, 2534]),  # Elliott Key
		_ellipse(Vector2(556, 2920), 12, 18, 0.2),  # Old Rhodes Key
		_ellipse(Vector2(-290, 3082), 22, 9, 0.2), _ellipse(Vector2(-470, 3098), 30, 10, -0.1),
		_ellipse(Vector2(-700, 3118), 26, 8, 0.1), _ellipse(Vector2(-880, 3128), 34, 9, 0.05),
		_ellipse(Vector2(-110, 3060), 18, 8, 0.4)]  # mangrove keys in Florida Bay
	for x in [448, 500, 552, 604, 656]:  # The Venetian Islands
		city.land.append(_ellipse(Vector2(x, 924 + (x - 448) * 0.02), 20, 8))
	city.land.append(_ellipse(Vector2(730, 929), 26, 10))  # Belle Isle
	# Open sea east of the barrier islands, for the name of the water under the view.
	city.ocean = _poly([936, -700, 926, -342, 925, -318, 918, 0, 902, 480, 887, 950, 879, 1130, 862, 1203, 826, 1219,
		808, 1240, 760, 1330, 650, 1372, 606, 1440, 630, 1490, 652, 1510, 668, 1550, 680, 1610, 686, 1680, 682, 1750,
		670, 1810, 650, 1855, 640, 1990, 620, 2140, 606, 2300, 600, 2462, 598, 2540, 598, 2680, 586, 2800,
		572, 2900, 560, 3000, 540, 3200, 1300, 3200, 1300, -700])


func _water(city: CityData) -> void:
	city.waterways = [PackedVector2Array(_offset(RIVER)),
		_poly([808, 410, 835, 430, 843, 470, 847, 560, 849, 650, 847, 740, 842, 800]),  # Indian Creek
		_poly([842, 800, 805, 828, 768, 842]),  # Collins Canal
		_poly([-10, 1000, -30, 940, -40, 860, -48, 700, -64, 590, -110, 520, -220, 400, -380, 240, -560, 50,
			-800, -210, -950, -369]),  # Miami Canal, beside Okeechobee Road
		_poly([-20, 1238, -540, 1238, -950, 1238]),  # Tamiami Canal, along the Trail
		_poly([86, 2090, 40, 2084, -40, 2080, -200, 2080, -300, 2060, -306, 1700, -300, 1240]),  # Snapper Creek
		_poly([62, 2240, -100, 2236, -300, 2232, -540, 2230]),  # Cutler drain
		_poly([38, 2450, -60, 2440, -200, 2420, -360, 2380, -540, 2330]),  # Black Creek
		_poly([24, 2640, -100, 2650, -300, 2660, -540, 2664]),  # Military Canal through Homestead
		_poly([-560, -470, -560, 3054]),  # the levee canal along the edge of the Everglades
		_poly([136, 1918, 90, 1840, 40, 1720, -10, 1600]),  # Coral Gables Waterway
		_poly([436, -40, 300, -44, 100, -46, -200, -48]),  # Biscayne Canal
		_poly([430, 160, 300, 166, 200, 172, 130, 176]),  # Little River
		_poly([500, -320, 470, -380, 440, -420, 380, -460]),  # Oleta River
		_poly([-380, 2560, -540, 2560]),
		_poly([-700, -470, -700, 3070]), _poly([-900, -470, -900, 3090]),  # Everglades canals
		_poly([-950, 600, -560, 600]), _poly([-950, 1800, -560, 1800]), _poly([-950, 2400, -560, 2400])]
	city.waterway_widths = PackedFloat32Array([9, 6, 5, 5, 4, 3, 3, 3, 3, 4, 3, 3, 3, 4, 2, 3, 3, 3, 3, 3])
	# Finger canals at Cocoplum, each a lane of water between the waterfront houses.
	for k in 3:
		var y := 1958.0 + k * 18.0
		city.waterways.append(_poly([126 - k * 6, y, 70 - k * 6, y]))
		city.waterway_widths.append(3)
	city.lakes = [
		_poly([-530, 40, -450, 36, -446, 140, -528, 146]), _poly([-436, 70, -392, 66, -390, 190, -434, 188]),
		_poly([-526, 200, -470, 196, -468, 330, -524, 334]), _poly([-456, 230, -400, 232, -398, 320, -452, 318]),
		_poly([-520, 380, -430, 376, -432, 470, -518, 474]), _poly([-526, 560, -470, 556, -468, 700, -522, 706]),
		_poly([-450, 600, -400, 602, -398, 680, -448, 678]), _poly([-520, 760, -440, 756, -438, 860, -516, 864]),  # quarry lakes
		_ellipse(Vector2(-60, 890), 22, 12, 0.3),  # Blue Lagoon, by the airport
		_ellipse(Vector2(-250, 690), 16, 10), _ellipse(Vector2(-290, 760), 12, 8, 0.5),  # Doral's golf lakes
		_ellipse(Vector2(-460, 1480), 30, 16, 0.2), _ellipse(Vector2(-380, 1690), 24, 14, -0.3),
		_ellipse(Vector2(-470, 1880), 34, 18, 0.1), _ellipse(Vector2(-300, 1500), 18, 12),
		_ellipse(Vector2(-170, 1580), 16, 10, 0.6), _ellipse(Vector2(-420, 1960), 20, 12, -0.4),
		_ellipse(Vector2(-110, 1990), 14, 9), _ellipse(Vector2(-190, 1860), 20, 10, 0.3),  # Kendall's lakes
		_ellipse(Vector2(-150, 2410), 18, 10, 0.2), _ellipse(Vector2(-60, 2500), 14, 9),  # Cutler Bay
		_ellipse(Vector2(-300, -380), 24, 14), _ellipse(Vector2(-220, -440), 18, 12, 0.4),
		_ellipse(Vector2(-360, -430), 16, 10)]  # Miami Lakes
	# Mangroves along the south bay and Florida Bay, where the land runs out.
	city.mangroves = [
		_poly([46, 2370, 42, 2410, 38, 2450, 36, 2486, 18, 2490, 20, 2440, 26, 2390]),
		_poly([32, 2560, 28, 2600, 24, 2640, 18, 2680, 10, 2720, 2, 2760, -8, 2800, -24, 2842, -46, 2880, -74, 2912,
			-108, 2938, -150, 2962, -198, 2980, -250, 2994, -306, 3008, -362, 3022, -414, 3030, -470, 3046,
			-526, 3054, -590, 3062, -660, 3070, -742, 3082, -820, 3088, -900, 3096,
			-950, 3099, -950, 3040, -940, 3036, -840, 3024, -720, 3016, -600, 3002, -480, 2990,
			-380, 2972, -280, 2950, -200, 2930, -130, 2904, -80, 2870, -50, 2830, -30, 2780, -16, 2730, -6, 2680,
			2, 2630, 10, 2580, 14, 2556])]
	for key in [Vector2(-290, 3082), Vector2(-470, 3098), Vector2(-700, 3118), Vector2(-880, 3128), Vector2(-110, 3060)]:
		city.mangroves.append(_ellipse(key, 20, 7))
	city.mangroves.append(_poly([552, 2860, 556, 2800, 562, 2720, 566, 2650, 572, 2700, 570, 2800, 562, 2870]))


func _roads(city: CityData) -> void:
	city.roads = [
		_road("I-95", RoadDef.Kind.HIGHWAY, [258, -470, 258, -300, 258, 300, 256, 600, 255, 850, 255, 960, 262, 1100, 275, 1250]),
		_road("US 1", RoadDef.Kind.HIGHWAY, [275, 1250, 250, 1400, 205, 1560, 150, 1660, 80, 1760, 20, 1860, -30, 1960,
			-70, 2060, -110, 2200, -140, 2340, -170, 2480, -200, 2620, -225, 2760, -235, 2860, -233, 2930]),
		_road("I-395", RoadDef.Kind.HIGHWAY, [255, 948, 320, 955, 380, 962, 400, 965]),
		_road("SR 836", RoadDef.Kind.HIGHWAY, [-255, 900, -120, 902, -10, 905, 120, 915, 255, 948]),
		_road("I-195", RoadDef.Kind.HIGHWAY, [256, 705, 330, 707, 404, 708]),
		_road("SR 112", RoadDef.Kind.HIGHWAY, [-10, 568, 150, 566, 256, 562]),
		_road("Palmetto", RoadDef.Kind.HIGHWAY, [-8, -470, -8, 560, -10, 905, -12, 1222, -14, 1500, 10, 1650, 60, 1740]),
		_road("Turnpike", RoadDef.Kind.HIGHWAY, [-250, -470, -255, 0, -250, 560, -255, 900, -260, 1240, -265, 1600,
			-250, 1900, -215, 2200, -195, 2480, -205, 2700, -238, 2860]),
		_road("Biscayne Blvd", RoadDef.Kind.MAIN, [455, -470, 430, -400, 410, -200, 398, -60, 395, 0, 392, 300, 388, 600,
			385, 700, 382, 900, 384, 960, 392, 990, 394, 1060, 391, 1140]),
		_road("Brickell Ave", RoadDef.Kind.MAIN, [388, 1158, 381, 1215, 366, 1280, 352, 1330]),
		_road("S Bayshore Dr", RoadDef.Kind.MAIN, [352, 1336, 324, 1412, 290, 1488, 256, 1546]),
		_road("Old Cutler Rd", RoadDef.Kind.MAIN, [256, 1546, 230, 1600, 200, 1680, 172, 1770, 146, 1846, 120, 1918,
			96, 1990, 76, 2060, 64, 2130, 54, 2200, 42, 2280, 32, 2350, 22, 2420, 8, 2470]),
		_road("Calle Ocho", RoadDef.Kind.MAIN, [-950, 1222, -540, 1222, -20, 1222, 150, 1222, 300, 1222, 334, 1219]),
		_road("Flagler St", RoadDef.Kind.MAIN, [-540, 1110, -20, 1110, 150, 1110, 262, 1106]),
		_road("Flagler St", RoadDef.Kind.MAIN, [300, 1108, 396, 1110]),
		_road("NE 79th St", RoadDef.Kind.MAIN, [-380, 338, 0, 335, 418, 331]),
		_road("Coral Way", RoadDef.Kind.MAIN, [-540, 1300, 0, 1300, 150, 1300, 300, 1298]),
		_road("Bird Rd", RoadDef.Kind.MAIN, [-540, 1420, 0, 1420, 120, 1420]),
		_road("Sunset Dr", RoadDef.Kind.MAIN, [-540, 1630, -20, 1630, 120, 1630]),
		_road("Kendall Dr", RoadDef.Kind.MAIN, [-540, 1750, -20, 1750, 80, 1750]),
		_road("SW 136th St", RoadDef.Kind.MAIN, [-540, 1990, -260, 1990, -40, 1990]),
		_road("Eureka Dr", RoadDef.Kind.MAIN, [-540, 2280, -260, 2280, -126, 2280]),
		_road("Campbell Dr", RoadDef.Kind.MAIN, [-520, 2780, -300, 2780, -60, 2780, 16, 2780]),
		_road("Okeechobee Rd", RoadDef.Kind.MAIN, [-45, 905, -60, 700, -77, 600, -121, 530, -231, 410, -391, 250, -571, 60,
			-811, -200, -950, -350]),
		_road("Le Jeune Rd", RoadDef.Kind.MAIN, [100, -470, 100, 0, 100, 575]),
		_road("NW 103rd St", RoadDef.Kind.MAIN, [-380, 150, 100, 150]),
		_road("NW 87th Ave", RoadDef.Kind.MAIN, [-130, 575, -130, 1222, -130, 2000]),
		_road("SW 107th Ave", RoadDef.Kind.MAIN, [-200, 0, -200, 560, -200, 900, -200, 1750, -200, 2060]),
		_road("SW 137th Ave", RoadDef.Kind.MAIN, [-330, 560, -330, 1222, -330, 2280, -330, 2560]),
		_road("Red Rd", RoadDef.Kind.MAIN, [80, 1222, 80, 1420, 80, 1630]),
		_road("NW 135th St", RoadDef.Kind.MAIN, [-540, -250, 0, -250, 420, -250]),
		_road("NE 163rd St", RoadDef.Kind.MAIN, [-540, -440, 0, -440, 300, -440, 600, -440]),
		_road("NW 27th Ave", RoadDef.Kind.MAIN, [150, -470, 150, 0]),
		_road("Collins Ave", RoadDef.Kind.MAIN, [868, -470, 868, -345, 867, -318, 866, -200, 866, 0, 862, 300, 866, 440,
			870, 600, 872, 800, 866, 980, 858, 1100, 852, 1190]),
		_road("Ocean Dr", RoadDef.Kind.MAIN, [872, 1020, 868, 1100, 857, 1172]),
		_road("Alton Rd", RoadDef.Kind.MAIN, [780, 1110, 776, 1000, 780, 900, 788, 800, 796, 700, 804, 600]),
		_road("5th St", RoadDef.Kind.MAIN, [764, 1112, 866, 1112]),
		_road("41st St", RoadDef.Kind.MAIN, [782, 713, 880, 713]),
		_road("Lincoln Rd", RoadDef.Kind.MAIN, [764, 1012, 870, 1012]),
		_road("Crandon Blvd", RoadDef.Kind.MAIN, [606, 1505, 630, 1600, 640, 1700, 636, 1800]),
		_road("", RoadDef.Kind.MAIN, [464, 1395, 530, 1420, 596, 1445]),
		_road("Krome Ave", RoadDef.Kind.LOCAL, [-520, 72, -520, 1222, -520, 2700, -470, 2790, -380, 2850, -238, 2880]),
		_road("Levee", RoadDef.Kind.LOCAL, [-575, -470, -575, 3040]),
		_road("Hainlin Mill Dr", RoadDef.Kind.LOCAL, [-540, 2470, -250, 2470, 0, 2470]),
		_road("SW 248th St", RoadDef.Kind.LOCAL, [-520, 2620, -250, 2620, 20, 2620]),
		_road("Card Sound Rd", RoadDef.Kind.LOCAL, [-238, 2880, -150, 2920, -60, 2960]),
		_road("Black Point Rd", RoadDef.Kind.LOCAL, [-126, 2520, 30, 2520]),
		_road("Biscayne Park Rd", RoadDef.Kind.LOCAL, [-60, 2700, 10, 2700])]


func _parks(city: CityData) -> void:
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
		_poly([250, 1520, 272, 1522, 266, 1540, 250, 1540]),  # Peacock Park
		_poly([470, -330, 516, -342, 540, -362, 520, -300, 480, -290]),  # Oleta River
		_poly([830, -312, 900, -312, 900, -250, 830, -250]),  # Haulover Park
		_poly([62, 2094, 96, 2090, 90, 2130, 66, 2132]),  # Matheson Hammock
		_poly([52, 2214, 72, 2210, 66, 2246, 50, 2248]),  # Deering Estate
		_poly([-6, 2504, 36, 2500, 40, 2540, -4, 2542]),  # Black Point
		_poly([-2, 2686, 18, 2684, 14, 2720, -4, 2722]),  # Homestead Bayfront
		_poly([-120, 1384, -80, 1384, -80, 1412, -120, 1412]),  # Tropical Park
		_poly([-320, 640, -230, 640, -230, 790, -320, 790]),  # golf courses, Doral
		_poly([-170, 40, -110, 40, -110, 100, -170, 100]),  # Amelia Earhart Park
		_poly([-300, 2140, -200, 2140, -200, 2200, -300, 2200]),  # Larry and Penny Thompson Park
		_poly([140, 1880, 158, 1876, 152, 1896, 138, 1900])]  # a pocket park by the waterway
	city.beaches = [
		_poly([925, -318, 924, -250, 922, -180, 920, -100, 919, -40, 918, 0, 914, 120, 910, 240, 906, 360, 902, 480,
			898, 600, 894, 720, 890, 840, 887, 950, 884, 1050, 879, 1130, 872, 1175, 863, 1172, 870, 1128, 875, 1050,
			878, 950, 881, 840, 885, 720, 889, 600, 893, 480, 897, 360, 901, 240, 905, 120, 909, 0, 910, -40,
			911, -100, 913, -180, 915, -250, 916, -318]),
		_poly([928, -470, 927, -440, 926, -400, 926, -342, 917, -342, 917, -400, 918, -440, 919, -470]),
		_poly([652, 1510, 668, 1550, 680, 1610, 686, 1680, 682, 1750, 670, 1810, 650, 1855, 643, 1851, 663, 1806,
			675, 1750, 679, 1680, 673, 1612, 661, 1553, 646, 1514]),
		_poly([590, 1400, 600, 1430, 580, 1460, 574, 1456, 594, 1430, 585, 1404])]
	city.airfield = _poly([8, 575, 146, 575, 146, 842, 8, 842])
	city.runways = [_poly([20, 612, 134, 604]), _poly([20, 700, 134, 692]), _poly([24, 800, 134, 796])]
	city.yards = [Rect2(445 + OFF.x, 1092 + OFF.y, 190, 22)]
	city.piers = [_poly([312, 1462, 338, 1456]), _poly([306, 1474, 334, 1468]), _poly([300, 1486, 328, 1480]),
		_poly([781, 1148, 758, 1150]), _poly([786, 1163, 763, 1166]), _poly([791, 1178, 768, 1182]),
		_poly([84, 2104, 104, 2102]), _poly([82, 2114, 102, 2114]),  # Matheson Hammock marina
		_poly([40, 2516, 60, 2514]), _poly([38, 2528, 58, 2528]), _poly([36, 2540, 56, 2542]),  # Black Point marina
		_poly([18, 2700, 36, 2698]), _poly([16, 2712, 34, 2712]),  # Homestead Bayfront
		_poly([826, -296, 806, -296]), _poly([826, -280, 806, -280])]  # Haulover marina
	city.lighthouses = _offset([Vector2(630, 1862), Vector2(592, 2462)])


func _districts(city: CityData) -> void:
	var allapattah := _poly([-20, 850, 150, 850, 150, 700, 255, 700]) + _river(255, -20)
	var mid_beach := _poly([756, 420, 940, 420, 940, 850, 756, 850, 756, 680, 740, 680, 740, 600, 756, 600])
	city.districts = [
		_district("little_haiti", "Little Haiti", _rect(120, 0, 255, 560), 10, "#3f3452", Vector2(26, 24), 1.6, Vector2(188, 290), 0.0, 0.06),
		_district("upper_east_side", "Upper East Side", _rect(255, 0, 440, 560), 10, "#3e3a5e", Vector2(24, 24), 2.0, Vector2(338, 240), 0.0, 0.08),
		_district("design_district", "Design District", _rect(150, 560, 440, 700), 10, "#5a4470", Vector2(22, 22), 3.0, Vector2(300, 618)),
		_district("airport", "Miami International", _rect(-20, 560, 150, 850), 10, "#2b2740", Vector2.ZERO, 0.0, Vector2(77, 862)),
		_district("allapattah", "Allapattah", allapattah, 7, "#433856", Vector2(26, 22), 2.0, Vector2(118, 975)),
		_district("wynwood", "Wynwood", _rect(255, 700, 330, 900), 2, "#6a3d5e", Vector2(26, 20), 2.2, Vector2(292, 735)),
		_district("edgewater", "Edgewater", _rect(330, 700, 426, 955), 2, "#55457c", Vector2(20, 20), 6.0, Vector2(366, 790)),
		_district("overtown", "Overtown", _poly([255, 900, 330, 900]) + _river(330, 255), 4, "#4a3a62", Vector2(22, 22), 3.0, Vector2(292, 960)),
		_district("downtown", "Downtown", _poly([330, 955, 426, 955]) + _river(426, 330), 1, "#5b4680", Vector2(18, 18), 8.0, Vector2(364, 1000), 0.0, 0.03, 3),
		_district("little_havana", "Little Havana", _river(-20, 285) + _poly([285, 1345, -20, 1345]), 1, "#6b3f52", Vector2(24, 16), 2.2, Vector2(130, 1175)),
		_district("brickell", "Brickell", _river(285, 440) + _poly([440, 1345, 285, 1345]), 3, "#4a5a86", Vector2(18, 22), 9.0, Vector2(318, 1300), 20.0, 0.04, 3),
		_district("coral_gables", "Coral Gables", _rect(-20, 1345, 150, 2020), 10, "#3a4a48", Vector2(28, 26), 1.6, Vector2(62, 1560), 0.0, 0.12),
		_district("coconut_grove", "Coconut Grove", _rect(150, 1345, 455, 2020), 10, "#2f4a45", Vector2(26, 26), 1.3, Vector2(225, 1500), 35.0, 0.18),
		_district("north_beach", "North Beach", _rect(756, 0, 940, 420), 10, "#4a4068", Vector2(20, 28), 3.0, Vector2(868, 300)),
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
		_district("key_biscayne", "Key Biscayne", _rect(588, 1488, 694, 1880), 10, "#3f4a5c", Vector2(22, 24), 2.0, Vector2(640, 1690), 0.0, 0.25),
		# Greater Miami, open from the start: no part of the city waits for a level.
		_district("hialeah", "Hialeah", _rect(-380, 0, 120, 560), 1, "#4a3a55", Vector2(26, 22), 1.6, Vector2(-130, 270), 0.0, 0.06),
		_district("doral", "Doral", _rect(-380, 560, -20, 900), 1, "#3a3a4e", Vector2(40, 30), 1.4, Vector2(-170, 600), 0.0, 0.1),
		_district("westchester", "Westchester", _rect(-540, 900, -20, 1345), 1, "#43394f", Vector2(28, 24), 1.4, Vector2(-280, 1170), 0.0, 0.08),
		_district("kendall", "Kendall", _rect(-540, 1345, -20, 2020), 1, "#3a4448", Vector2(30, 28), 1.3, Vector2(-290, 1700), 0.0, 0.1),
		_district("pinecrest", "Pinecrest", _rect(-250, 2020, 200, 2300), 1, "#304a40", Vector2(36, 32), 1.2, Vector2(-100, 2150), 0.0, 0.2),
		_district("cutler_bay", "Cutler Bay", _rect(-250, 2300, 200, 2560), 1, "#3a4448", Vector2(30, 28), 1.2, Vector2(-120, 2440), 0.0, 0.12),
		_district("redland", "Redland", _poly([-540, 2020, -250, 2020, -250, 2560, 200, 2560, 200, 2990, -60, 2990, -60, 2700,
			-420, 2700, -420, 2990, -540, 2990]), 1, "#3d4a32", Vector2.ZERO, 0.6, Vector2(-400, 2340), 0.0, 0.5),
		_district("homestead", "Homestead", _rect(-420, 2700, -60, 2990), 1, "#4a3f3a", Vector2(24, 22), 1.4, Vector2(-240, 2740), 0.0, 0.08),
		_district("everglades", "Everglades", _poly([-950, -470, -540, -470, -540, 2990, 200, 2990, 200, 3200, -950, 3200]),
			1, "#3a4a3a", Vector2.ZERO, 0.0, Vector2(-760, 1500), 0.0, 1.0),
		_district("medley", "Medley", _rect(-540, 0, -380, 900), 1, "#3a3a46", Vector2(40, 30), 1.2, Vector2(-460, 460), 0.0, 0.2),
		_district("north_miami", "North Miami", _rect(-540, -470, 520, 0), 1, "#3f3a52", Vector2(26, 24), 1.4, Vector2(0, -300), 0.0, 0.08),
		_district("aventura", "Aventura", _rect(520, -470, 690, -300), 1, "#4a4a6a", Vector2(20, 20), 5.0, Vector2(590, -420), 0.0, 0.06),
		_district("bal_harbour", "Bal Harbour", _rect(756, -330, 940, 0), 1, "#5a4a7a", Vector2(22, 30), 5.0, Vector2(868, -160), 0.0, 0.05),
		_district("sunny_isles", "Sunny Isles", _rect(756, -470, 940, -340), 1, "#4a5a86", Vector2(20, 24), 8.0, Vector2(868, -420), 0.0, 0.05),
		_district("elliott_key", "Elliott Key", _rect(540, 2120, 640, 2960), 1, "#2f4a45", Vector2.ZERO, 0.0, Vector2(600, 2700), 0.0, 0.8),
		_district("stiltsville", "Stiltsville", _rect(600, 1960, 680, 2030), 1, "#2f4a45", Vector2.ZERO, 0.0, Vector2(640, 1974), 0.0, 1.0)]
	for d in city.districts:
		if d.block.x > 0.0 and d.block.x <= 18.0:
			d.street = 4.0
			d.avenue = 7.0


func _causeways(city: CityData) -> void:
	city.causeways = [
		_bridge("tide_pier", "Tide Pier", [422, 1030, 452, 1030], 1),
		_bridge("macarthur", "MacArthur Causeway", [400, 965, 430, 978, 490, 986, 560, 1018, 640, 1053, 700, 1080, 764, 1112], 5, true),
		_bridge("venetian", "Venetian Causeway", [397, 925, 771, 930], 6),
		_bridge("julia_tuttle", "Julia Tuttle Causeway", [404, 708, 600, 711, 782, 714], 7),
		_bridge("seventy_ninth", "79th Street Causeway", [418, 331, 560, 334, 665, 340, 809, 340], 10),
		_bridge("port_blvd", "Port Boulevard", [402, 1095, 432, 1097], 4),
		_bridge("rickenbacker", "Rickenbacker Causeway", [361, 1330, 410, 1352, 464, 1395], 10),
		_bridge("bear_cut", "Bear Cut Bridge", [596, 1445, 606, 1500], 10),
		_bridge("brickell_key", "Brickell Key Bridge", [392, 1176, 405, 1176], 3),
		_bridge("star_island", "Star Island Bridge", [690, 1062, 692, 1080], 9),
		_bridge("palm_island", "Palm Island Bridge", [598, 1037, 598, 1025], 9),
		_bridge("hibiscus_island", "Hibiscus Island Bridge", [612, 1013, 622, 1006], 9),
		_bridge("broad", "Broad Causeway", [440, -96, 600, -97, 770, -98, 822, -100], 1),
		_bridge("sunny_isles", "Sunny Isles Causeway", [600, -440, 700, -440, 793, -440], 1)]


func _places(city: CityData) -> void:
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
		_place("starling_estate", "Starling Estate", "star_island", 690, 1050, "sale"),
		# Placeholders: a building and a stable ID each, waiting for content (data/city/LOCATIONS.md).
		_place("dairy_farm", "Moo Meadow Dairy", "redland", -430, 2300, "pickup"),
		_place("egg_farm", "Edna's Egg Barn", "redland", -330, 2520, "pickup"),
		_place("produce_stand", "Flora's Field Stand", "redland", -500, 2420, "pickup"),
		_place("flour_mill", "Fred's Flour & Grain", "hialeah", 60, 480, "pickup"),
		_place("nut_merchant", "Kernell Nut Co.", "doral", -280, 600, "pickup"),
		_place("spice_merchant", "Vale Cocoa & Spice", "little_havana", 160, 1250, "pickup"),
		_place("cold_storage", "Chill Cold Storage", "doral", -120, 830, "pickup"),
		_place("water_plant", "Fizz Spring Water", "hialeah", -260, 470, "sale"),
		_place("cocoplum_mansion", "Casa Cane", "coral_gables", 100, 1972, "pickup"),
		_place("inventor_workshop", "Bonbon Inventions", "design_district", 205, 640, "sale"),
		_place("office_block", "Boring & Associates", "downtown", 345, 1010, "meet"),
		_place("city_office", "Permits & Licensing", "downtown", 338, 1092, "meet"),
		_place("used_car_lot", "Sid's Select Motors", "hialeah", -192, 486, "car"),
		_place("truck_yard", "Doral Truck Yard", "doral", -330, 850, "car"),
		_place("boat_dealer", "Dockside Boats", "coconut_grove", 292, 1462, "car"),
		_place("bait_shop", "Knotts Bait & Tackle", "cutler_bay", 16, 2530, "meet"),
		_place("stack_calle_ocho", "Stack Shack", "little_havana", 40, 1205, "sale"),
		_place("stack_hialeah", "Stack Shack", "hialeah", -60, 165, "sale"),
		_place("stack_kendall", "Stack Shack", "kendall", -260, 1735, "sale"),
		_place("stack_homestead", "Stack Shack", "homestead", -300, 2765, "sale"),
		_place("scout_hq", "Biscuit Scouts Hall", "coral_gables", 40, 1500, "sale"),
		_place("scout_little_haiti", "Scout Hut", "little_haiti", 190, 420, "sale"),
		_place("scout_kendall", "Scout Hut", "kendall", -380, 1560, "sale"),
		_place("scout_cutler_bay", "Scout Hut", "cutler_bay", -120, 2400, "sale"),
		_place("scout_homestead", "Scout Hut", "homestead", -160, 2860, "sale"),
		_place("deco_hotel", "Hotel Lumiere", "south_beach", 866, 1130, "sale"),
		_place("harbour_hotel", "Harbour Grand", "downtown", 375, 1035, "sale"),
		_place("boutique_hotel", "Hotel Velvet", "north_beach", 878, 330, "sale"),
		_place("beach_cafe", "Scoop Beach Cafe", "south_beach", 876, 980, "sale"),
		_place("beach_kiosk", "Shores Kiosk", "key_biscayne", 662, 1600, "sale"),
		_place("chip_shop", "Chip's Takeaway", "allapattah", 190, 780, "sale"),
		_place("design_showroom", "Crumb Bakery Equipment", "design_district", 340, 600, "sale"),
		_place("tea_room", "Scone & Co. Tea Room", "coral_gables", 70, 1362, "sale"),
		_place("event_planner", "Gala Events", "brickell", 312, 1300, "sale"),
		_place("cinema", "Reels Cinema 8", "kendall", -180, 1772, "sale"),
		_place("juice_bar", "Citrus Juice Bar", "wynwood", 312, 735, "sale"),
		_place("catering_wholesale", "Glaze Catering Supply", "doral", -190, 680, "sale"),
		_place("grocery_depot", "Tin Grocery Depot", "hialeah", -170, 300, "pickup"),
		_place("brunch_diner", "Captain Brunch", "coconut_grove", 232, 1498, "sale"),
		_place("bookshop", "Turner Books", "coconut_grove", 214, 1550, "meet"),
		_place("wynwood_loft", "Wynwood Loft", "wynwood", 275, 830, "den"),
		_place("hialeah_unit", "Hialeah Unit", "hialeah", -20, 262, "den"),
		_place("kendall_unit", "Kendall Garage", "kendall", -80, 1900, "garage"),
		_place("farm_barn", "Redland Barn", "redland", -380, 2620, "den"),
		_place("doral_warehouse", "Doral Warehouse", "doral", -60, 640, "den"),
		_place("brickell_club", "Club Orbit", "brickell", 330, 1186, "sale"),
		_place("stiltsville", "Stiltsville", "stiltsville", 640, 1995, "drop"),
		_place("elliott_key", "Elliott Key Dock", "elliott_key", 562, 2650, "pickup")]


func _landmarks(city: CityData) -> void:
	city.landmarks = [
		_mark("BISCAYNE BAY", LandmarkDef.Kind.WATER, 600, 800),
		_mark("BISCAYNE BAY", LandmarkDef.Kind.WATER, 320, 2240),
		_mark("ATLANTIC OCEAN", LandmarkDef.Kind.WATER, 850, 1600),
		_mark("FLORIDA BAY", LandmarkDef.Kind.WATER, -640, 3130),
		_mark("MIAMI RIVER", LandmarkDef.Kind.WATER, 180, 1068, 20.0, 1.2),
		_mark("GOVERNMENT CUT", LandmarkDef.Kind.WATER, 800, 1229, -8.0, 1.5),
		_mark("INDIAN CREEK", LandmarkDef.Kind.WATER, 852, 600, 88.0, 1.8),
		_mark("BEAR CUT", LandmarkDef.Kind.WATER, 612, 1478, 0.0, 1.6),
		_mark("HAULOVER INLET", LandmarkDef.Kind.WATER, 880, -330, 0.0, 1.6),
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
		_mark("Oleta River", LandmarkDef.Kind.PARK, 500, -316, 0.0, 1.2),
		_mark("Haulover Park", LandmarkDef.Kind.PARK, 866, -282, 0.0, 1.6),
		_mark("Matheson Hammock", LandmarkDef.Kind.PARK, 78, 2112, 0.0, 1.6),
		_mark("Deering Estate", LandmarkDef.Kind.PARK, 60, 2230, 0.0, 1.6),
		_mark("Black Point", LandmarkDef.Kind.PARK, 16, 2522, 0.0, 1.6),
		_mark("Tropical Park", LandmarkDef.Kind.PARK, -100, 1398, 0.0, 1.6),
		_mark("Amelia Earhart Park", LandmarkDef.Kind.PARK, -140, 70, 0.0, 1.6),
		_mark("Brickell Key", LandmarkDef.Kind.PLACE, 420, 1176, 0.0, 1.8),
		_mark("Belle Isle", LandmarkDef.Kind.PLACE, 730, 929, 0.0, 1.8),
		_mark("La Gorce Island", LandmarkDef.Kind.PLACE, 760, 640, 0.0, 2.0),
		_mark("Palm Island", LandmarkDef.Kind.PLACE, 598, 1018, 0.0, 2.0),
		_mark("Hibiscus Island", LandmarkDef.Kind.PLACE, 634, 1000, 0.0, 2.0),
		_mark("Dinner Key", LandmarkDef.Kind.PLACE, 318, 1478, 0.0, 1.6),
		_mark("Bay Harbor Islands", LandmarkDef.Kind.PLACE, 784, -90, 0.0, 1.6),
		_mark("Boca Chita Key", LandmarkDef.Kind.PLACE, 592, 2446, 0.0, 1.6),
		_mark("Cocoplum", LandmarkDef.Kind.PLACE, 98, 1950, 0.0, 1.6)]


## The big one-offs, where the real ones stand.
func _features(city: CityData) -> void:
	city.features = [
		_feature("ballpark", 225, 1160), _feature("arena", 404, 1012), _feature("freedom_tower", 368, 978),
		_feature("racetrack", 40, 300), _feature("speedway", -110, 2590), _feature("mall", 80, 1690),
		_feature("campus", -228, 1270), _feature("campus", 130, 1545), _feature("hospital", -100, 1720),
		_feature("football", 40, -330), _feature("biltmore", 55, 1590),
		_feature("water_tower", -250, 2842, "HOMESTEAD"), _feature("water_tower", -150, 118, "HIALEAH"),
		_feature("radio", -800, 300), _feature("radio", -880, 1600), _feature("radio", -700, 2600)]
	# Metrorail: from Dadeland up the South Dixie Highway to Brickell and Downtown, then north
	# past Overtown and Allapattah, round the airport's east side and on to Hialeah.
	var rail := _poly([70, 1772, 140, 1666, 196, 1560, 240, 1404, 262, 1282, 300, 1232, 330, 1150, 322, 1060, 296, 1000,
		232, 952, 178, 902, 158, 852, 158, 700, 150, 600, 112, 560, 60, 480, 0, 404, -60, 330])
	city.features.append({"kind": "rail", "path": rail, "stations": PackedFloat32Array([0.0, 0.12, 0.22, 0.31, 0.38, 0.45, 0.52, 0.6, 0.68, 0.78, 0.89, 1.0])})


func _feature(kind: String, x: float, y: float, name := "") -> Dictionary:
	var f := {"kind": kind, "at": Vector2(x, y) + OFF}
	if not name.is_empty():
		f.name = name
	return f


## The river's centreline between two x positions, in that direction.
func _river(from_x: float, to_x: float) -> PackedVector2Array:
	var out := PackedVector2Array([Vector2(from_x, _river_y(from_x)) + OFF])
	var inner: Array = RIVER.filter(func(p: Vector2) -> bool: return p.x > minf(from_x, to_x) and p.x < maxf(from_x, to_x))
	if from_x > to_x:
		inner.reverse()
	for p: Vector2 in inner:
		out.append(p + OFF)
	out.append(Vector2(to_x, _river_y(to_x)) + OFF)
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


func _offset(points: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p: Vector2 in points:
		out.append(p + OFF)
	return out


func _poly(xy: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in range(0, xy.size(), 2):
		out.append(Vector2(xy[k], xy[k + 1]) + OFF)
	return out


func _rect(x0: float, y0: float, x1: float, y1: float) -> PackedVector2Array:
	return _poly([x0, y0, x1, y0, x1, y1, x0, y1])


func _ellipse(center: Vector2, rx: float, ry: float, turn := 0.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in 20:
		var a := TAU * k / 20.0
		out.append(center + OFF + Vector2(cos(a) * rx, sin(a) * ry).rotated(turn))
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
	d.label_at = label_at + OFF
	d.grid_angle = angle
	d.empty_lots = empty
	d.avenue_every = avenue_every
	return d


## Roads carry an internal name for the map tools (which boulevards get palms);
## the map shows no road names or route numbers.
func _road(title: String, kind: RoadDef.Kind, xy: Array) -> RoadDef:
	var r := RoadDef.new()
	r.title = title
	r.kind = kind
	r.path = _poly(xy)
	return r


## MacArthur is the one causeway the city keeps to cars (no walking over to the beach).
func _bridge(id: String, title: String, xy: Array, unlock: int, car := false) -> CausewayDef:
	var c := CausewayDef.new()
	c.id = id
	c.title = title
	c.path = _poly(xy)
	c.unlock_level = unlock
	c.requires_car = car
	return c


func _place(id: String, title: String, district: String, x: float, y: float, icon: String) -> PlaceDef:
	var p := PlaceDef.new()
	p.id = id
	p.title = title
	p.district = district
	p.position = Vector2(x, y) + OFF
	p.icon = icon
	return p


func _mark(title: String, kind: LandmarkDef.Kind, x: float, y: float, angle := 0.0, min_zoom := 0.0) -> LandmarkDef:
	var m := LandmarkDef.new()
	m.title = title
	m.kind = kind
	m.position = Vector2(x, y) + OFF
	m.angle = angle
	m.min_zoom = min_zoom
	return m
