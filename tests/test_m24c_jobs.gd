extends "res://tests/test_suite.gd"
## M24c (GDD §50c): one job per general per turn.

var terrains := TerrainLibrary.load_all()


func _state() -> KingdomState:
	var gen := PieceGenerator.new(PieceShapeLibrary.load_all(), terrains, 1)
	var state := KingdomState.new(BoardData.create_starting_board(12), PieceHand.new(gen), terrains,
			BuildingData.load_all(), UnitData.load_all(), 3)
	state.start()
	state.stockpile.add({&"food": 900, &"wood": 900, &"stone": 900})
	return state


func _general(state: KingdomState, command: int = 0) -> General:
	var general := state.generals.generate(3)
	general.command = command
	state.generals.add(general)
	return general


func test_train_gives_the_corps_xp() -> void:
	var state := _state()
	var general := _general(state, 5)
	state.army.add_squad(&"swordsman", 20)
	var squad: Army.Squad = state.army.squads.back()
	state.army.assign(squad, general)
	state.army.add_squad(&"spearman", 20)
	var other: Army.Squad = state.army.squads.back()
	state.set_job(general, GeneralJobs.TRAIN)
	var report := state._do_jobs()
	check(is_equal_approx(squad.xp, 25.0), "15 + 2 × 5 Thống suất")
	check_eq(other.xp, 0.0, "The garrison is not trained")
	check_eq(report.trained, 1, "One squad trained")


func test_levy_adds_reserve_past_the_cap() -> void:
	KingdomState.reserve_on = true
	var state := _state()
	var general := _general(state, 3)
	state.reserve = state.reserve_cap()
	state.set_job(general, GeneralJobs.LEVY)
	state._do_jobs()
	check_eq(state.reserve, state.reserve_cap() + 8, "5 + 3, past the cap")
	KingdomState.reserve_on = false


func test_patrol_defense_and_order() -> void:
	var state := _state()
	check_eq(state.patrol_defense(), 0.0, "Nobody patrols")
	state.castle_level = 3
	for i in 4:
		state.set_job(_general(state), GeneralJobs.PATROL)
	check(is_equal_approx(state.patrol_defense(), 0.3), "Capped at 30%")
	check_eq(state.patrol_order(), 6, "Order capped at 6")
	var side := state.create_kingdom_side(&"", true)
	var plain := state.create_kingdom_side(&"", false)
	check(side.units[0].defense_mult > plain.units[0].defense_mult, "Home defense is stronger")


func test_rest_heals_wounds() -> void:
	var state := _state()
	var general := _general(state)
	general.wounded_turns = 3
	check(state._do_jobs().rested.has(general), "A wounded general rests")
	state.end_turn()
	check_eq(general.wounded_turns, 1, "Two turns healed in one")
	var worker := _general(state)
	worker.wounded_turns = 3
	state.set_job(worker, GeneralJobs.TRAIN)
	check(not state.working_generals(GeneralJobs.TRAIN).has(worker), "Wounded generals do not work")


func test_one_battle_a_turn() -> void:
	var state := _state()
	var general := _general(state)
	check(state.general_free(general), "Free at first")
	general.busy_turn = state.turn
	check(not state.general_free(general), "Busy after a battle")
	check(not state.party_ready([general]), "Cannot attack again")
	check_eq(state.check_spar(general), Spar.Result.BUSY, "No spar either")
	state.set_job(general, GeneralJobs.TRAIN)
	check(not state.working_generals(GeneralJobs.TRAIN).has(general), "Skips the home job")
	state.turn += 1
	check(state.general_free(general), "Free again next turn")


func test_job_is_saved_and_idle_reminder() -> void:
	var state := _state()
	var general := _general(state)
	check_eq(EndTurnReminder.idle_generals(state).size(), 1, "A resting general is reminded")
	state.set_job(general, GeneralJobs.LEVY)
	check(EndTurnReminder.idle_generals(state).is_empty(), "Not once they work")
	general.busy_turn = 4
	var copy := _state()
	copy.load_save(state.to_save())
	var loaded: General = copy.generals.generals.back()
	check_eq(loaded.job, GeneralJobs.LEVY, "Job saved")
	check_eq(loaded.busy_turn, 4, "Busy turn saved")
