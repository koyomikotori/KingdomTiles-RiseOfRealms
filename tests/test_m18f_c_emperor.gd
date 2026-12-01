extends "res://tests/test_suite.gd"
## M18f-c: crowned emperor once no independent nation is left, the realm's capital open to attack
## (losing it loses the game), the Thiên tử achievements and their rewards (GDD §40).

var terrains := TerrainLibrary.load_all()


func _state(seed_value: int = 3) -> KingdomState:
	var gen := PieceGenerator.new(PieceShapeLibrary.load_all(), terrains, 1)
	var state := KingdomState.new(BoardData.create_starting_board(12), PieceHand.new(gen), terrains,
			BuildingData.load_all(), UnitData.load_all(), seed_value)
	state.start()
	var ids: Array = state.diplomacy.clans.keys()
	for clan_id in ids.slice(0, ids.size() - 1):
		state.wars.fronts[clan_id].annexed = true
		state.diplomacy.clans[clan_id].annexed = true
	state.diplomacy.clans[ids.back()].alliance_turns = 99
	state.victory.check(state)
	state.start_realm()
	state.realm.ai_enabled = false
	state.realm.armies.clear()
	return state


## Every nation out of the war: the first one submitted, the others destroyed.
func _conquer_all(state: KingdomState) -> void:
	var nations := RealmWar.live_nations(state.realm)
	for i in nations.size():
		if i == 0:
			nations[i].submitted = true
		else:
			nations[i].destroyed = true


## A nation army of `soldiers` standing on a town next to our capital, now the nation's.
func _army_at_the_gates(state: KingdomState, soldiers: int) -> NationArmy:
	var realm := state.realm
	var nation := RealmWar.live_nations(realm)[0]
	var gate: int = RealmMap.neighbors(Realm.HOME_CAPITAL)[0]
	realm.towns[gate].owner = nation.id
	var army := RealmWar.raise_army(realm, state, nation)
	army.town = gate
	army.max_soldiers = soldiers
	army.soldiers = soldiers
	return army


# --- Crowning -----------------------------------------------------------------------------

func test_no_crowning_while_a_nation_stands() -> void:
	var state := _state()
	check_eq(state.victory.check(state), Victory.NO_PATH, "Nations still stand")
	var nations := RealmWar.live_nations(state.realm)
	for i in range(1, nations.size()):
		nations[i].destroyed = true
	check_eq(state.victory.check(state), Victory.NO_PATH, "One nation is left")
	check(not state.victory.emperor and not state.victory.is_over(), "Still playing")


func test_crowned_when_every_nation_is_destroyed_or_submitted() -> void:
	var state := _state()
	_conquer_all(state)
	check(Victory.can_crown(state), "No independent nation is left")
	check_eq(state.victory.check(state), Victory.Path.EMPEROR, "Crowned")
	check(state.victory.emperor and state.victory.is_over(), "The game is over")
	check_eq(state.victory.check(state), Victory.NO_PATH, "Reported once")
	check(not state.can_start_realm(), "Nothing to start any more")


func test_crowning_needs_the_realm_phase() -> void:
	var state := _state()
	state.realm.active = false
	_conquer_all(state)
	check(not Victory.can_crown(state), "Only in the realm phase")


func test_crowned_flag_is_saved() -> void:
	var state := _state()
	_conquer_all(state)
	state.victory.check(state)
	var loaded := Victory.new()
	loaded.load_save(state.victory.to_save())
	check(loaded.emperor, "Saved and loaded")
	var old := state.victory.to_save()
	old.erase("emperor")
	loaded.load_save(old)
	check(not loaded.emperor, "Older saves: not crowned")
	check_eq(state.save_summary().get("emperor"), true, "The save slot shows it")
	check(SaveSlotWindow.describe({"turn": 3, "cells": 9, "soldiers": 50, "saved_at": 0, "emperor": true})
			.begins_with("Hoàng đế · Lượt 3"), "Slot line starts with Hoàng đế")


func test_emperor_title() -> void:
	var ruler := Ruler.from_preset(0)
	check_eq(EndGameWindow.emperor_title(ruler), "Hoàng đế", "The default name is left out")
	ruler.name = "Minh"
	check_eq(EndGameWindow.emperor_title(ruler), "Hoàng đế Minh", "With the ruler's name")


