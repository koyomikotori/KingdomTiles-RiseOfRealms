extends "res://tests/test_suite.gd"
## M21g (GDD §47g): the people, lòng dân, taxes and the houses that join into blocks.

const CORNER := Vector2i(0, 0)


func _state() -> KingdomState:
	var terrains := TerrainLibrary.load_all()
	var gen := PieceGenerator.new(PieceShapeLibrary.load_all(), terrains, 1)
	var state := KingdomState.new(BoardData.create_starting_board(12), PieceHand.new(gen), terrains,
			BuildingData.load_all(), UnitData.load_all(), 3)
	state.start()
	state.cheat_fill_resources(9999)
	for cell in state.board.get_all_cells():
		if not cell.has_building():
			cell.owned = true
			state.board.set_terrain(cell.coord, &"grass")
	return state


func _houses(state: KingdomState, corner: Vector2i, size: Vector2i, level: int = 1) -> void:
	for y in size.y:
		for x in size.x:
			state.board.place_building(Housing.HOUSE, corner + Vector2i(x, y), Vector2i.ONE)
			state.board.set_building_level(corner + Vector2i(x, y), level)


func test_the_numbers_agree() -> void:
	var buildings := BuildingData.load_all()
	var house := buildings[Housing.HOUSE]
	check_eq(house.people, [20, 35, 50] as Array[int], "A house by level")
	for id in Housing.MERGED:
		var block := buildings[id]
		var cells: int = Housing.CELLS[id]
		check_eq(block.size, Vector2i.ONE * Housing.MERGED[id], "Size of %s" % id)
		for level in range(1, 4):
			check_eq(block.people_at(level), roundi(house.people_at(level) * cells * (1.5 if cells == 4 else 2.0)), "Room of %s" % id)
		for resource_id in house.cost:
			check_eq(block.cost[resource_id], house.cost[resource_id] * cells, "Cost of %s" % id)


func test_houses_join_when_built() -> void:
	var state := _state()
	_houses(state, CORNER, Vector2i(2, 1))
	_houses(state, CORNER + Vector2i(0, 1), Vector2i(1, 1))
	check_eq(Housing.merge(state.board, state.buildings).size(), 0, "Three houses stay houses")
	check_eq(state.build(Housing.HOUSE, Vector2i(1, 1)), BuildRules.Result.OK, "The fourth")
	check_eq(state.board.get_cell(Vector2i(1, 1)).building_origin, CORNER, "One building now")
	check_eq(state.board.get_cell(CORNER).building_id, Housing.BLOCK, "A block")
	check_eq(Housing.count_houses(state.board), 4, "Still four houses against the limit")
	check_eq(Population.room(state), 100 + 120, "Castle + block")
	check_eq(state.build(Housing.HOUSE, Vector2i(5, 0)), BuildRules.Result.LIMIT_REACHED, "Four per castle level")


func test_a_block_is_the_biggest_and_old_quarters_are_split() -> void:
	var state := _state()
	_houses(state, CORNER, Vector2i(2, 2))
	Housing.merge(state.board, state.buildings)
	_houses(state, Vector2i(2, 0), Vector2i(1, 3))
	_houses(state, Vector2i(0, 2), Vector2i(2, 1))
	check_eq(Housing.merge(state.board, state.buildings).size(), 0, "Nothing bigger than a block (M30f)")
	check_eq(Housing.count_houses(state.board), 9, "Nine houses")
	# A quarter in a save from before M30f.
	var older := _state()
	older.board.place_building(Housing.OLD_QUARTER, CORNER, Vector2i(3, 3))
	older.board.set_building_level(CORNER, 2)
	Housing.split_quarters(older.board)
	check_eq(older.board.get_cell(CORNER).building_id, Housing.BLOCK, "A block in its corner")
	check_eq(Housing.count_houses(older.board), 9, "And five houses beside it")
	check_eq(older.board.count_buildings(Housing.OLD_QUARTER, true), 0, "No quarter left")
	check_eq(older.board.get_building_level(Vector2i(2, 2)), 2, "At its level")
	check_eq(Population.room(older), 100 + 210 + 5 * 35, "People have room in all of them")


