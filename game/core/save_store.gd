class_name SaveStore
extends RefCounted
## Two alternating, checksummed save slots, as in the first playable. Each
## save writes the older slot, reads it back and only then counts as done, so
## a damaged write falls back to the previous slot. Opens older versions and
## writes them back with the current schema.

var directory: String
## The slot holding the newest good save, or -1.
var slot := -1
## True when save files exist but none can be read. Nothing is overwritten.
var locked := false
var error := ""


func _init(where := "user://") -> void:
	directory = where


func load_state() -> GameState:
	var best := _latest()
	if best.is_empty() and (FileAccess.file_exists(_path(0)) or FileAccess.file_exists(_path(1))):
		locked = true
		error = "Your save could not be opened. Your existing files have been preserved."
	return GameState.new() if best.is_empty() else GameState.from_dict(best)


func _latest() -> Dictionary:
	var best: Dictionary = {}
	slot = -1
	for index in 2:
		var path := _path(index)
		if not FileAccess.file_exists(path):
			continue
		var record := _read(path)
		if not record.is_empty() and int(record.revision) > int(best.get("revision", -1)):
			best = record
			slot = index
	return best


## JobRunner's store: write, verify, then report success.
func save(state: GameState) -> bool:
	if locked:
		return false
	var best := _latest()
	if state.revision <= int(best.get("revision", -1)):
		error = "A newer save is already on disk. Reopen the game to load it."
		return false
	var target := 1 if slot == 0 else 0
	var file := FileAccess.open(_path(target), FileAccess.WRITE)
	if file == null:
		error = "The game could not be saved. Free some space and try again."
		return false
	var payload := JSON.stringify(state.to_dict())
	file.store_string(JSON.stringify({"payload": payload, "hash": payload.sha256_text()}))
	file.flush()
	file.close()
	var checked := _read(_path(target))
	if checked.is_empty() or int(checked.revision) != state.revision:
		error = "The save was interrupted. Your last confirmed balance is safe."
		return false
	slot = target
	error = ""
	return true


func _path(index: int) -> String:
	return directory.path_join("street-%d.save" % index)


func _read(path: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		return {}
	var envelope: Dictionary = json.data
	if not envelope.get("payload") is String or str(envelope.payload).sha256_text() != envelope.get("hash"):
		return {}
	if json.parse(envelope.payload) != OK or not json.data is Dictionary:
		return {}
	var record: Dictionary = json.data
	match int(record.get("version", 0)):
		1:
			return record if _valid_v1(record) else {}
		2, 3, GameState.VERSION:
			return record if _valid_state(record) else {}
	return {}


static func _number(value: Variant) -> bool:
	return (value is int or value is float) and value >= 0


static func _valid_v1(r: Dictionary) -> bool:
	for key in ["revision", "tutorial", "cash", "baggies", "bricks", "jobs_done"]:
		if not _number(r.get(key)):
			return false
	if not r.get("receipt") is String or not r.get("active") is Dictionary:
		return false
	var job: Dictionary = r.active
	if job.is_empty():
		return true
	if not job.get("id") in ["meet", "pickup", "sale", "drop", "rival"]:
		return false
	return ["due", "seconds", "cash", "baggies", "bricks"].all(func(k: String) -> bool:
		return job.get(k) is int or job.get(k) is float)


static func _valid_state(r: Dictionary) -> bool:
	for key in ["revision", "cash", "rep", "next_uid"]:
		if not _number(r.get(key)):
			return false
	for key in ["stock", "flags"]:
		if not r.get(key) is Dictionary:
			return false
	if not r.get("receipt") is String or not r.get("assets") is Array or not r.get("contracts") is Array:
		return false
	if not r.get("perks", {}) is Dictionary or not _number(r.get("perk_points_spent", 0)):
		return false
	if not r.get("inbox", []) is Array:
		return false
	var progress: Variant = r.get("target_progress", {})
	if not progress is Dictionary:
		return false
	for quantities: Variant in progress.values():
		if not quantities is Dictionary or not quantities.values().all(_number):
			return false
	for text: Variant in r.get("inbox", []):
		if not text is Dictionary or not text.get("uid") is String or not text.get("contact") is String \
				or not text.get("text") is String:
			return false
	for rank: Variant in r.get("perks", {}).values():
		if not _number(rank):
			return false
	for item: Variant in r.stock.values():
		if not _number(item):
			return false
	for key in ["selling_reputation", "customer_loyalty", "trade_windows", "trade_capacity"]:
		var counts: Variant = r.get(key, {})
		if not counts is Dictionary or not counts.values().all(_number):
			return false
	for asset: Variant in r.assets:
		if not asset is Dictionary or not asset.get("uid") is String or not _number(asset.get("kind")) \
				or not _number(asset.get("capacity")) or not asset.get("place") is String:
			return false
		if not asset.get("station", "") is String or not _number(asset.get("batches", 1)):
			return false
	for deal: Variant in r.contracts:
		if not deal is Dictionary or not deal.get("uid") is String or not deal.get("job") is String \
				or not deal.get("place") is String or not deal.get("reward") is Dictionary \
				or not deal.get("cost") is Dictionary:
			return false
		for key in ["due", "seconds", "rep", "odds", "seed", "started"]:
			if not _number(deal.get(key)):
				return false
		for key in ["title", "blurb", "card_kind"]:
			if not deal.get(key, "") is String:
				return false
		var completion: Variant = deal.get("completion_flags", {})
		if not completion is Dictionary or not completion.values().all(func(value: Variant) -> bool: return value is bool):
			return false
		if deal.has("market_window"):
			var window: Variant = deal.market_window
			if not window is Dictionary or not _number(window.get("starts")) or not _number(window.get("ends")):
				return false
			if int(window.ends) <= int(window.starts):
				return false
		if int(r.version) == GameState.VERSION:
			if not _number(deal.get("action")) or not int(deal.action) in ActionContract.Kind.values() or not deal.get("site") is String:
				return false
		elif not _number(deal.get("slot", deal.get("action"))):
			return false
	return true
