extends "res://tests/test_suite.gd"
## M18h end-of-game statistics (GDD §41): counters, battles, the charts' history, the best general,
## old saves showing "—", and the rows of the statistics window.

var terrains := TerrainLibrary.load_all()


func _state(seed_value: int = 3) -> KingdomState:
	var gen := PieceGenerator.new(PieceShapeLibrary.load_all(), terrains, 1)
	var state := KingdomState.new(BoardData.create_starting_board(12), PieceHand.new(gen), terrains,
			BuildingData.load_all(), UnitData.load_all(), seed_value)
	state.start()
	return state


func _rich(state: KingdomState) -> void:
	state.stockpile.add({&"food": 9000, &"wood": 9000, &"stone": 9000, &"ore": 9000, &"hardwood": 9000, &"horses": 9000})


## A bandit raid on `state`'s army, fought to the end.
func _raid(state: KingdomState) -> BattleRecord:
	var bandits := RaidSystem.create_bandit_side(state.raid, state.enemy_units, 10, state.rng, 1.0)
	var simulator := BattleSimulator.new(bandits, state.create_kingdom_side(&""), 7)
	while not simulator.finished:
		simulator.step()
	return simulator.record


func test_history_is_sampled_every_turn() -> void:
	var state := _state()
	check_eq(state.game_stats.turns, [1] as Array[int], "A point at the start")
	state.end_turn()
	state.end_turn()
	check_eq(state.game_stats.turns, [1, 2, 3] as Array[int], "One more each turn")
	check_eq(state.game_stats.history.land.back(), state.board.count_owned_cells(), "Land")
	check_eq(state.game_stats.history.soldiers.size(), 3, "Every series as long as the turns")
	state.sample_history()
	check_eq(state.game_stats.turns.size(), 3, "Sampling the same turn again replaces the point")


func test_resources_in_and_out() -> void:
	var state := _state()
	state.stockpile.add({&"wood": 30})
	state.stockpile.spend({&"wood": 12})
	check_eq(state.game_stats.earned[&"wood"], 30, "Earned")
	check_eq(state.game_stats.spent[&"wood"], 12, "Spent")
	check(not state.stockpile.spend({&"wood": 999}), "Cannot pay")
	check_eq(state.game_stats.spent[&"wood"], 12, "A failed payment is not counted")


func test_counters_of_actions() -> void:
	var state := _state()
	_rich(state)
	var at := Vector2i(4, 4)
	state.board.set_land(at, &"grass", false)
	check_eq(state.build(&"barracks", at), BuildRules.Result.OK, "Built")
	check(state.build(&"barracks", at) != BuildRules.Result.OK, "Not twice on one cell")
	check_eq(state.game_stats.value("buildings_built"), 1, "One building")
	state.recruit_many(&"swordsman", 2)
	check_eq(state.game_stats.value("squads_recruited"), 2, "Two squads")
	state.generals.add(state.generals.generate(2))
	state.advisors.add(state.advisors.generate(2))
	check_eq(state.game_stats.value("generals_joined"), 1, "A general")
	check_eq(state.game_stats.value("advisors_joined"), 1, "An advisor")
	var placed := false
	for y in range(-2, 14):
		for x in range(-2, 14):
			if not placed and state.place_piece(0, Vector2i(x, y)) == PlacementRules.Result.OK:
				placed = true
	check(placed, "A piece went down somewhere")
	check_eq(state.game_stats.value("pieces_placed"), 1, "Counted once")


func test_battles_and_the_general_record() -> void:
	var state := _state()
	state.give_starting_army()
	var general := state.generals.generate(3)
	state.generals.add(general)
	var record := _raid(state)
	state.finish_raid(record)
	check_eq(state.stats.battles_won + state.stats.battles_lost, 1, "The battle counted for the achievements")
	check_eq(state.game_stats.value("enemy_killed"), GameStats.soldiers_down(record, BattleRecord.ATTACKER), "Enemy dead")
	check_eq(state.game_stats.value("soldiers_lost"), BattleOutcome.soldiers_lost(record, BattleRecord.DEFENDER), "Ours lost")
	check(state.game_stats.value("biggest_battle") > 0, "Biggest battle")
	if state.generals.generals.has(general):
		check_eq(general.battles_led, 1, "The commander led it")
		check_eq(general.battles_won, 1 if record.winner == BattleRecord.DEFENDER else 0, "Won or not")
		check_eq(general.kills, GameStats.soldiers_down(record, BattleRecord.ATTACKER), "Kills of the side")
	var saved := General.from_save(general.to_save())
	check_eq(saved.battles_led, general.battles_led, "Saved with the general")


func test_best_general_counts_the_ones_who_left() -> void:
	var state := _state()
	check(state.game_stats.best_general(state.generals.generals) == null, "No battles, no best")
	var hero := state.generals.generate(4)
	var other := state.generals.generate(2)
	state.generals.add(hero)
	state.generals.add(other)
	hero.battles_won = 5
	hero.kills = 100
	other.battles_won = 5
	other.kills = 40
	check_eq(state.game_stats.best_general(state.generals.generals), hero, "More kills breaks the tie")
	state.generals.dismiss(hero)
	var best := state.game_stats.best_general(state.generals.generals)
	check_eq(best.name, hero.name, "Remembered after leaving")
	check_eq(best.kills, 100, "With the record")


func test_save_and_old_saves() -> void:
	var state := _state()
	_rich(state)
	state.recruit(&"swordsman")
	state.end_turn()
	var data := state.to_save()
	var copy := _state(4)
	copy.load_save(data)
	check_eq(copy.game_stats.to_save(), state.game_stats.to_save(), "Read back")
	check(copy.game_stats.complete, "Complete")
	data.erase("game_stats")
	var old := _state(5)
	old.load_save(data)
	check(not old.game_stats.complete, "An old save")
	check_eq(old.game_stats.value("squads_recruited"), GameStats.UNKNOWN, "Unknown counters")
	check(old.game_stats.turns.is_empty(), "No charts yet")
	var rows := StatsWindow.military_rows(old)
	var missing := rows.filter(func(row: Array) -> bool: return row[1] == StatsWindow.MISSING)
	check(missing.size() >= 3, "Shown as —")
	check(StatsWindow.resource_rows(old).all(func(row: Array) -> bool: return row[1] == StatsWindow.MISSING), "Resources too")
	check(old.game_stats.best_general(old.generals.generals) == null or not old.game_stats.complete, "No best for old saves")
	old.sample_history()
	check_eq(old.game_stats.turns.size(), 1, "The charts start from the load")


func test_window_rows() -> void:
	check_eq(StatsWindow.number(1234567), "1.234.567", "Grouped digits")
	check_eq(StatsWindow.number(12), "12", "Small")
	check_eq(StatsWindow.number(GameStats.UNKNOWN), StatsWindow.MISSING, "Unknown")
	var state := _state()
	state.stockpile.add({&"food": 5})
	check(StatsWindow.resource_rows(state).size() >= 1, "Food listed")
	check_eq(StatsWindow.realm_rows(state).size(), 6, "No realm rows before the realm phase")
	check(StatsWindow.economy_rows(state).size() == 4 and StatsWindow.officer_rows(state).size() == 6, "Other tabs")
	check_eq(LineChart.short_number(25000), "25k", "Short axis numbers")
