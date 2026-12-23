class_name BuildingJobs
extends RefCounted
## What the player can have a one-of-a-kind building do (GDD §54d, M28b): the Y quán heals a wounded
## officer at once, the Chùa holds one of two rites, the Quan phủ judges cases, the Học quán teaches
## one officer. Each costs goods, then the building rests for some turns. Owned by KingdomState.
## Also says which buildings the map should light up (waiting()).

signal changed

enum Result { OK, NO_BUILDING, RESTING, CANNOT_AFFORD, NO_TARGET }

const INFIRMARY: StringName = &"infirmary"
const TEMPLE: StringName = &"temple"
const MAGISTRATE: StringName = &"magistrate"
const ACADEMY: StringName = &"academy"

## Turns before the building can do it again; one less from level QUICK_LEVEL on. The Học quán is
## free again when its student is done.
const REST: Dictionary[StringName, int] = {INFIRMARY: 5, TEMPLE: 8, MAGISTRATE: 8}
const QUICK_LEVEL := 4

## A turn of a wound left.
const HEAL_COST: Dictionary[StringName, int] = {&"food": 15, &"hardwood": 3}
const RITE_COST: Dictionary[StringName, int] = {&"food": 40, &"wood": 20}
const TRIAL_COST: Dictionary[StringName, int] = {&"food": 40, &"wood": 20, &"stone": 20}
const TEACH_COST: Dictionary[StringName, int] = {&"food": 30, &"wood": 10}

const RITE_TURNS := 3
const RITES: Dictionary[StringName, Dictionary] = {
	&"peace": {"name": "Cầu an", "effect": &"morale", "amount": 3.0, "text": "Quân ta +3 nhuệ khí trong 3 lượt"},
	&"harvest": {"name": "Cầu mùa", "effect": &"farm", "amount": 0.2, "text": "Lương thực từ công trình +20% trong 3 lượt"},
}

const TEACH_TURNS := 3
const TEACH_XP := 60
const TEACH_XP_PER_LEVEL := 15

## building_id -> the turn it can work again.
var ready_on: Dictionary[StringName, int] = {}
## The rite in force (RITES), &"" for none, and its turns left.
var rite: StringName = &""
var rite_turns := 0


func rest_left(state: KingdomState, building_id: StringName) -> int:
	return maxi(0, ready_on.get(building_id, 0) - state.turn)


static func rest_turns(building_id: StringName, level: int) -> int:
	return REST[building_id] - (1 if level >= QUICK_LEVEL else 0)


func _check(state: KingdomState, building_id: StringName, cost: Dictionary[StringName, int]) -> Result:
	if not state.buildings_supplied or state.board.count_buildings(building_id) == 0:
		return Result.NO_BUILDING
	if rest_left(state, building_id) > 0:
		return Result.RESTING
	return Result.OK if state.stockpile.can_afford(cost) else Result.CANNOT_AFFORD


func _rest(state: KingdomState, building_id: StringName) -> void:
	ready_on[building_id] = state.turn + rest_turns(building_id, state.board.highest_building_level(building_id))


# --- Y quán ---------------------------------------------------------------------------------

static func wounded(state: KingdomState) -> Array[Officer]:
	var result: Array[Officer] = []
	for officer in Loyalty.officers(state):
		if officer.wounded_turns > 0:
			result.append(officer)
	return result


static func heal_cost(officer: Officer) -> Dictionary[StringName, int]:
	var cost: Dictionary[StringName, int] = {}
	for resource_id in HEAL_COST:
		cost[resource_id] = HEAL_COST[resource_id] * officer.wounded_turns
	return cost


func check_heal(state: KingdomState, officer: Officer) -> Result:
	if officer == null or officer.wounded_turns <= 0:
		return Result.NO_TARGET
	return _check(state, INFIRMARY, heal_cost(officer))


func heal(state: KingdomState, officer: Officer) -> Result:
	var result := check_heal(state, officer)
	if result == Result.OK:
		state.stockpile.spend(heal_cost(officer))
		officer.wounded_turns = 0
		_rest(state, INFIRMARY)
		_officer_changed(state, officer)
	return result


# --- Chùa -----------------------------------------------------------------------------------

func check_rite(state: KingdomState) -> Result:
	return _check(state, TEMPLE, RITE_COST)


func hold_rite(state: KingdomState, id: StringName) -> Result:
	if not RITES.has(id):
		return Result.NO_TARGET
	var result := check_rite(state)
	if result == Result.OK:
		state.stockpile.spend(RITE_COST)
		rite = id
		rite_turns = RITE_TURNS
		_rest(state, TEMPLE)
		changed.emit()
	return result


