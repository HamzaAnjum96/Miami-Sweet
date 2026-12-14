class_name ActionContract
extends RefCounted
## The persisted action discriminator. Append new kinds to keep saved values stable.

enum Kind { WORK, PICKUP, SALE, PRODUCTION, ACQUISITION, ROUTE_UPGRADE, DEN_CONFIGURATION }

const RETIRED_JOBS := ["violet_stash", "violet_lookout", "violet_van"]


static func start(quote: Dictionary, uid: String, now: int, vehicle: String, seed: int) -> Dictionary:
	var contract := quote.duplicate(true)
	contract.merge({"uid": uid, "started": now, "due": now + int(quote.seconds),
		"vehicle": vehicle, "seed": seed})
	return contract


## The activity's site is fixed when it begins. The display pin can move.
static func site(contract: Dictionary) -> String:
	return str(contract.get("site", contract.place))


## Legacy purchases without an ownership record return the original cost.
static func payout(contract: Dictionary) -> Dictionary:
	if int(contract.get("action", -1)) == Kind.ACQUISITION and contract.get("purchase", {}).is_empty():
		return contract.cost
	return contract.reward


## V2 and V3 stored scheduling categories. Recover the behaviour from those
## categories and the paid bundle, including sales saved before the sale flag.
static func upgrade(contract: Dictionary) -> Dictionary:
	if not contract.has("action"):
		match int(contract.get("slot", 0)):
			1: contract["action"] = Kind.PRODUCTION
			2: contract["action"] = Kind.ACQUISITION
			_:
				if contract.get("sale", false) or (contract.cost.has("items") and contract.reward.has("cash")):
					contract["action"] = Kind.SALE
				elif contract.reward.has("items"):
					contract["action"] = Kind.PICKUP
				else:
					contract["action"] = Kind.WORK
	contract["site"] = str(contract.get("site", contract.get("work_site", contract.place)))
	for key in ["slot", "sale", "work_site"]:
		contract.erase(key)
	return contract
