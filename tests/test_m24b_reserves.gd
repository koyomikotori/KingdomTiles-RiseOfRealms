extends "res://tests/test_suite.gd"
## M24b (GDD §50b): barracks train a reserve that fills squads and new recruits.

var terrains := TerrainLibrary.load_all()


func _state(people: bool = false) -> KingdomState:
	KingdomState.reserve_on = true
	KingdomState.population_on = people
	var gen := PieceGenerator.new(PieceShapeLibrary.load_all(), terrains, 1)
	var state := KingdomState.new(BoardData.create_starting_board(12), PieceHand.new(gen), terrains,
			BuildingData.load_all(), UnitData.load_all(), 3)
	state.start()
	state.stockpile.add({&"food": 900, &"wood": 900, &"stone": 900})
	return state


func _done() -> void:
	KingdomState.reserve_on = false
	KingdomState.population_on = false


func _barracks(state: KingdomState, level: int) -> void:
	check_eq(state.build(&"barracks", Vector2i(4, 4)), BuildRules.Result.OK, "Barracks built")
	state.board.set_building_level(Vector2i(4, 4), level)


func _squad(state: KingdomState, unit_id: StringName, soldiers: int) -> Army.Squad:
	state.army.add_squad(unit_id, soldiers)
	return state.army.squads.back()


func test_cap_and_training() -> void:
	var state := _state()
	check_eq(state.reserve_cap(), 20, "Castle 1, no barracks: 20")
	check_eq(state.reserve_training(), 0, "No barracks trains nobody")
	_barracks(state, 2)
	check_eq(state.reserve_cap(), 40, "+10 a barracks level")
	check_eq(state.reserve_training(), 8, "4 + 2 × level")
	_done()


func test_refill_weakest_first() -> void:
	var state := _state()
	for squad in state.army.squads.duplicate():
		state.army.remove_squad(squad)
	var weak := _squad(state, &"swordsman", 5)
	var almost := _squad(state, &"spearman", 18)
	state.reserve = 12
	state._replenish()
	check_eq(weak.soldiers, 17, "The weakest squad is filled first")
	check_eq(almost.soldiers, 18, "Nothing left for the next")
	check_eq(state.reserve, 0, "The reserve is spent")
	_done()


func test_away_squads_are_not_filled() -> void:
	var state := _state()
	for squad in state.army.squads.duplicate():
		state.army.remove_squad(squad)
	var away := _squad(state, &"swordsman", 5)
	away.away = true
	state.reserve = 20
	state._replenish()
	check_eq(away.soldiers, 5, "Away squads wait")
	check_eq(state.reserve, 20, "Reserve kept")
	_done()


func test_training_takes_people_up_to_the_cap() -> void:
	var state := _state(true)
	_barracks(state, 1)
	state.population.people = state.population.kept(state) + 3
	state.reserve = 0
	check_eq(state._train_reserve(), 3, "Only as many as can be spared (M29a)")
	state.population.people = 100
	state.reserve = 28
	check_eq(state._train_reserve(), 2, "Stops at the cap of 30")
	_done()


func test_recruit_takes_reserve_then_people() -> void:
	var state := _state(true)
	_barracks(state, 1)
	var size: int = state.units[&"swordsman"].squad_size
	state.reserve = size - 4
	state.population.people = 4
	check_eq(state.check_recruit(&"swordsman"), RecruitmentRules.Result.OK, "Reserve + people are enough")
	state.recruit(&"swordsman")
	check_eq(state.reserve, 0, "Reserve used first")
	check_eq(state.population.people, 0, "The rest from the people")
	_done()


func test_disband_goes_back_to_reserve() -> void:
	var state := _state()
	var squad := _squad(state, &"swordsman", 15)
	state.reserve = 10
	state.disband(squad)
	check_eq(state.reserve, 20, "Back to the reserve up to the cap")
	_done()


func test_reserve_is_free_and_saved() -> void:
	var state := _state()
	var upkeep := state.get_army_upkeep()
	state.reserve = 11
	check_eq(state.get_army_upkeep(), upkeep, "The reserve eats nothing (M29a)")
	var copy := _state()
	copy.load_save(state.to_save())
	check_eq(copy.reserve, 11, "Saved")
	_done()


func test_end_turn_fills_then_trains() -> void:
	var state := _state()
	_barracks(state, 1)
	var squad := _squad(state, &"swordsman", 10)
	state.reserve = 5
	var report := state.end_turn()
	check_eq(squad.soldiers, 15, "Filled from the reserve")
	check_eq(report.get("trained", 0), 6, "Then the barracks train 6")
	check_eq(state.reserve, 6, "Reserve after the turn")
	_done()