## What the rite in force adds to `effect` (KingdomState.modifier, bonus_yield).
func value(effect: StringName) -> float:
	return RITES[rite].amount if rite != &"" and RITES[rite].effect == effect else 0.0


# --- Quan phủ -------------------------------------------------------------------------------

func check_trial(state: KingdomState) -> Result:
	return _check(state, MAGISTRATE, TRIAL_COST)


func hold_trial(state: KingdomState) -> Result:
	var result := check_trial(state)
	if result == Result.OK:
		state.stockpile.spend(TRIAL_COST)
		_rest(state, MAGISTRATE)
		state.population.remember(Population.TRIAL)
		changed.emit()
	return result


# --- Học quán -------------------------------------------------------------------------------

static func student(state: KingdomState) -> Officer:
	for officer in Loyalty.officers(state):
		if officer.study_turns > 0:
			return officer
	return null


static func teach_xp(level: int) -> int:
	return TEACH_XP + TEACH_XP_PER_LEVEL * level


## Officers at home, unhurt, free this turn and not yet at their highest level.
static func pupils(state: KingdomState) -> Array[Officer]:
	var result: Array[Officer] = []
	for officer in Loyalty.officers(state):
		if officer.is_ready() and officer.level < officer.max_level() \
				and not (officer is General and not state.general_free(officer)):
			result.append(officer)
	return result


func check_teach(state: KingdomState, officer: Officer) -> Result:
	if student(state) != null:
		return Result.RESTING
	if not pupils(state).has(officer):
		return Result.NO_TARGET
	return _check(state, ACADEMY, TEACH_COST)


func teach(state: KingdomState, officer: Officer) -> Result:
	var result := check_teach(state, officer)
	if result == Result.OK:
		state.stockpile.spend(TEACH_COST)
		officer.study_turns = TEACH_TURNS
		officer.study_xp = teach_xp(state.board.highest_building_level(ACADEMY))
		officer.away = true
		_officer_changed(state, officer)
	return result


func _officer_changed(state: KingdomState, officer: Officer) -> void:
	(state.generals if officer is General else state.advisors).changed.emit()
	changed.emit()


# --- Turns ----------------------------------------------------------------------------------

func end_turn(state: KingdomState) -> void:
	rite_turns = maxi(0, rite_turns - 1)
	if rite_turns == 0:
		rite = &""
	var learning := student(state)
	if learning != null:
		learning.study_turns -= 1
		if learning.study_turns == 0:
			learning.away = false
			learning.gain_xp(learning.study_xp)
			learning.study_xp = 0
			_officer_changed(state, learning)


# --- The map's lights -----------------------------------------------------------------------

## Origins of the buildings that wait for the player: a path to choose, or a job they could do now
## (affordable and with someone to do it for). Origin -> true for a path, false for a job.
func waiting(state: KingdomState) -> Dictionary[Vector2i, bool]:
	var result: Dictionary[Vector2i, bool] = {}
	for cell in state.board.get_all_cells():
		if not cell.has_building() or cell.coord != cell.building_origin or cell.is_idle() \
				or not state.buildings.has(cell.building_id):
			continue
		if state.can_choose_path(cell.coord):
			result[cell.coord] = true
		elif _could_work(state, cell):
			result[cell.coord] = false
	return result


func _could_work(state: KingdomState, cell: CellData) -> bool:
	match cell.building_id:
		INFIRMARY:
			return wounded(state).any(func(officer: Officer) -> bool: return check_heal(state, officer) == Result.OK)
		TEMPLE:
			return check_rite(state) == Result.OK
		MAGISTRATE:
			return check_trial(state) == Result.OK
		ACADEMY:
			for id in Research.LIST:
				if state.research.check(state, id) == Research.Result.OK:
					return true
			return pupils(state).any(func(officer: Officer) -> bool: return check_teach(state, officer) == Result.OK)
		KingdomState.FORGE_ID:
			return state.equipment.check_forge(state.stockpile, cell.building_level) == Equipment.Result.OK
	return false


# --- Save -----------------------------------------------------------------------------------

func to_save() -> Dictionary:
	var ready := {}
	for id in ready_on:
		ready[String(id)] = ready_on[id]
	return {"ready_on": ready, "rite": String(rite), "rite_turns": rite_turns}


## Saves from before M28b: everything is rested.
func load_save(data: Dictionary) -> void:
	ready_on.clear()
	var ready: Dictionary = data.get("ready_on", {})
	for id: String in ready:
		ready_on[StringName(id)] = int(ready[id])
	rite = StringName(data.get("rite", ""))
	rite_turns = int(data.get("rite_turns", 0))
	if not RITES.has(rite) or rite_turns <= 0:
		rite = &""
		rite_turns = 0
