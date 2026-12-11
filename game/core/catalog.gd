class_name Catalog
extends RefCounted
## Loads every job in data/jobs. New content is a new .tres file, not new code.


static func load_jobs(folder := "res://data/jobs") -> Dictionary:
	var jobs := {}
	for file in ResourceLoader.list_directory(folder):
		if not file.ends_with(".tres"):
			continue
		var job := load(folder.path_join(file)) as Job
		assert(job != null and not jobs.has(job.id), "Bad or duplicate job: " + file)
		jobs[job.id] = job
	return jobs
