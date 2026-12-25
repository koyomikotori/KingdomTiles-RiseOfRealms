extends "res://tests/test_suite.gd"
## M28a (GDD §54): materials in the upkeep of high buildings, the forge's columns and merging, and
## wonders on their own terrain, two at most.

const PLENTY: Dictionary[StringName, int] = {&"food": 9000, &"wood": 9000, &"stone": 9000, &"ore": 9000,
		&"hardwood": 9000, &"horses": 9000}

var terrains := TerrainLibrary.load_all()


func _state() -> KingdomState:
	KingdomState.instant_construction = true
	var gen := PieceGenerator.new(PieceShapeLibrary.load_all(), terrains, 1)
	var state := KingdomState.new(BoardData.create_starting_board(20), PieceHand.new(gen), terrains,
			BuildingData.load_all(), UnitData.load_all(), 3)
	state.start()
	state.castle_level = 6
	state.stockpile.add(PLENTY)
	for id in Research.LIST:
		state.research.done.append(id)
	return state


func _land(state: KingdomState, corner: Vector2i, side: int, terrain: StringName) -> void:
	for y in side:
		for x in side:
			state.board.set_land(corner + Vector2i(x, y), terrain, false)


func _forge(level: int) -> KingdomState:
	var state := _state()
	_land(state, Vector2i.ZERO, 1, &"grass")
	check_eq(state.build(&"forge", Vector2i.ZERO), BuildRules.Result.OK, "Forge")
	state.board.set_building_level(Vector2i.ZERO, level)
	return state


func _give(state: KingdomState, rarity: int, count: int) -> Array[Item]:
	var result: Array[Item] = []
	for i in count:
		result.append(state.equipment.create_random(rarity))
	state.equipment.items.append_array(result)
	return result


func test_materials_from_level_three() -> void:
	var data := BuildingData.load_all()
	check(not data[&"mine"].upkeep_at(2).has(&"wood"), "Levels 1 and 2 as before")
	check_eq(data[&"mine"].upkeep_at(3), {&"food": 3, &"wood": 3, &"stone": 3} as Dictionary[StringName, int], "Level 3")
	check_eq(data[&"mine"].upkeep_at(6)[&"wood"], 12, "3 a level from 3 on")
	check_eq(data[&"war_stable"].upkeep_at(3)[&"horses"], 2, "Horses for the stables")
	check(not data[&"war_stable"].upkeep_at(2).has(&"horses"), "Not before level 3")
	check(data[&"house"].upkeep_at(3).is_empty(), "Homes pay nothing")


func test_without_materials_high_buildings_do_half() -> void:
	var state := _state()
	_land(state, Vector2i.ZERO, 1, &"hill")
	_land(state, Vector2i(3, 0), 1, &"hill")
	state.build(&"mine", Vector2i.ZERO)
	state.build(&"mine", Vector2i(3, 0))
	state.board.set_building_level(Vector2i.ZERO, 6)
	var full: int = state.get_turn_yield()[&"stone"]
	var high := Economy.production(state.board, state.buildings[&"mine"], state.board.get_cell(Vector2i.ZERO))[&"stone"]
	state.stockpile.spend({&"wood": state.stockpile.get_amount(&"wood")})
	state.end_turn()
	check(state.buildings_supplied and state.buildings_worn, "Fed but worn")
	check_eq(state.get_turn_yield()[&"stone"], full - roundi(high * 0.5), "Only the high mine, by half")
	check_eq(state.get_net_income()[&"stone"], state.get_turn_yield()[&"stone"] - 12, "The breakdown adds up")
	check(state.worn_loss()[&"stone"] > 0, "Told in the income")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(state.to_save()))
	check(saved.buildings_worn, "Saved")
	state.stockpile.add(PLENTY)
	state.end_turn()
	check(not state.buildings_worn, "Repaired as soon as it is paid")
	state.stockpile.spend({&"food": state.stockpile.get_amount(&"food")})
	state.end_turn()
	check(not state.buildings_supplied, "Without food everything still stops")


func test_the_forge_has_a_column_a_level() -> void:
	for level in range(1, 5):
		var state := _forge(level)
		var most := mini(level, 3)
		for i in most:
			check_eq(state.start_forge(&"general", &"armor"), Equipment.Result.OK, "Level %d, item %d" % [level, i + 1])
		check_eq(state.start_forge(&"general", &"armor"), Equipment.Result.BUSY, "No more at level %d" % level)
		state.end_turn()
		check_eq(state.end_turn().forged.size(), most, "All ready together")
		check_eq(state.equipment.items.size(), most, "In storage")
	var low := _forge(1)
	check_eq(low.start_forge(&"general", &"armor", 1), Equipment.Result.LOCKED, "The second column needs level 2")


func test_forging_leaves_room_in_storage() -> void:
	var state := _forge(3)
	_give(state, 0, Equipment.MAX_STORAGE - 1)
	check_eq(state.start_forge(&"general", &"armor"), Equipment.Result.OK, "The last place")
	check_eq(state.start_forge(&"general", &"armor"), Equipment.Result.FULL, "It is taken")


