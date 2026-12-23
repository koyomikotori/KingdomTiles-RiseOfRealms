class_name Triumph
extends RefCounted
## The victories celebrated with a parade (M27c, GDD §53c; Fanfare.triumph): a clan annexed, a
## nation's capital taken, or a win against the odds. A show only: no reward, no choice.

## Against the odds: the enemy started with this many times our soldiers, and at least this many.
const ODDS := 1.5
const ODDS_MIN_ENEMY := 100


static func soldiers(side: BattleSide) -> int:
	var total := 0
	for unit in side.units:
		total += unit.start_soldiers
	return total


static func against_odds(record: BattleRecord, player_side: int) -> bool:
	if record.winner != player_side:
		return false
	var enemy := soldiers(record.sides[1 - player_side])
	return enemy >= ODDS_MIN_ENEMY and enemy >= soldiers(record.sides[player_side]) * ODDS


static func odds_line(record: BattleRecord, player_side: int) -> String:
	return "%d quân ta đánh bại %d quân địch" % [soldiers(record.sides[player_side]),
			soldiers(record.sides[1 - player_side])]
