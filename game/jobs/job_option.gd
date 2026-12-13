class_name JobOption
extends Resource
## One set of terms a job can run on, such as the welcome desk or the pool
## cart at the same hotel. Contracts and story flags save the id, so an id
## never changes once it has shipped. Empty fields keep the job's own value.

@export var id := ""
## Short name of the choice, e.g. "Pool cart".
@export var label := ""
## What the order is called on its card and receipt, e.g. "Stock the pool cart".
@export var title := ""
@export_multiline var blurb := ""
@export var seconds := 0
## A sale's goods and payout under this option.
@export var order_items: Dictionary[String, int] = {}
@export var order_price := 0
