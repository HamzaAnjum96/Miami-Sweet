class_name GameEvents
extends Node
## Autoload "Events". Game logic announces what happened; the motion layer,
## sound and UI listen. Logic never waits for an animation.

signal job_started(contract: Dictionary)
## Emitted by the map clock when a running job's timer reaches zero.
signal job_ready(contract: Dictionary)
signal job_settled(contract: Dictionary, outcome: Dictionary)
signal cash_changed(from: int, to: int)
signal stock_changed(item: String, from: int, to: int)
signal level_up(level: int)
signal asset_added(asset: Dictionary)
signal perk_learned(id: String, rank: int)
## New texts landed in the inbox.
signal messages_arrived(texts: Array)