func test_levels_must_match_and_are_kept() -> void:
	var state := _state()
	_houses(state, CORNER, Vector2i(2, 1), 2)
	_houses(state, Vector2i(0, 1), Vector2i(2, 1), 1)
	check_eq(Housing.merge(state.board, state.buildings).size(), 0, "Mixed levels stay apart")
	state.board.set_building_level(Vector2i(0, 1), 2)
	state.board.set_building_level(Vector2i(1, 1), 2)
	Housing.merge(state.board, state.buildings)
	check_eq(state.board.get_cell(CORNER).building_id, Housing.BLOCK, "Joined")
	check_eq(state.board.get_building_level(CORNER), 2, "At their level")


func test_unfinished_houses_wait() -> void:
	KingdomState.instant_construction = false
	var state := _state()
	_houses(state, CORNER, Vector2i(2, 2))
	state.board.remove_building(Vector2i(1, 1))
	check_eq(state.build(Housing.HOUSE, Vector2i(1, 1)), BuildRules.Result.OK, "Foundation")
	check_eq(Population.room(state), 160, "The foundation houses nobody")
	var report := state.end_turn()
	KingdomState.instant_construction = true
	check_eq(state.board.get_cell(CORNER).building_id, Housing.BLOCK, "Joined once finished")
	check_eq(report.completed.size(), 2, "The house and the block are reported")


func test_moving_a_block() -> void:
	var state := _state()
	_houses(state, CORNER, Vector2i(2, 2))
	Housing.merge(state.board, state.buildings)
	check_eq(state.move_building(CORNER, Vector2i(0, 9)), BuildRules.Result.OK, "The whole block moves")
	check_eq(state.board.get_cell(Vector2i(1, 10)).building_origin, Vector2i(0, 9), "All of it")


func test_recruiting_takes_people() -> void:
	KingdomState.population_on = true
	var state := _state()
	state.castle_level = 2
	state.build(&"barracks", Vector2i(0, 0))
	state.population.people = 50
	check_eq(state.affordable_recruits(&"swordsman"), 2, "Two squads of 20")
	check_eq(state.recruit_many(&"swordsman", 2), 2, "Recruited")
	check_eq(state.population.people, 10, "40 people became soldiers")
	check_eq(state.population.memory[Population.CONSCRIPTION], -2, "And they resent it")
	var food := state.stockpile.get_amount(&"food")
	check_eq(state.recruit(&"swordsman"), RecruitmentRules.Result.NO_PEOPLE, "Nobody left")
	check_eq(state.stockpile.get_amount(&"food"), food, "Nothing paid")
	state.disband(state.army.squads[0])
	KingdomState.population_on = false
	check_eq(state.population.people, 30, "Soldiers go home")


func test_growth() -> void:
	var state := _state()
	var population := state.population
	population.people = 50
	check_eq(population.growth(state), 12, "10 + 4%")
	population.people = 40
	check_eq(population.growth(state), 17, "Homes less than half full: half as many again")
	population.people = 50
	population.set_tax(Population.Tax.VERY_HIGH)
	check_eq(population.growth(state), 6, "Very heavy tax halves it")
	population.set_tax(Population.Tax.NORMAL)
	population.order = 80
	check_eq(population.growth(state), 18, "An cư: half as many again")
	population.people = 97
	check_eq(population.growth(state), 3, "Never past the room")
	population.people = 150
	check_eq(population.growth(state), -5, "Too many: a tenth of the extra leaves")
	population.people = 90
	population.order = 10
	check_eq(population.growth(state), -3, "Oán than: they leave")