func test_three_alike_become_one_better() -> void:
	for rarity in range(Item.Rarity.COMMON, Item.Rarity.EPIC + 1):
		var state := _forge(1)
		var parts := _give(state, rarity, 3)
		check_eq(state.equipment.start_merge(state.forge_level(), parts), Equipment.Result.OK, "Merging")
		check(state.equipment.items.is_empty(), "They are in the forge")
		check(state.end_turn().forged.is_empty(), "Two turns")
		var made: Array = state.end_turn().forged
		check_eq(made.size(), 1, "One item")
		check_eq(made[0].rarity, mini(rarity + 1, Item.Rarity.EPIC), "One better, never legendary")


func test_what_cannot_be_merged() -> void:
	var state := _forge(3)
	var common := _give(state, 0, 6)
	var good := _give(state, 1, 1)
	var level := state.forge_level()
	var equipment := state.equipment
	check_eq(equipment.check_merge(level, [common[0], common[1]] as Array[Item]), Equipment.Result.NOT_ALIKE, "Two")
	check_eq(equipment.check_merge(level, [common[0], common[1], good[0]] as Array[Item]), Equipment.Result.NOT_ALIKE, "Mixed")
	check_eq(equipment.check_merge(level, [common[0], common[0], common[1]] as Array[Item]), Equipment.Result.NOT_ALIKE, "Twice the same")
	var legends := _give(state, 4, 3)
	check_eq(equipment.check_merge(level, legends), Equipment.Result.NOT_ALIKE, "No legendaries")
	check_eq(equipment.start_merge(level, common.slice(0, 3) as Array[Item]), Equipment.Result.OK, "Fine")
	check_eq(equipment.check_merge(level, common.slice(3, 6) as Array[Item]), Equipment.Result.MERGING, "One merge at a time")
	check_eq(state.start_forge(&"general", &"armor"), Equipment.Result.OK, "Forging goes on beside it")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(equipment.to_save()))
	var again := Equipment.new()
	again.load_save(saved)
	check(again.is_merging() and again.forge_jobs.size() == 2, "Both jobs saved")
	var stored := equipment.items.size()
	state.demolish(Vector2i.ZERO)
	check(equipment.forge_jobs.is_empty() and equipment.items.size() == stored + 3, "A lost forge gives the items back")


func test_an_old_forge_job_loads() -> void:
	var equipment := Equipment.new()
	equipment.load_save({"forge_job": {"kind": "advisor", "slot": "armor", "turns": 2, "level": 2}})
	check_eq(equipment.job_in(0).kind, &"advisor", "In the first column")


func test_wonders_want_their_terrain() -> void:
	var state := _state()
	_land(state, Vector2i.ZERO, 3, &"grass")
	check_eq(state.check_build(&"great_wall", Vector2i.ZERO), BuildRules.Result.WRONG_TERRAIN, "The wall not on grass")
	check_eq(state.check_build(&"grand_temple", Vector2i.ZERO), BuildRules.Result.WRONG_TERRAIN, "Nor the temple")
	check_eq(state.check_build(&"arsenal", Vector2i.ZERO), BuildRules.Result.OK, "The arsenal is")
	check_eq(state.check_build(&"great_dike", Vector2i.ZERO), BuildRules.Result.NEEDS_LAKE, "The dike wants water")
	for x in 3:
		state.board.set_land(Vector2i(x, 0), &"lake", false)
	state.board.set_land(Vector2i(0, 1), &"lake", false)
	check_eq(state.check_build(&"great_dike", Vector2i.ZERO), BuildRules.Result.NEEDS_LAKE, "4 cells are too few")
	state.board.set_land(Vector2i(1, 1), &"lake", false)
	check_eq(state.check_build(&"great_dike", Vector2i.ZERO), BuildRules.Result.OK, "5 are enough")
	_land(state, Vector2i.ZERO, 3, &"hill")
	check_eq(state.check_build(&"great_wall", Vector2i.ZERO), BuildRules.Result.OK, "The wall on hills")
	_land(state, Vector2i.ZERO, 3, &"forest")
	check_eq(state.check_build(&"grand_temple", Vector2i.ZERO), BuildRules.Result.OK, "The temple in a forest")


func test_two_wonders_the_second_at_twice_the_price() -> void:
	var state := _state()
	for i in 3:
		_land(state, Vector2i(i * 4, 0), 3, &"grass")
	_land(state, Vector2i(8, 0), 3, &"hill")
	var arsenal := state.buildings[&"arsenal"]
	var pavilion := state.buildings[&"world_pavilion"]
	var once: int = state.building_cost(pavilion)[&"wood"]
	check_eq(state.build(&"arsenal", Vector2i.ZERO), BuildRules.Result.OK, "The first")
	check_eq(state.building_cost(pavilion)[&"wood"], once * 2, "The next costs twice as much")
	check_eq(state.check_build(&"arsenal", Vector2i(4, 0)), BuildRules.Result.LIMIT_REACHED, "Not the same again")
	check_eq(state.build(&"world_pavilion", Vector2i(4, 0)), BuildRules.Result.OK, "The second")
	check_eq(state.check_build(&"great_wall", Vector2i(8, 0)), BuildRules.Result.WONDER_BUILT, "No third")
	check(state.building_effect(&"attack") > 0.0 and state.building_effect(&"trade") > 0.0, "Both work")
	check_eq(state.demolish(Vector2i(4, 0))[&"wood"], pavilion.cost[&"wood"], "Half of the double price back")
	check_eq(state.demolish(Vector2i.ZERO)[&"wood"], arsenal.cost[&"wood"] / 2, "Half of the plain price")
