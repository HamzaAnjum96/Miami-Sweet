class_name ErrandJob
extends ContactJob
## Paid work for a contact: you carry their stock to their buyer and keep a
## cut. It costs nothing to start, so it stays open to a player with no cash,
## stock, vehicle or property. Higher tiers open with street reputation.


func kind() -> String:
	return "WORK"
