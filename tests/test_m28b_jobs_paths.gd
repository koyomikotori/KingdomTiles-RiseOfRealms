extends "res://tests/test_suite.gd"
## M28b (GDD §54d): the jobs of one-of-a-kind buildings, the ways others go from level 3 on, and
## which buildings the map lights up.

const PLENTY: Dictionary[StringName, int] = {&"food": 9000, &"wood": 9000, &"stone": 9000, &"ore": 9000,
		&"hardwood": 9000, &"horses": 9000}
const AT := Vector2i.ZERO

var terrains := TerrainLibrary.load_all()


func _state() -> KingdomState:
	KingdomState.instant_construction = true
	var gen := PieceGenerator.new(PieceShapeLibrary.load_all(), terrains, 1)
	var state := KingdomState.new(BoardData.create_starting_board(20), PieceHand.new(gen), terrains,
			BuildingData.load_all(), UnitData.load_all(), 3)
	state.start()
	state.castle_level = 6
	state.stockpile.add(PLENTY)
	return state


func _build(state: KingdomState, id: StringName, at: Vector2i = AT, level: int = 1) -> void:
	state.board.set_land(at, &"grass", false)
	check_eq(state.build(id, at), BuildRules.Result.OK, "Build %s" % id)
	state.board.set_building_level(at, level)


func _general(state: KingdomState) -> General:
	var general: General = state.generals.candidates.filter(func(officer: Officer) -> bool: return officer is General)[0]
	state.generals.generals.append(general)
	return general


func test_paths_are_chosen_once_from_level_three() -> void:
	var state := _state()
	_build(state, &"market", AT, 2)
	check(not state.can_choose_path(AT), "Not at level 2")
	state.board.set_building_level(AT, 3)
	check(state.can_choose_path(AT), "At level 3")
	check(not state.choose_path(AT, 3), "Only two ways")
	var before := state.building_effect(&"trade_capacity")
	check(state.choose_path(AT, 1), "Chosen")
	check_eq(state.building_effect(&"trade_capacity"), before + 10.0, "Chợ phiên trades more")
	check(not state.choose_path(AT, 2), "For good")
	state.board.set_land(Vector2i(2, 0), &"grass", false)
	check_eq(state.move_building(AT, Vector2i(2, 0)), BuildRules.Result.OK, "Moved")
	check_eq(state.board.get_building_path(Vector2i(2, 0)), 1, "Keeps its way")
	check_eq(BoardData.from_save(state.board.to_save()).get_building_path(Vector2i(2, 0)), 1, "Saved")
	state.demolish(Vector2i(2, 0))
	_build(state, &"market", Vector2i(2, 0), 3)
	check(state.can_choose_path(Vector2i(2, 0)), "A new one chooses again")


func test_every_path_does_something() -> void:
	var data := BuildingData.load_all()
	for id: StringName in [&"market", &"granary", &"watchtower", &"barracks"]:
		check_eq(data[id].path_names.size(), 2, "%s has two ways" % id)
		for path in [1, 2]:
			check_eq(data[id].path_lines(path).size(), data[id].path_effects[path - 1].size(), "%s %d: every effect has its text" % [id, path])
	for id: StringName in [&"farm", &"mine", &"temple", &"forge"]:
		check(not data[id].has_paths(), "%s has none" % id)


func test_granary_and_watchtower_paths() -> void:
	var state := _state()
	_build(state, &"granary", AT, 3)
	_build(state, &"watchtower", Vector2i(2, 0), 3)
	var target := state.population.target(state)
	var chance := state.building_effect(&"raid_chance")
	check(is_equal_approx(chance, 0.06), "4% and 1% a level")
	check(is_equal_approx(state.building_effect(&"food_upkeep_cut"), 0.04), "2% and 1% a level")
	state.choose_path(AT, 1)
	state.choose_path(Vector2i(2, 0), 2)
	check_eq(state.population.target(state), target + 5, "+3 and +2 order")
	check(is_equal_approx(state.building_effect(&"raid_chance"), chance + 0.01), "Fewer raids")
	check(is_equal_approx(state.building_effect(&"raid_size"), 0.05), "Smaller ones")


func test_barracks_paths() -> void:
	KingdomState.reserve_on = true
	var state := _state()
	_build(state, &"barracks", AT, 3)
	_build(state, &"barracks", Vector2i(2, 0), 3)
	var training := state.reserve_training()
	state.choose_path(AT, 1)
	check_eq(state.reserve_training(), training + 3, "3 more recruits")
	var drill := state.training_xp()
	state.choose_path(Vector2i(2, 0), 2)
	check(is_equal_approx(state.training_xp(), drill * 1.25), "Squads train 25% faster")
	KingdomState.reserve_on = false


func test_night_markets_bring_the_merchant_sooner() -> void:
	var state := _state()
	check_eq(state.black_market.interval(), 8, "8 turns")
	for i in 4:
		var at := Vector2i(i * 2, 0)
		_build(state, &"market", at, 3)
		state.choose_path(at, 2)
	check_eq(state.black_market.interval(), 5, "3 turns sooner at most")
	check(is_equal_approx(state.black_market.discount, 0.15), "15% off at most")
	check(not state.black_market.is_due(4) and state.black_market.is_due(5), "First on turn 5")
	var old := BlackMarket.new()
	old.load_save({}, 21)
	check_eq(old.last_visit, 16, "Old saves keep their rhythm")


