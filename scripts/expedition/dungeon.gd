class_name Dungeon
extends Expedition
## A trip into a dungeon on our land (M23c, GDD §49c): at most one general and MAX_TEAM squads, floor
## after floor within one turn. Depth and waves per floor follow the castle level like an expedition's
## stages, but there are more of both, and every floor down is harder. After a floor each squad gets
## back only HEAL_SHARE of its full size, and the player goes deeper or takes the loot home. A lost battle costs all the loot, half of every squad left
## and a wounded general; nobody dies, in a duel with a challenger (Expedition.roll_challenge, before
## a floor) neither. Units killed to the last soldier are gone either way.

const MAX_TEAM := 5
const FLOORS_BY_CASTLE: Array[int] = [2, 3, 4, 5, 6, 7]
const WAVES_BY_CASTLE: Array[int] = [2, 2, 3, 3, 4, 4]
const HEAL_SHARE := 0.25
## Every bandit unit is this much larger per floor down.
const SIZE_PER_FLOOR := 0.07
const FLOOR_RESOURCES := 14
const FLOOR_RARE := 5
## Chance of an item on each floor; the last floor always has one.
const ITEM_CHANCE: Array[float] = [0.25, 0.4, 0.55, 0.7, 0.85, 1.0]
const TEAM_NAME := "Đội thám hiểm"
const BANDITS_NAME := "Cướp hầm ngục"

var coord := Vector2i.ZERO


static func floors_for(castle_level: int) -> int:
	return FLOORS_BY_CASTLE[clampi(castle_level, 1, FLOORS_BY_CASTLE.size()) - 1]


static func waves_for(castle_level: int) -> int:
	return WAVES_BY_CASTLE[clampi(castle_level, 1, WAVES_BY_CASTLE.size()) - 1]


## What floor `index` holds, before items.
static func floor_loot(index: int, castle_level: int) -> Dictionary[StringName, int]:
	var loot: Dictionary[StringName, int] = {}
	var scale := (index + 1) * (1.0 + MapFinds.PER_CASTLE_LEVEL * (castle_level - 1))
	for resource_id in MapFinds.BASIC:
		loot[resource_id] = roundi(FLOOR_RESOURCES * scale)
	if index > 0:
		for resource_id in MapFinds.RARE:
			loot[resource_id] = roundi(FLOOR_RARE * scale / 2.0)
	return loot


func _roll_field(_state: KingdomState) -> Array[int]:
	return [BattleField.Terrain.PLAIN, BattleField.Weather.SUNNY]


## Fights the next floor. The report has run_stage's keys plus "dungeon" and "loot" (all so far).
func run_floor(state: KingdomState, random: RandomNumberGenerator, accept: bool = false) -> Dictionary:
	var battles: Array[BattleRecord] = []
	var duel := _face_challenger(state, random, accept, battles)
	if duel.get("index", -1) >= 0:
		Generals.record_battle(general, battles[0], BattleRecord.ATTACKER)
	var waves := 0
	var lost: Array[StringName] = []
	var won := true
	var boss := ""
	for wave in ambushes:
		var is_boss := stage == stages - 1 and wave == ambushes - 1
		var team := _team_side(state)
		var enemy := _enemy_side(state, random, is_boss)
		team.display_name = TEAM_NAME
		enemy.display_name = BANDITS_NAME
		_change_morale(team, duel.get("team_morale", 0))
		_change_morale(enemy, duel.get("rebel_morale", 0))
		if is_boss:
			boss = enemy.general_name
		var record := BattleSimulator.simulate(team, enemy, random.randi())
		battles.append(record)
		waves += 1
		won = record.winner == BattleRecord.ATTACKER
		lost.append_array(_take_losses(state, record, won))
		if general != null and general.wounded_turns == 0:
			Generals.record_battle(general, record, BattleRecord.ATTACKER)
		if won:
			wins += 1
		if not won or squads.is_empty():
			break
	# Every squad left may fall even in a won battle: then the way down ends there.
	won = won and waves == ambushes
	var report := {"dungeon": true, "stage": stage, "stages": stages, "waves": ambushes, "battles": battles, "boss": boss, "won": won,
			"lost_squads": lost, "general_fate": duel.get("fate", &"none"), "advisor_fate": &"none", "duel": duel,
			"team_morale": duel.get("team_morale", 0), "rebel_morale": duel.get("rebel_morale", 0)}
	if won:
		Economy.add_into(resources, floor_loot(stage, state.castle_level))
		if boss != "" or random.randf() < ITEM_CHANCE[mini(stage, ITEM_CHANCE.size() - 1)]:
			var item := state.equipment.create_random(state.equipment.roll(STAGE_ITEM_ODDS[mini(stage, STAGE_ITEM_ODDS.size() - 1)]))
			if item != null:
				items.append(item)
		stage += 1
		if stage < stages:
			report["healed"] = _rest(state)
	else:
		failed = true
		if general != null:
			general.wounded_turns = Generals.wound_turns(general)
			report.general_fate = &"wounded"
	if general != null:
		Loyalty.after_battle(general, won, not won)
	report["finished"] = is_over() or squads.is_empty()
	report["loot"] = {"resources": resources.duplicate(), "items": items.duplicate()}
	return report


func _lose_duel(_state: KingdomState) -> bool:
	general.wounded_turns = Generals.wound_turns(general)
	return false


## Between floors: returns how many soldiers came back.
func _rest(state: KingdomState) -> int:
	var healed := 0
	for squad in squads:
		var full := state.units[squad.unit_id].squad_size
		var gain := mini(ceili(full * HEAL_SHARE), maxi(0, full - squad.soldiers))
		squad.soldiers += gain
		healed += gain
	return healed


func _enemy_soldiers(state: KingdomState, data: UnitData) -> int:
	return roundi(super(state, data) * (1.0 + SIZE_PER_FLOOR * stage))


func _take_losses(state: KingdomState, record: BattleRecord, won: bool) -> Array[StringName]:
	var lost: Array[StringName] = []
	for unit in record.sides[BattleRecord.ATTACKER].units:
		var squad := unit.squad
		if squad == null or not squads.has(squad):
			continue
		if not won:
			squad.soldiers = maxi(1, ceili(unit.start_soldiers / 2.0))
		elif unit.alive() > 0:
			squad.soldiers = unit.alive()
		else:
			lost.append(squad.unit_id)
			squads.erase(squad)
			state.army.remove_squad(squad)
	return lost


func is_cleared() -> bool:
	return not failed and stage >= stages


## Brings everyone home; a lost trip brings nothing but experience.
func finish(state: KingdomState) -> Dictionary:
	if failed:
		resources.clear()
		for item in items:
			if item.legendary_id != &"":
				state.equipment.found_legendaries.erase(item.legendary_id)
		items.clear()
	return super(state)


func _scrolls() -> int:
	return 1 if is_cleared() else 0
