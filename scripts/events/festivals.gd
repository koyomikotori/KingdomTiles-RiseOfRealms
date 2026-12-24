class_name Festivals
extends RefCounted
## The two festivals of the year (GDD §53h, M27g part 2), owned by KingdomState: Tết on the first turn of spring
## (from the second year on) and Trung Thu in the middle of autumn. That turn the ruler picks one of
## three ways to hold it, or leaves it to the people for nothing. Costs grow with the castle.

const TET := &"tet"
const MOON := &"moon"
const NAMES: Dictionary[StringName, String] = {TET: "Tết Nguyên Đán", MOON: "Tết Trung Thu"}
const YEAR := Seasons.TURNS_PER_SEASON * 4
## Turn of the year, from 1.
const TET_TURN := 1
const MOON_TURN := 8

const FEAST := &"feast"
const TROOPS := &"troops"
const GIFTS := &"gifts"
const LANTERNS := &"lanterns"
const BOUT := &"bout"
const ENVOYS := &"envoys"
const FREE := &"free"
const CHOICES: Dictionary[StringName, Array] = {TET: [FEAST, TROOPS, GIFTS], MOON: [LANTERNS, BOUT, ENVOYS]}
const TITLES: Dictionary[StringName, String] = {FEAST: "Khao dân", TROOPS: "Khao quân", GIFTS: "Lì xì tướng sĩ",
		LANTERNS: "Rước đèn", BOUT: "Hội võ", ENVOYS: "Mời sứ giả", FREE: "Để dân tự vui"}
## For each castle level.
const COSTS: Dictionary[StringName, Dictionary] = {
	FEAST: {&"food": 25}, TROOPS: {&"food": 20, &"wood": 10}, GIFTS: {&"food": 20, &"wood": 20},
	LANTERNS: {&"food": 20, &"wood": 15}, BOUT: {&"wood": 15, &"stone": 15}, ENVOYS: {&"food": 25, &"wood": 10}}

const EFFECT_TURNS := 3
const TROOPS_MORALE := 3
const LOYALTY := 4
const LANTERN_GROWTH := 1.0
const RELATION := 4

## The festival waiting for the ruler's choice this turn, or &"".
var pending: StringName = &""
## The turn each lasting effect is over.
var morale_until := 0
var growth_until := 0


## The festival held on `turn`, or &"".
static func on(turn: int) -> StringName:
	var of_year := (maxi(turn, 1) - 1) % YEAR + 1
	if of_year == TET_TURN and turn > YEAR:
		return TET
	return MOON if of_year == MOON_TURN else &""


func start_turn(turn: int) -> void:
	pending = on(turn)


static func cost(state: KingdomState, choice: StringName) -> Dictionary[StringName, int]:
	var result: Dictionary[StringName, int] = {}
	var each: Dictionary = COSTS.get(choice, {})
	for resource_id: StringName in each:
		result[resource_id] = each[resource_id] * state.castle_level
	return result


## Why `choice` can not be picked now ("" = it can).
func blocked(state: KingdomState, choice: StringName) -> String:
	match choice:
		GIFTS when state.generals.generals.is_empty() and state.advisors.advisors.is_empty():
			return "Chưa có tướng sĩ nào"
		BOUT when FestivalBout.fighters(state).is_empty():
			return "Không có tướng nào rảnh"
		ENVOYS when guests(state).is_empty():
			return "Chưa có ai để mời"
	return "" if state.stockpile.can_afford(cost(state, choice)) else "Không đủ tài nguyên"


## Who would come: the bordering clans we are not at war with, or the realm's nations.
static func guests(state: KingdomState) -> Array[StringName]:
	var result: Array[StringName] = []
	if state.realm.active:
		for id in RealmDiplomacy.parties(state.realm):
			if id != Realm.PLAYER and not state.realm.diplomacy.at_war(Realm.PLAYER, id):
				result.append(id)
		return result
	if not state.unlocks.is_open(Unlocks.DIPLOMACY):
		return result
	for id in state.diplomacy.clans:
		if state.diplomacy.borders(id) and not state.wars.at_war_with(id):
			result.append(id)
	return result


## Pays for `choice` and holds the festival. The bout is fought afterwards (FestivalBout).
func hold(state: KingdomState, choice: StringName) -> bool:
	if pending == &"" or not (choice == FREE or CHOICES[pending].has(choice)) or blocked(state, choice) != "":
		return false
	state.stockpile.spend(cost(state, choice))
	pending = &""
	match choice:
		FEAST:
			state.population.remember(Population.FEAST)
		FREE:
			state.population.remember(Population.FESTIVAL)
		TROOPS:
			morale_until = state.turn + EFFECT_TURNS
		LANTERNS:
			growth_until = state.turn + EFFECT_TURNS
		GIFTS:
			for general in state.generals.generals:
				Loyalty.change(general, LOYALTY)
			for advisor in state.advisors.advisors:
				Loyalty.change(advisor, LOYALTY)
			state.generals.changed.emit()
			state.advisors.changed.emit()
		ENVOYS:
			for id in guests(state):
				if state.realm.active:
					state.realm.diplomacy.add_memory(Realm.PLAYER, id, RELATION)
				else:
					state.diplomacy.change_relation(id, RELATION, Diplomacy.MEMORY_EVENT)
	return true


## What a feast still does on `turn` (KingdomState.modifier).
func value(effect: StringName, turn: int) -> float:
	return float(TROOPS_MORALE) if effect == &"morale" and turn < morale_until else 0.0


func growth_bonus(turn: int) -> float:
	return LANTERN_GROWTH if turn < growth_until else 0.0


func to_save() -> Dictionary:
	return {"pending": String(pending), "morale_until": morale_until, "growth_until": growth_until}


## Saves from before M27g part 2: nothing waiting.
func load_save(data: Dictionary) -> void:
	pending = StringName(data.get("pending", ""))
	if not NAMES.has(pending):
		pending = &""
	morale_until = int(data.get("morale_until", 0))
	growth_until = int(data.get("growth_until", 0))