func test_healing() -> void:
	var state := _state()
	_build(state, &"infirmary")
	var general := _general(state)
	check_eq(state.jobs.check_heal(state, general), BuildingJobs.Result.NO_TARGET, "Not hurt")
	general.wounded_turns = 3
	check(state.jobs.waiting(state).has(AT), "Lit up")
	var food := state.stockpile.get_amount(&"food")
	check_eq(state.jobs.heal(state, general), BuildingJobs.Result.OK, "Healed")
	check(general.is_ready(), "Ready to fight")
	check_eq(state.stockpile.get_amount(&"food"), food - 45, "15 a turn left")
	general.wounded_turns = 1
	check_eq(state.jobs.heal(state, general), BuildingJobs.Result.RESTING, "Rests")
	check(not state.jobs.waiting(state).has(AT), "Not lit while resting")
	state.turn += 5
	check_eq(state.jobs.check_heal(state, general), BuildingJobs.Result.OK, "5 turns later")


func test_rites() -> void:
	var state := _state()
	_build(state, &"temple")
	check_eq(state.jobs.hold_rite(state, &"harvest"), BuildingJobs.Result.OK, "Held")
	check_eq(state.jobs.value(&"farm"), 0.2, "More food")
	check_eq(state.jobs.hold_rite(state, &"peace"), BuildingJobs.Result.RESTING, "One at a time")
	state.jobs.end_turn(state)
	state.jobs.end_turn(state)
	var saved := BuildingJobs.new()
	saved.load_save(state.jobs.to_save())
	check_eq([saved.rite, saved.rite_turns, saved.ready_on], [&"harvest", 1, state.jobs.ready_on], "Saved")
	state.jobs.end_turn(state)
	check_eq(state.jobs.value(&"farm"), 0.0, "Over after 3 turns")
	state.turn += 8
	state.board.set_building_level(AT, 4)
	var morale := state.modifier(&"morale")
	state.jobs.hold_rite(state, &"peace")
	check_eq(state.modifier(&"morale"), morale + 3.0, "Morale")
	check_eq(state.jobs.rest_left(state, &"temple"), 7, "One turn sooner from level 4")


func test_harvest_rite_shows_in_the_income() -> void:
	var state := _state()
	state.board.set_land(AT, &"farmland", false)
	check_eq(state.build(&"farm", AT), BuildRules.Result.OK, "Farm")
	_build(state, &"temple", Vector2i(3, 0))
	state.stockpile.add(PLENTY)
	var before: int = state.get_turn_yield()[&"food"]
	var made: int = Economy.buildings_yield(state.board, state.buildings)[&"food"]
	state.jobs.hold_rite(state, &"harvest")
	check_eq(state.get_turn_yield()[&"food"], before + roundi(made * 0.2), "+20%")
	var sources: Array = state.get_income_breakdown()[&"food"].map(func(entry: Dictionary) -> StringName: return entry.source)
	check(sources.has(&"rite_yield"), "Its own line")


func test_trial() -> void:
	var state := _state()
	_build(state, &"magistrate")
	var target := state.population.target(state)
	check_eq(state.jobs.hold_trial(state), BuildingJobs.Result.OK, "Held")
	check_eq(state.population.target(state), mini(100, target + 10), "+10")
	check_eq(state.jobs.hold_trial(state), BuildingJobs.Result.RESTING, "Rests")


func test_teaching() -> void:
	var state := _state()
	_build(state, &"academy", AT, 2)
	var general := _general(state)
	general.stars = 6
	check_eq(state.jobs.teach(state, general), BuildingJobs.Result.OK, "Goes to study")
	check(general.away and not state.general_free(general), "Busy")
	check(general.away_text().contains("Học quán"), "Says where")
	var copy := General.new()
	copy._officer_load(general._officer_save())
	check_eq([copy.study_turns, copy.study_xp, copy.away], [3, 90, true], "Saved")
	var before := general.level * 1000 + general.xp
	for i in 3:
		check(general.away, "Still there")
		state.jobs.end_turn(state)
	check(not general.away and general.study_turns == 0, "Back")
	check(general.level * 1000 + general.xp > before, "Wiser")


func test_only_useful_buildings_light_up() -> void:
	var state := _state()
	_build(state, &"infirmary")
	_build(state, &"forge", Vector2i(2, 0))
	_build(state, &"barracks", Vector2i(4, 0), 3)
	var lit := state.jobs.waiting(state)
	check(not lit.has(AT), "Nobody is hurt")
	check_eq(lit.get(Vector2i(2, 0)), false, "The forge is free: a job")
	check_eq(lit.get(Vector2i(4, 0)), true, "A way to choose")
	state.start_forge(&"general", &"weapon", 0)
	state.choose_path(Vector2i(4, 0), 1)
	lit = state.jobs.waiting(state)
	check(lit.is_empty(), "Both busy or settled")
