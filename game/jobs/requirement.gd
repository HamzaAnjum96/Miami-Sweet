@abstract
class_name Requirement
extends Resource
## A gate on a job. Until it is met, the job is locked.

## Show the locked job on the map as a teaser of what's coming.
@export var tease := true


@abstract func is_met(state: GameState) -> bool


@abstract func reason() -> String
