extends RefCounted

const IDS := ["meet", "pickup", "sale", "drop", "rival"]
const THRESHOLDS := [0, 3, 7, 12, 20]
const TIME_SCALE := [1, 6, 24, 90, 360]
const PAY_SCALE := [1, 5, 20, 68, 216]
const JOBS := {
	"meet": {"place":"Night Window", "name":"Contact meeting", "verb":"Meet Lio", "description":"Lio is paying for a few minutes of your time at the citrus counter.", "seconds":12, "cash":16, "baggies":0, "bricks":0},
	"pickup": {"place":"Tide Pier", "name":"Pier pickup", "verb":"Start pickup", "description":"Two sugar baggies are waiting under your name at the pier office.", "seconds":16, "cash":12, "baggies":2, "bricks":0},
	"sale": {"place":"Palm Arcade", "name":"Street sale", "verb":"Start sale", "description":"A regular at the arcade wants one filled sugar baggie.", "seconds":20, "cash":48, "baggies":-1, "bricks":0},
	"drop": {"place":"Lantern Steps", "name":"Sugar drop", "verb":"Start drop", "description":"Hand over one sugar brick at the steps and collect the booking fee.", "seconds":32, "cash":95, "baggies":0, "bricks":-1},
	"rival": {"place":"Violet Yard", "name":"Rival stash", "verb":"Take the job", "description":"Steal a sugar crate from the rival crew at Violet Yard. The job earns one brick and cash.", "seconds":28, "cash":22, "baggies":0, "bricks":1}
}
const INTRO := ["meet", "pickup", "sale"]
const INTRO_TEXT := [
	{"name":"Meet Lio", "description":"Lio has one small job for you. Meet her at the Night Window to get the pickup.", "verb":"Meet Lio"},
	{"name":"Pick up the sugar", "description":"One filled sugar baggie is waiting at Tide Pier. Collect it for the buyer.", "verb":"Collect 1 baggie"},
	{"name":"Make your first sale", "description":"The buyer is at Palm Arcade. Hand over the baggie and collect $45.", "verb":"Sell for $45"}
]

static func level(jobs_done: int) -> int:
	var result := 1
	for threshold in THRESHOLDS.slice(1):
		if jobs_done >= threshold:
			result += 1
	return result

static func quote(id: String, tier: int) -> Dictionary:
	var index := clampi(tier, 1, THRESHOLDS.size()) - 1
	var job: Dictionary = JOBS[id]
	return {"id":id, "level":index + 1, "seconds":int(job.seconds) * int(TIME_SCALE[index]),
		"cash":int(job.cash) * int(PAY_SCALE[index]), "baggies":int(job.baggies), "bricks":int(job.bricks)}

static func duration(seconds: int) -> String:
	if seconds < 60:
		return "%ds" % seconds
	var minutes := floori(seconds / 60.0)
	if minutes < 60:
		return "%dm %02ds" % [minutes, seconds % 60]
	return "%dh %02dm" % [floori(minutes / 60.0), minutes % 60]

static func stock_label(count: int, item: String) -> String:
	return "%d %s" % [count, item if count == 1 else ("baggies" if item == "baggie" else "bricks")]
