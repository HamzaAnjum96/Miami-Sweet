extends RefCounted

const Jobs = preload("res://game/jobs.gd")
const VERSION := 1
var data: Dictionary
var directory: String
var error := ""
var locked := false
var slot := -1

func _init(where: String = "user://") -> void:
	directory = where
	data = {"version":VERSION, "revision":0, "tutorial":0, "cash":0, "baggies":0, "bricks":0,
		"jobs_done":0, "active":{}, "receipt":""}
	var found := false
	var best_revision := -1
	for index in 2:
		var path := _path(index)
		if not FileAccess.file_exists(path):
			continue
		found = true
		var candidate := _read(path)
		if not candidate.is_empty() and int(candidate.revision) > best_revision:
			data = candidate
			slot = index
			best_revision = int(data.revision)
	if found and slot < 0:
		locked = true
		error = "Your save could not be opened. Your existing files have been preserved."

func _path(index: int) -> String:
	return directory.path_join("street-%d.save" % index)

func _read(path: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		return {}
	var envelope = json.data
	if not envelope is Dictionary or not envelope.get("payload") is String:
		return {}
	var payload: String = envelope.payload
	if payload.sha256_text() != envelope.get("hash"):
		return {}
	if json.parse(payload) != OK:
		return {}
	var result = json.data
	if not result is Dictionary or result.get("version") != VERSION:
		return {}
	for key in ["revision", "tutorial", "cash", "baggies", "bricks", "jobs_done"]:
		if not (result.get(key) is float or result.get(key) is int) or result[key] < 0:
			return {}
		result[key] = int(result[key])
	if result.tutorial > Jobs.INTRO.size() or not result.get("receipt") is String or not result.get("active") is Dictionary:
		return {}
	var job: Dictionary = result.active
	if not job.is_empty():
		if not Jobs.IDS.has(job.get("id")):
			return {}
		for key in ["level","due","seconds","cash","baggies","bricks"]:
			if not (job.get(key) is int or job.get(key) is float):
				return {}
			job[key] = int(job[key])
	return result

func _commit(next: Dictionary) -> bool:
	if locked:
		return false
	next.revision = int(data.revision) + 1
	var target := 1 if slot == 0 else 0
	var file := FileAccess.open(_path(target), FileAccess.WRITE)
	if file == null:
		error = "The game could not be saved. Free some space and try again."
		return false
	var payload := JSON.stringify(next)
	file.store_string(JSON.stringify({"payload":payload, "hash":payload.sha256_text()}))
	file.flush()
	file.close()
	var checked := _read(_path(target))
	if checked.is_empty() or checked.revision != next.revision:
		error = "The save was interrupted. Your last confirmed balance is safe."
		return false
	data = next
	slot = target
	error = ""
	return true

func current_spot() -> String:
	if int(data.tutorial) < Jobs.INTRO.size():
		return Jobs.INTRO[int(data.tutorial)]
	if not data.active.is_empty():
		return data.active.id
	return "pickup"

func missing_stock(q: Dictionary) -> String:
	if int(data.baggies) + int(q.baggies) < 0:
		return "Needs 1 baggie from Tide Pier."
	if int(data.bricks) + int(q.bricks) < 0:
		return "Needs 1 brick from Violet Yard."
	return ""

func tutorial_action(id: String) -> bool:
	var step := int(data.tutorial)
	if step >= Jobs.INTRO.size() or id != Jobs.INTRO[step]:
		return false
	var next := data.duplicate(true)
	match step:
		0:
			next.receipt = "Met Lio at the Night Window."
		1:
			next.baggies += 1
			next.receipt = "Pickup complete  ·  +1 sugar baggie"
		2:
			if int(next.baggies) < 1:
				return false
			next.baggies -= 1
			next.cash += 45
			next.jobs_done += 1
			next.receipt = "First sale  ·  +$45  /  −1 baggie"
	next.tutorial = step + 1
	return _commit(next)

func start(id: String, now: int) -> bool:
	if not Jobs.IDS.has(id) or int(data.tutorial) < Jobs.INTRO.size() or not data.active.is_empty():
		return false
	var q := Jobs.quote(id, Jobs.level(data.jobs_done))
	if not missing_stock(q).is_empty():
		return false
	var next := data.duplicate(true)
	next.baggies += mini(0, int(q.baggies))
	next.bricks += mini(0, int(q.bricks))
	q.due = now + int(q.seconds)
	next.active = q
	next.receipt = "On the job  ·  %s" % Jobs.JOBS[id].name
	return _commit(next)

func claim(id: String, now: int) -> bool:
	var q: Dictionary = data.active
	if q.is_empty() or q.id != id or now < int(q.due):
		return false
	var next := data.duplicate(true)
	next.baggies += maxi(0, int(q.baggies))
	next.bricks += maxi(0, int(q.bricks))
	next.cash += int(q.cash)
	next.jobs_done += 1
	var receipt := "%s  ·  +$%d" % [Jobs.JOBS[id].name, int(q.cash)]
	for key in ["baggies","bricks"]:
		var n := int(q[key])
		if n != 0:
			receipt += "  /  %s%s" % ["+" if n > 0 else "−", Jobs.stock_label(absi(n), "baggie" if key == "baggies" else "brick")]
	next.receipt = receipt
	next.active = {}
	return _commit(next)
