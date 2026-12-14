extends SceneTree
## Writes the city's outline to build/city.json for the map bakers.
##   godot --headless --script res://tools/export_city.gd
## Pass an absolute output path after -- to export outside the project.

const OUT := "res://build/city.json"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var output := OUT if args.is_empty() else args[0]
	var city: CityData = load("res://data/city/miami.tres")
	var out := {
		"size": [city.size.x, city.size.y],
		"land": city.land.map(_points),
		"ocean": _points(city.ocean),
		"waterways": range(city.waterways.size()).map(func(k: int) -> Dictionary:
			return {"path": _points(city.waterways[k]), "width": city.waterway_widths[k]}),
		"lakes": city.lakes.map(_points),
		"mangroves": city.mangroves.map(_points),
		"roads": city.roads.map(func(r: RoadDef) -> Dictionary:
			return {"title": r.title, "kind": ["highway", "main", "local"][r.kind], "path": _points(r.path)}),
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
			return {"id": c.id, "title": c.title, "path": _points(c.path), "unlock": c.unlock_level, "requires_car": c.requires_car}),
		"features": city.features.map(_feature),
		"places": city.places.map(func(p: PlaceDef) -> Dictionary:
			return {"id": p.id, "title": p.title, "district": p.district, "position": [p.position.x, p.position.y], "icon": p.icon}),
	}
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output.get_base_dir()))
	var file := FileAccess.open(output, FileAccess.WRITE)
	if file == null:
		printerr("Could not write ", output, ": ", error_string(FileAccess.get_open_error()))
		quit(1)
		return
	file.store_string(JSON.stringify(out))
	file.close()
	print("Wrote ", output)
	quit()


func _points(points: PackedVector2Array) -> Array:
	var out := []
	for p in points:
		out.append([p.x, p.y])
	return out


func _feature(f: Dictionary) -> Dictionary:
	var out := {"kind": f.kind}
	if f.has("at"):
		out.at = [f.at.x, f.at.y]
	if f.has("name"):
		out.name = f.name
	if f.has("path"):
		out.path = _points(f.path)
		out.stations = Array(f.get("stations", PackedFloat32Array()))
	return out
