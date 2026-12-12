extends SceneTree
## Writes the city's outline to build/city.json for tools/pixel_map.py.
##   godot --headless --script res://tools/export_city.gd

const OUT := "res://build/city.json"


func _initialize() -> void:
	var city: CityData = load("res://data/city/miami.tres")
	var out := {
		"size": [city.size.x, city.size.y],
		"land": city.land.map(_points),
		"ocean": _points(city.ocean),
		"waterways": range(city.waterways.size()).map(func(k: int) -> Dictionary:
			return {"path": _points(city.waterways[k]), "width": city.waterway_widths[k]}),
		"roads": city.roads.map(func(r: RoadDef) -> Dictionary:
			return {"title": r.title, "kind": "highway" if r.kind == RoadDef.Kind.HIGHWAY else "main",
				"shield": r.shield, "path": _points(r.path)}),
		"parks": city.parks.map(_points),
		"beaches": city.beaches.map(_points),
		"airfield": _points(city.airfield),
		"runways": city.runways.map(_points),
		"yards": city.yards.map(func(r: Rect2) -> Array: return [r.position.x, r.position.y, r.size.x, r.size.y]),
		"piers": city.piers.map(_points),
		"lighthouses": _points(city.lighthouses),
		"districts": city.districts.map(func(d: DistrictDef) -> Dictionary:
			return {"id": d.id, "title": d.title, "outline": _points(d.outline), "unlock": d.unlock_level}),
		"causeways": city.causeways.map(func(c: CausewayDef) -> Dictionary:
			return {"id": c.id, "title": c.title, "path": _points(c.path), "unlock": c.unlock_level}),
		"places": city.places.map(func(p: PlaceDef) -> Dictionary:
			return {"id": p.id, "district": p.district, "position": [p.position.x, p.position.y], "icon": p.icon}),
	}
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build"))
	var file := FileAccess.open(OUT, FileAccess.WRITE)
	file.store_string(JSON.stringify(out))
	file.close()
	print("Wrote ", OUT)
	quit()


func _points(points: PackedVector2Array) -> Array:
	var out := []
	for p in points:
		out.append([p.x, p.y])
	return out
