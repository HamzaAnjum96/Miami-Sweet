class_name SaleJob
extends Job
## Sell stock: hand it over up front, get paid when the deal is done.
## Selling baggies is a sale; selling a whole brick is a drop.

@export var item := "baggie"
@export var amount := 1
@export var price_each := 20
## A mixed order uses these quantities and one negotiated payout.
@export var order_items: Dictionary[String, int] = {}
@export var order_price := 0
## A business or network can award selling reputation when a sale settles.
@export var selling_scope := ""
@export var selling_rep_gain := 1
@export var customer := ""
## This demand can introduce a legal ingredient source.
@export var reveals_ingredient := ""


func apply_option(option: JobOption) -> void:
	super.apply_option(option)
	if not option.order_items.is_empty():
		order_items = option.order_items.duplicate()
		order_price = option.order_price


func kind() -> String:
	return "DROP" if order_items.is_empty() and item == "brick" else "SALE"


func action_type() -> ActionContract.Kind:
	return ActionContract.Kind.SALE


func cost(_state: GameState) -> Dictionary:
	return {"items": {item: amount} if order_items.is_empty() else order_items.duplicate()}


func reward(_state: GameState) -> Dictionary:
	return {"cash": price_each * amount if order_items.is_empty() else order_price}


func quote(state: GameState) -> Dictionary:
	var deal := super(state)
	var scope := selling_scope if not selling_scope.is_empty() else place
	if not scope.is_empty() and selling_rep_gain > 0:
		deal["selling_scope"] = scope
		deal["selling_rep_gain"] = selling_rep_gain
	var buyer := customer if not customer.is_empty() else place
	if not buyer.is_empty():
		deal["customer"] = buyer
	return deal