# --- The capital --------------------------------------------------------------------------

func test_nations_may_strike_our_capital() -> void:
	var state := _state()
	var army := _army_at_the_gates(state, 100000)
	# Only the capital is left to strike from the gate.
	for id in RealmMap.neighbors(army.town):
		if id != Realm.HOME_CAPITAL:
			state.realm.towns[id].owner = army.nation
	check_eq(RealmWar.pick_target(state.realm, state, army), Realm.HOME_CAPITAL, "Our capital is a target")
	var other := _state()
	var small := _army_at_the_gates(other, 50)
	check_eq(RealmWar.pick_target(other.realm, other, small), -1, "Too weak for the walls")


func test_capital_defense_counts_home_squads_and_strong_walls() -> void:
	var state := _state()
	var realm := state.realm
	var capital := realm.towns[Realm.HOME_CAPITAL]
	check_eq(Realm.wall_defense(capital), Realm.HOME_WALL_DEFENSE, "The strongest walls")
	var before := RealmWar.defense_of(realm, capital, state)
	state.army.add_squad(&"swordsman", 100)
	var after := RealmWar.defense_of(realm, capital, state)
	check(is_equal_approx(after - before, 100 * (1.0 + Realm.HOME_WALL_DEFENSE)), "A squad at home defends it")
	var side := realm.town_defenders(state, capital)
	var guards := 0
	for unit in side.units:
		if unit.squad != null:
			guards += unit.start_soldiers
			check(unit.morale >= unit.data.morale + Realm.HOME_WALL_MORALE - 0.01, "Walls raise morale")
	check_eq(guards, Realm.home_squads(state).reduce(func(sum: int, squad: Army.Squad) -> int: return sum + squad.soldiers, 0),
			"Every squad at home is on the walls")
	var force_squad: Army.Squad = state.army.squads.back()
	force_squad.away = true
	check(not Realm.home_squads(state).has(force_squad), "A squad away does not guard")


func test_losing_the_capital_loses_the_game() -> void:
	var state := _state()
	for squad in state.army.squads.duplicate():
		squad.away = true
	var army := _army_at_the_gates(state, 100000)
	state.realm.pending_attacks.append({"town": Realm.HOME_CAPITAL, "armies": [army.id]})
	var simulator := state.start_enemy_attack()
	check(simulator != null, "The attack is fought")
	while not simulator.finished:
		simulator.step()
	var result := state.finish_enemy_attack(simulator.record)
	check(not result.won, "The capital falls")
	check(state.victory.lost and state.victory.is_over(), "The game is lost")
	check_eq(state.victory.check(state), Victory.NO_PATH, "No crowning after a defeat")


func test_capital_threat_is_in_the_news() -> void:
	var state := _state()
	var army := _army_at_the_gates(state, 100000)
	var report := {"realm": {"threats": [{"army": army.id, "town": Realm.HOME_CAPITAL}]}}
	var news := ImportantNews.build(state, report)
	var titles := news.map(func(item: Dictionary) -> String: return item.title)
	check(titles.has("Kinh đô bị đe dọa"), "Warned")


# --- Achievements -------------------------------------------------------------------------

func test_emperor_achievements() -> void:
	var state := _state()
	check_eq(Achievements.measure(&"emperor", state), 0, "Not yet")
	_conquer_all(state)
	state.victory.check(state)
	check_eq(Achievements.measure(&"emperor", state), 1, "Crowned")
	check_eq(Achievements.measure(&"emperor_difficulty", state), state.difficulty + 1, "By difficulty")
	var entry := Achievements.find(&"emperor")
	check(not entry.is_empty(), "Thiên tử exists")
	check_eq(Achievements.reward_text(entry), "Màu quân: Hoàng kim · Chúa công: Hoàng đế", "Color and ruler")
	check_eq(int(entry.reward.ruler), Ruler.PRESETS.size() - 1, "Opens the emperor preset")
	check(not Achievements.find(&"emperor_legend").is_empty(), "Thiên cổ nhất đế exists")
