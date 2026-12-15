class_name ProcessJob
extends Job
## Den work: turn one stock into another, e.g. split a brick into baggies.
## Its work site is the owned den, including when an offer's pin moves.

@export var input_item := "brick"
@export var input_amount := 1
@export var output_item := "baggie"
@export var output_amount := 20
## Recipes can specify a bundle on either side. Older jobs use the single item fields.
@export var ingredients: Dictionary[String, int] = {}
@export var products: Dictionary[String, int] = {}
@export var station := ""
@export var legal_ingredients: Array[String] = []
## When assigned, work uses this owned property's rooms even if the pin moves.
@export var den_asset: AssetDef
var batches := 1


func kind() -> String:
	return "DEN"


func action_type() -> ActionContract.Kind:
	return ActionContract.Kind.PRODUCTION


func work_site(state: GameState) -> String:
	if den_asset == null:
		return super(state)
	for asset in state.assets:
		if asset.def == den_asset.id and int(asset.kind) == AssetDef.Kind.DEN:
			return asset.place
	return ""


func cost(_state: GameState) -> Dictionary:
	return _batch(ingredients if not ingredients.is_empty() else {input_item: input_amount})


func reward(_state: GameState) -> Dictionary:
	return _batch(products if not products.is_empty() else {output_item: output_amount})


func _batch(items: Dictionary) -> Dictionary:
	var quantities := {}
	for item: String in items:
		quantities[item] = int(items[item]) * batches
	return {"items": quantities}
