class_name Catalog
extends RefCounted
## Loads every job in data/jobs. New content is a new .tres file, not new code.


static func load_jobs(folder := "res://data/jobs") -> Dictionary:
	return load_folder(folder)


## Every .tres in a folder, keyed by its `id`: jobs, items, perks, assets.
static func load_folder(folder: String) -> Dictionary:
	var out := {}
	for file in ResourceLoader.list_directory(folder):
		if not file.ends_with(".tres"):
			continue
		var res := load(folder.path_join(file))
		assert(res != null and not out.has(res.id), "Bad or duplicate data file: " + file)
		out[res.id] = res
	return out
