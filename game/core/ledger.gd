class_name Ledger
extends RefCounted
## Helpers for bundles of cash and stock, e.g. {"cash": 30, "items": {"baggie": 3}}.

const NAMES := {"baggie": ["baggie", "baggies"], "brick": ["brick", "bricks"]}
const CASH_SUFFIXES := ["K", "M", "B", "T", "Qa", "Qi"]


## "$1,240"
static func money(amount: int) -> String:
	var digits := str(amount).trim_prefix("-")
	var tail := ""
	while digits.length() > 3:
		tail = "," + digits.right(3) + tail
		digits = digits.left(digits.length() - 3)
	return ("-" if amount < 0 else "") + "$" + digits + tail


## "$1.2M" for balances. Use the first fractional digit without rounding up.
static func compact_money(amount: int) -> String:
	var groups := money(amount).split(",")
	if groups.size() == 1:
		return groups[0]
	var tenth := groups[1].left(1)
	return groups[0] + ("." + tenth if tenth != "0" else "") + CASH_SUFFIXES[groups.size() - 2]


## "20 sec", "6 min", "1 hr 36 min".
static func duration(seconds: int) -> String:
	if seconds < 60:
		return "%d sec" % seconds
	var minutes := floori(seconds / 60.0)
	if minutes < 60:
		return "%d min" % minutes if seconds % 60 == 0 else "%d min %d sec" % [minutes, seconds % 60]
	return "%d hr %d min" % [floori(minutes / 60.0), minutes % 60]


static func label(item: String, n: int) -> String:
	return "%d %s" % [n, item_name(item, n)]


static func item_name(item: String, n: int) -> String:
	if NAMES.has(item):
		return NAMES[item][0 if n == 1 else 1]
	var def: ItemDef = Inventory.shared().items.get(item)
	if def:
		return def.title if n == 1 else def.plural
	return item if n == 1 else item + "s"


static func scaled(bundle: Dictionary, share: float) -> Dictionary:
	var out := {}
	if bundle.has("cash"):
		out["cash"] = floori(int(bundle.cash) * share)
	if bundle.has("items"):
		var items := {}
		for item: String in bundle.items:
			items[item] = floori(int(bundle.items[item]) * share)
		out["items"] = items
	return out


## "+$30  /  +3 baggies". The prefix shows the direction to the player.
static func describe(bundle: Dictionary, prefix := "+", separator := "  /  ") -> String:
	var parts := PackedStringArray()
	if int(bundle.get("cash", 0)) != 0:
		parts.append(prefix + money(int(bundle.cash)))
	var items: Dictionary = bundle.get("items", {})
	for item: String in items:
		if int(items[item]) != 0:
			parts.append(prefix + label(item, int(items[item])))
	if bundle.has("asset"):
		parts.append(str(bundle.asset))
	if bundle.has("route_capacity"):
		parts.append("%d× stock" % int(bundle.route_capacity))
	if bundle.has("den_configuration"):
		var configuration: Dictionary = bundle.den_configuration
		var batches := int(configuration.batches)
		parts.append("%d× batches" % batches if batches > 1 else str(configuration.title))
	return separator.join(parts)


## What's missing to pay a bundle, phrased for the card's button. "" if affordable.
static func shortfall(state: GameState, bundle: Dictionary) -> String:
	var need := int(bundle.get("cash", 0)) - state.cash
	if need > 0:
		return "Needs %s more" % money(need)
	var items: Dictionary = bundle.get("items", {})
	for item: String in items:
		var short := int(items[item]) - state.count(item)
		if short > 0:
			return "Needs " + label(item, short)
	return ""


static func receipt(job: Job, outcome: Dictionary) -> String:
	var parts := PackedStringArray([job.title])
	if outcome.result != "clean":
		parts.append(str(outcome.result))
	var gained := describe(outcome.gain)
	if not gained.is_empty():
		parts.append(gained)
	var lost := describe(outcome.get("loss", {}), "−")
	if not lost.is_empty():
		parts.append(lost)
	return "  ·  ".join(parts)
