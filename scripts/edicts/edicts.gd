class_name Edicts
extends RefCounted
## Chiếu chỉ (GDD §47c, M21c): one short goal at a time, given by the game, with a reward. The
## list is data/edicts/edicts.json ({id, title, text ({n} = the amount), measure, amounts (by tier),
## turns, phase "clans" | "realm" | "any", renown, scrolls?, reward}). Progress is counted from the
## deeds KingdomState.note_deed reports while the edict runs. Running out of time costs nothing.
## Owned by KingdomState; only goals the kingdom can work on now are given (can_give).

## The active edict reached its goal and was paid (the dictionary is `active` as it ended).
signal completed(edict: Dictionary)
## Progress moved.
signal changed

const PATH := "res://data/edicts/edicts.json"
const FIRST_TURN := 3
## Turns until the next edict after one was completed / ran out of time.
const DONE_WAIT := 10
const EXPIRED_WAIT := 7
## Reward multiplier by tier: castle levels 1–2, 3–4, 5–6, then the realm phase.
const REWARD_SCALE: Array[float] = [1.0, 2.0, 4.0, 8.0]
const REALM_TIER := 3
## The last edicts are not given again at once.
const REMEMBERED := 5

enum Status { RUNNING, DONE, EXPIRED }

static var _all: Array[Dictionary] = []

var rng := RandomNumberGenerator.new()
## The edict shown: {"id", "amount", "progress", "last_turn", "reward": {resource: int}, "scrolls",
## "renown", "status"}, or {} for none. "ended_turn" once it ended: it stays for one more turn.
var active := {}
## The turn the next edict comes.
var next_turn := FIRST_TURN
var recent: Array[String] = []


static func all() -> Array[Dictionary]:
	if _all.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if parsed is Array:
			for entry: Dictionary in parsed:
				_all.append(entry)
	return _all


static func find(id: String) -> Dictionary:
	for entry in all():
		if entry.id == id:
			return entry
	return {}


static func tier(state: KingdomState) -> int:
	return REALM_TIER if state.realm.active else clampi((state.castle_level - 1) / 2, 0, REALM_TIER - 1)


func is_running() -> bool:
	return not active.is_empty() and int(active.status) == Status.RUNNING


func title() -> String:
	return String(find(active.id).title) if not active.is_empty() else ""


func text() -> String:
	return String(find(active.id).text).replace("{n}", str(int(active.amount))) if not active.is_empty() else ""


## Turns left, this one included.
func turns_left(turn: int) -> int:
	return maxi(0, int(active.get("last_turn", 0)) - turn + 1)


## Something happened in the kingdom (KingdomState.note_deed). Pays the edict it completes.
func note(state: KingdomState, kind: StringName, amount: int = 1) -> void:
	if not is_running():
		return
	var measure := String(find(active.id).measure)
	if measure == "held_turn" and kind == &"town_lost":
		active.progress = 0
		return
	if measure != String(kind) or amount <= 0:
		return
	active.progress = mini(int(active.amount), int(active.progress) + amount)
	if int(active.progress) >= int(active.amount):
		_complete(state)
	changed.emit()


func _complete(state: KingdomState) -> void:
	active.status = Status.DONE
	active["ended_turn"] = state.turn
	next_turn = state.turn + DONE_WAIT
	var ended := active.duplicate(true)
	state.scrolls += int(ended.scrolls)
	state.stockpile.add(reward_of(ended))
	completed.emit(ended)
	# After the news of the edict: this may raise the rank, which has its own.
	state.renown.add(int(ended.renown))


## The resources an edict pays, typed for the stockpile.
static func reward_of(edict: Dictionary) -> Dictionary[StringName, int]:
	var reward: Dictionary[StringName, int] = {}
	for resource_id in edict.get("reward", {}):
		reward[StringName(resource_id)] = int(edict.reward[resource_id])
	return reward


## At the start of `state.turn`: a turn held, the time that ran out, the next edict.
func end_turn(state: KingdomState) -> void:
	if is_running():
		if state.realm.active:
			note(state, &"held_turn")
		if is_running() and state.turn > int(active.last_turn):
			active.status = Status.EXPIRED
			active["ended_turn"] = state.turn
			next_turn = state.turn + EXPIRED_WAIT
		return
	if state.turn > int(active.get("ended_turn", 0)) + 1:
		active = {}
	if state.turn < next_turn:
		return
	active = {}
	if state.victory.lost or state.victory.is_over() or state.tutorial.is_active():
		return
	var choices := all().filter(func(entry: Dictionary) -> bool: return can_give(state, entry))
	var fresh := choices.filter(func(entry: Dictionary) -> bool: return not recent.has(entry.id))
	if not fresh.is_empty():
		choices = fresh
	if not choices.is_empty():
		give(state, choices[rng.randi_range(0, choices.size() - 1)])


func give(state: KingdomState, entry: Dictionary) -> void:
	var level := tier(state)
	var reward := {}
	for resource_id in entry.reward:
		reward[resource_id] = roundi(float(entry.reward[resource_id]) * REWARD_SCALE[level])
	active = {"id": entry.id, "amount": amount_for(state, entry), "progress": 0,
			"last_turn": state.turn + int(entry.turns) - 1, "reward": reward, "scrolls": int(entry.get("scrolls", 0)),
			"renown": int(entry.renown), "status": Status.RUNNING}
	recent.append(entry.id)
	if recent.size() > REMEMBERED:
		recent.pop_front()


