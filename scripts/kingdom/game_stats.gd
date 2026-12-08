class_name GameStats
extends RefCounted
## The end-of-game statistics (GDD §41, M18h): counters the other systems feed, the turn-by-turn
## history for the charts and the best general who left. Owned by KingdomState and saved with it.
## The counters that came with the achievements (M18b) stay in KingdomState.stats.

## Every counter, as saved.
const COUNTERS: Array[String] = ["enemy_killed", "soldiers_lost", "biggest_battle", "squads_recruited",
		"pieces_placed", "buildings_built", "generals_joined", "advisors_joined", "towns_taken"]
## The charts (GDD §41): series key -> title.
const SERIES := {"land": "Lãnh thổ (ô đất)", "soldiers": "Quân số (lính)", "wealth": "Tài nguyên trong kho"}
## What value() gives for a counter a game saved before M18h never kept.
const UNKNOWN := -1

var counters := {}
## Every resource that came into / went out of the stockpile: resource id -> total.
var earned: Dictionary[StringName, int] = {}
var spent: Dictionary[StringName, int] = {}
## The turn of each history point (the state at the start of that turn) ...
var turns: Array[int] = []
## ... and each series' value there: series key -> Array of ints, as long as `turns`.
var history := {}
## False for a game saved before M18h: the counters did not count from its start (shown "—").
var complete := true
## The best general who left the roster (fell, dismissed, crowned king): General.to_save(), or {}.
var departed_best := {}


func _init() -> void:
	for key in COUNTERS:
		counters[key] = 0
	for key in SERIES:
		history[key] = []


func add(key: String, amount: int = 1) -> void:
	counters[key] = int(counters.get(key, 0)) + amount


## A counter, or UNKNOWN for a game saved before M18h.
func value(key: String) -> int:
	return int(counters.get(key, 0)) if complete else UNKNOWN


## The soldiers `side` lost in the battle (every unit, allies and guards too).
static func soldiers_down(record: BattleRecord, side: int) -> int:
	var lost := 0
	for unit in record.sides[side].units:
		lost += unit.lost()
	return lost


## One of the player's battles, fought on `side` (KingdomState.record_battle).
func note_battle(record: BattleRecord, side: int) -> void:
	add("enemy_killed", soldiers_down(record, 1 - side))
	add("soldiers_lost", BattleOutcome.soldiers_lost(record, side))
	var size := 0
	for battle_side in record.sides:
		for unit in battle_side.units:
			size += unit.start_soldiers
	counters["biggest_battle"] = maxi(int(counters.biggest_battle), size)


## Stockpile.moved.
func note_resources(amounts: Dictionary, gained: bool) -> void:
	var totals := earned if gained else spent
	for resource_id: StringName in amounts:
		if amounts[resource_id] > 0:
			totals[resource_id] = totals.get(resource_id, 0) + int(amounts[resource_id])


## A history point: the state at the start of `turn`. A second point for the same turn replaces it.
func sample(turn: int, values: Dictionary) -> void:
	if not turns.is_empty() and turns.back() == turn:
		turns.pop_back()
		for key in SERIES:
			history[key].pop_back()
	turns.append(turn)
	for key in SERIES:
		history[key].append(int(values.get(key, 0)))


## Generals.departed: keeps the best of the generals who left.
func note_departed(general: General) -> void:
	if departed_best.is_empty() or _better(general, General.from_save(departed_best)):
		departed_best = general.to_save()


## Whether `a`'s record beats `b`'s: more battles won, then more kills.
static func _better(a: General, b: General) -> bool:
	if a.battles_won != b.battles_won:
		return a.battles_won > b.battles_won
	return a.kills > b.kills


## The best general of the game (`roster`, or one who left), or null when none has won a battle.
func best_general(roster: Array[General]) -> General:
	var best: General = General.from_save(departed_best) if not departed_best.is_empty() else null
	for general in roster:
		if best == null or _better(general, best):
			best = general
	return best if best != null and best.battles_won > 0 else null


func to_save() -> Dictionary:
	var saved_earned := {}
	var saved_spent := {}
	for resource_id in earned:
		saved_earned[String(resource_id)] = earned[resource_id]
	for resource_id in spent:
		saved_spent[String(resource_id)] = spent[resource_id]
	return {"counters": counters.duplicate(), "earned": saved_earned, "spent": saved_spent,
			"turns": turns.duplicate(), "history": history.duplicate(true), "complete": complete,
			"departed_best": departed_best.duplicate(true)}


## `data` is {} for a game saved before M18h: its counters show "—", the charts start now.
func load_save(data: Dictionary) -> void:
	_init()
	earned.clear()
	spent.clear()
	turns.clear()
	departed_best = {}
	complete = not data.is_empty() and bool(data.get("complete", true))
	if data.is_empty():
		return
	for key in COUNTERS:
		counters[key] = int(data.get("counters", {}).get(key, 0))
	for resource_name: String in data.get("earned", {}):
		earned[StringName(resource_name)] = int(data.earned[resource_name])
	for resource_name: String in data.get("spent", {}):
		spent[StringName(resource_name)] = int(data.spent[resource_name])
	for turn in data.get("turns", []):
		turns.append(int(turn))
	var saved_history: Dictionary = data.get("history", {})
	for key in SERIES:
		var values: Array = saved_history.get(key, [])
		history[key] = values.map(func(value) -> int: return int(value))
		if history[key].size() != turns.size():  # a damaged save: drop the charts
			turns.clear()
			for series in SERIES:
				history[series] = []
			break
	departed_best = data.get("departed_best", {})
