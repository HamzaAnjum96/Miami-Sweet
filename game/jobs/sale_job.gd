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
## Rival crew whose turf this is. While they're rattled, you earn more here.
@export var turf := ""
@export var turf_bonus := 0.25


func apply_option(option: JobOption) -> void:
	super.apply_option(option)
	if not option.order_items.is_empty():
		order_items = option.order_items.duplicate()
		order_price = option.order_price


func kind() -> String:
	return "DROP" if order_items.is_empty() and item == "brick" else "SALE"


func cost(_state: GameState) -> Dictionary:
	return {"items": {item: amount} if order_items.is_empty() else order_items.duplicate()}


func reward(state: GameState) -> Dictionary:
	var price := float(price_each * amount if order_items.is_empty() else order_price)
	if not turf.is_empty() and state.is_pressured(turf):
		price *= 1.0 + turf_bonus
	return {"cash": roundi(price)}
