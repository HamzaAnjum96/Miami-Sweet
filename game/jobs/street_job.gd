@abstract
class_name StreetJob
extends Job
## Street jobs gamble. The card shows the odds. The result comes from a seed
## stored when the job starts, so closing the app can never re-roll it.

@export_range(0.05, 0.95) var base_odds := 0.75
## Each level above the job's minimum adds a little skill.
@export var odds_per_level := 0.03
## Share of the reward kept when it gets messy.
@export var messy_share := 0.5
## Cash lost when busted (patch-ups, paying someone off). Never below $0.
@export var bust_fine := 0


func odds(state: GameState) -> float:
	return clampf(base_odds + odds_per_level * (state.level() - min_level), 0.05, 0.95)


func resolve(contract: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var roll := rng.randf()
	var clean := float(contract.odds)
	if roll < clean:
		return {"result": "clean", "gain": contract.reward, "rep": int(contract.rep)}
	if roll < clean + (1.0 - clean) * 0.5:
		return {"result": "messy", "gain": Ledger.scaled(contract.reward, messy_share),
			"rep": floori(int(contract.rep) / 2.0)}
	return {"result": "busted", "gain": {}, "rep": 0, "loss": {"cash": bust_fine}}