func test_order_moves_to_its_target() -> void:
	var state := _state()
	var population := state.population
	check_eq(population.target(state), 50, "Base")
	population.set_tax(Population.Tax.VERY_HIGH)
	check_eq(population.target(state), 15, "Very heavy tax")
	population.end_turn(state, false)
	check_eq(population.order, 47, "Three points a turn")
	population.end_turn(state, true)
	check_eq(population.target(state), 0, "Hungry soldiers deserted")
	population.hungry = false
	state.board.place_building(&"temple", CORNER, Vector2i.ONE)
	check_eq(population.target(state), 20, "The temple helps")
	population.remember(Population.LAND_LOST)
	check_eq(population.target(state), 10, "Land lost")
	population.end_turn(state, false)
	check_eq(population.memory[Population.LAND_LOST], -9, "It fades")


func test_conscription_fades_away() -> void:
	var state := _state()
	for i in 25:
		state.population.remember(Population.CONSCRIPTION)
	check_eq(state.population.memory[Population.CONSCRIPTION], -20, "At most -20")
	for i in 20:
		state.population.end_turn(state, false)
	check(not state.population.memory.has(Population.CONSCRIPTION), "Forgotten in the end")


func test_an_uprising_weighs_until_cleared() -> void:
	KingdomState.population_on = true
	var state := _state()
	state.uprising.forced = true
	state.end_turn()
	check(state.uprising.is_active(), "A zone rose")
	check_eq(state.population.order, 40, "Ten points at once")
	check_eq(state.population.target(state), 50, "Nothing more yet")
	for i in 3:
		state.population.end_turn(state, false)
	check_eq(state.population.target(state), 47, "One more each turn")
	for i in 12:
		state.population.end_turn(state, false)
	check_eq(state.population.target(state), 40, "At most ten")
	state.uprising.clear(state.board, state.turn)
	check_eq(state.population.target(state), 50, "Cleared: all gone")
	state.population.end_turn(state, false)
	check_eq(state.population.rebel_turns, 0, "And counted anew next time")
	KingdomState.population_on = false


func test_tiers() -> void:
	var population := Population.new()
	for pair: Array in [[0, 0], [24, 0], [25, 1], [49, 1], [50, 2], [74, 2], [75, 3], [100, 3]]:
		population.order = pair[0]
		check_eq(population.tier(), pair[1], "Tier at %d" % pair[0])


func test_production_and_unrest() -> void:
	KingdomState.population_on = true
	var state := _state()
	state.population.people = 200
	check(is_equal_approx(state._bonus_value(&"people", &"farm"), 0.1), "200 people: +10%")
	state.population.people = 5000
	check(is_equal_approx(state._bonus_value(&"people", &"craft"), 0.2), "At most +20%")
	state.population.set_tax(Population.Tax.HIGH)
	check(is_equal_approx(state._bonus_value(&"tax", &"farm"), 0.1), "Heavy tax")
	state.population.order = 10
	check(is_equal_approx(state._bonus_value(&"order", &"farm"), -0.15), "Oán than")
	check_eq(state._bonus_value(&"order", &"envoy"), 0.0, "Nothing else")
	state._sync_unrest()
	check_eq(state.uprising.chance_scale, 2.0, "Uprisings twice as likely")
	check(is_equal_approx(state.realm.unrest, 1.0), "Revolts too")
	KingdomState.population_on = false


func test_save() -> void:
	var state := _state()
	state.population.people = 77
	state.population.order = 41
	state.population.set_tax(Population.Tax.LOW)
	state.population.remember(Population.EDICT)
	_houses(state, CORNER, Vector2i(2, 2))
	Housing.merge(state.board, state.buildings)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(state.to_save()))
	var loaded := KingdomState.new(BoardData.from_save(saved.board), state.hand, TerrainLibrary.load_all(),
			BuildingData.load_all(), UnitData.load_all(), 3)
	loaded.load_save(saved)
	check_eq(loaded.population.to_save(), state.population.to_save(), "The same people")
	check_eq(loaded.board.get_cell(Vector2i(1, 1)).building_origin, CORNER, "The block")
	saved.erase("population")
	loaded.load_save(saved)
	check_eq(loaded.population.people, 220, "Older saves: every home full")
	check_eq(loaded.population.order, 50, "Content enough")