static func amount_for(state: KingdomState, entry: Dictionary) -> int:
	return int(entry.amounts[mini(tier(state), entry.amounts.size() - 1)])


## Whether the kingdom can work on this goal now.
static func can_give(state: KingdomState, entry: Dictionary) -> bool:
	if entry.phase != "any" and (entry.phase == "realm") != state.realm.active:
		return false
	if not state.unlocks.allows_deed(entry.measure):
		return false
	var amount := amount_for(state, entry)
	match String(entry.measure):
		"built":
			return _free_building_slots(state) >= amount
		"upgraded":
			return _upgradable(state, int(entry.turns)) >= amount
		"castle":
			return state.check_castle_upgrade() == KingdomState.CastleResult.OK and state.castle_upgrade_turns() < int(entry.turns)
		"recruited":
			return state.get_squad_capacity() - state.army.count_squads() >= amount
		"battle_won", "kills":
			return _can_fight(state)
		"expeditions_cleared":
			return state.uprising.is_active()
		"items_forged":
			return state.forge_level() > 0 and state.equipment.forge_job.is_empty()
		"spars_won":
			return state.generals.generals.any(func(general: General) -> bool: return state.check_spar(general) == Spar.Result.OK)
		"memories_won":
			return state.advisors.advisors.any(func(advisor: Advisor) -> bool:
				return state.check_memory(advisor) == MemoryMatch.Result.OK)
		"officer_joined":
			return state.castle_turns == 0 and state.generals.candidates.any(func(officer: Officer) -> bool:
				return state.generals.has_room_for(officer))
		"trade", "gift":
			return _partners(state, Diplomacy.MIN_TRADE_TIER, false) > 0
		"agreement":
			return _partners(state, Diplomacy.MIN_TRADE_TIER, true) > 0
		"alliance":
			return state.diplomacy.clans.keys().any(func(id: StringName) -> bool:
				return state.alliances.check_alliance(id) == Alliances.AllianceResult.OK)
		"town_taken":
			return not state.realm.forces.is_empty() and _nations_at_war(state)
		"intercept_won":
			return not state.realm.forces.is_empty() and state.realm.armies.any(func(army: NationArmy) -> bool:
				return army.target >= 0 and state.realm.towns[army.target].owner == Realm.PLAYER)
		"held_turn":
			return not state.realm.captured_towns().is_empty() and _nations_at_war(state)
		"realm_treaty":
			return not RealmWar.live_nations(state.realm).is_empty() and not state.advisors.advisors.is_empty()
	return true


## Buildings the limits and the castle still allow.
static func _free_building_slots(state: KingdomState) -> int:
	var free := 0
	for id in state.buildings:
		var building := state.buildings[id]
		if building.required_castle_level <= state.castle_level and not building.is_wonder() and not building.merged:
			free += maxi(0, BuildRules.limit(building, state.castle_level) - BuildRules.count(state.board, building))
	return free


## Buildings whose next level only waits for resources or a builder and is done within `turns`.
static func _upgradable(state: KingdomState, turns: int) -> int:
	var count := 0
	for cell in state.board.get_all_cells():
		if cell.building_id != &"" and cell.building_origin == cell.coord \
				and state.check_building_upgrade(cell.coord) in [KingdomState.UpgradeResult.OK,
				KingdomState.UpgradeResult.CANNOT_AFFORD, KingdomState.UpgradeResult.NO_BUILDERS] \
				and state.building_upgrade_turns(cell.coord) < turns:
			count += 1
	return count


static func _can_fight(state: KingdomState) -> bool:
	if state.army.count_squads() == 0:
		return false
	if state.realm.active:
		return not state.realm.forces.is_empty() and _nations_at_war(state)
	return state.diplomacy.clans.keys().any(func(id: StringName) -> bool:
		return not state.diplomacy.clans[id].is_gone() and state.wars.at_war_with(id) and state.wars.has_path(id))


static func _nations_at_war(state: KingdomState) -> bool:
	return RealmWar.live_nations(state.realm).any(func(nation: Realm.Nation) -> bool:
		return state.realm.diplomacy.at_war(Realm.PLAYER, nation.id))


## Clans in reach that deal with us; `unsigned` = only those without a trade agreement.
static func _partners(state: KingdomState, min_tier: int, unsigned: bool) -> int:
	var count := 0
	for id in state.diplomacy.clans:
		if state.diplomacy.in_reach(id) and not state.wars.at_war_with(id) and state.diplomacy.get_tier(id) >= min_tier \
				and not (unsigned and state.diplomacy.get_agreement(id) != null):
			count += 1
	return count


func to_save() -> Dictionary:
	return {"active": active.duplicate(true), "next_turn": next_turn, "recent": recent.duplicate()}


## {} (saves from before M21c): the first edict comes at the end of the turn.
func load_save(data: Dictionary) -> void:
	active = data.get("active", {}).duplicate(true)
	# An edict that is no longer in the list.
	if not active.is_empty() and find(active.id).is_empty():
		active = {}
	next_turn = int(data.get("next_turn", FIRST_TURN))
	recent.clear()
	for id in data.get("recent", []):
		recent.append(String(id))
