class_name SavedJob
extends Job
## Displays accepted work independently of the current offer catalog.

const CARD_KINDS := {
	ActionContract.Kind.WORK: "MEETING",
	ActionContract.Kind.PICKUP: "PICKUP",
	ActionContract.Kind.SALE: "SALE",
	ActionContract.Kind.PRODUCTION: "DEN",
	ActionContract.Kind.ACQUISITION: "BUY",
	ActionContract.Kind.ROUTE_UPGRADE: "ROUTE",
	ActionContract.Kind.DEN_CONFIGURATION: "SETUP",
}
var _contract: Dictionary


static func for_display(catalog: Dictionary, contract: Dictionary) -> Job:
	if not contract.has("title"):
		var legacy := Job.of(catalog, contract)
		if legacy:
			return legacy
	var saved := SavedJob.new()
	saved._contract = contract
	saved.id = str(contract.job)
	saved.title = str(contract.get("title", saved.id.capitalize()))
	saved.place = str(contract.place)
	saved.blurb = str(contract.get("blurb", ""))
	saved.option_id = str(contract.get("option", ""))
	return saved


func kind() -> String:
	return str(_contract.get("card_kind", CARD_KINDS.get(action_type(), "MEETING")))


func action_type() -> ActionContract.Kind:
	return int(_contract.action) as ActionContract.Kind


func reward(_state: GameState) -> Dictionary:
	return ActionContract.payout(_contract)