func test_many_turns_with_everything_on() -> void:
	KingdomState.population_on = true
	var state := _state()
	_houses(state, CORNER, Vector2i(2, 2))
	Housing.merge(state.board, state.buildings)
	state.board.place_building(&"farm", Vector2i(11, 0), Vector2i.ONE)
	state.board.set_building_level(Vector2i(11, 0), 6)
	state.population.set_tax(Population.Tax.VERY_LOW)
	state.uprising.next_allowed_turn = 999
	for i in 20:
		state.end_turn()
	check_eq(state.population.people, Population.room(state), "Full after twenty turns")
	check(state.population.order >= 75, "Very light taxes: An cư")
	var sources := {}
	for entry: Dictionary in state.get_income_breakdown().get(&"food", []):
		sources[entry.source] = entry.amount
	check(sources.has(&"people_yield"), "The people have an income line")
	check(int(sources.get(&"tax_yield", 0)) < 0, "So does the light tax, as a loss")
	KingdomState.population_on = false


func test_replenishing_takes_people() -> void:
	KingdomState.population_on = true
	var state := _state()
	state.board.place_building(&"barracks", CORNER, Vector2i.ONE)
	for i in 3:
		state.army.add_squad(&"swordsman", 10)
	state.population.people = state.population.kept(state) + 2
	var gained := 0
	for amount: int in state._replenish().values():
		gained += amount
	KingdomState.population_on = false
	check_eq(gained, 2, "Only as many as can be spared")
	check_eq(state.population.people, state.population.kept(state), "The rest stay home (M29a)")


func test_wars() -> void:
	var state := _state()
	var clans := state.wars.fronts.keys()
	state.wars.fronts[clans[0]].at_war = true
	check_eq(state.population.target(state), 47, "One war")
	for i in 6:
		state.wars.fronts[clans[i]].at_war = true
	check_eq(state.population.target(state), 38, "At most -12")


func test_anger_ends_in_an_uprising() -> void:
	KingdomState.population_on = true
	var state := _state()
	var population := state.population
	population.order = 0
	population.set_tax(Population.Tax.VERY_HIGH)
	population.memory[Population.LAND_LOST] = -20
	check_eq(population.turns_to_uprising(state), 3, "Three turns of warning")
	population.end_turn(state, false)
	population.end_turn(state, false)
	check_eq(population.turns_to_uprising(state), 1, "Next turn")
	check(not state.uprising.forced, "Not yet")
	population.order = 60
	population.end_turn(state, false)
	check_eq(population.angry_turns, 0, "Calming them down stops it")
	for i in 3:
		population.order = 0
		population.end_turn(state, false)
	check(state.uprising.forced, "They rise")
	KingdomState.population_on = false


func test_anger_in_the_realm() -> void:
	KingdomState.population_on = true
	var state := _state()
	state.start_realm()
	state.realm.ai_enabled = false
	state.realm.armies.clear()
	var town: Realm.Town = null
	for other in state.realm.towns:
		if other.owner != Realm.PLAYER and not other.is_capital():
			town = other
			break
	town.owner = Realm.PLAYER
	town.captured_turn = state.turn - 10
	state.population.order = 0
	state.population.set_tax(Population.Tax.VERY_HIGH)
	state.population.angry_turns = Population.ANGRY_TURNS - 1
	var report := state.end_turn()
	KingdomState.population_on = false
	check_eq(report.realm.revolted.size(), 1, "The captured town revolts")


func test_watchtowers_calm_the_people() -> void:
	var state := _state()
	for i in 2:
		state.board.place_building(&"watchtower", Vector2i(i, 0), Vector2i.ONE)
	check_eq(state.population.target(state), 54, "Two points each")
	for i in range(2, 8):
		state.board.place_building(&"watchtower", Vector2i(i, 0), Vector2i.ONE)
	check_eq(state.population.target(state), 60, "At most ten")
	state.buildings_supplied = false
	check_eq(state.population.target(state), 35, "Unpaid: no towers, and the penalty")
	check(state.buildings[&"watchtower"].effect_lines(1).has("+2 lòng dân"), "Shown on the building")
