class_name SparMatch
extends RefCounted
## A match on the SparScreen that is settled by its own rules instead of KingdomState.finish_spar:
## the realm's Tournament and the festival's bout (FestivalBout).


## What the match is called above the fighters.
func match_title() -> String:
	return ""


func match_spar() -> Spar:
	return null


## Returns {"xp", "levels"}.
func finish_match(_state: KingdomState, _won: bool) -> Dictionary:
	return {}
