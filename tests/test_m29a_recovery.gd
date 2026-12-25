extends "res://tests/test_suite.gd"
## M29a (GDD §55): climbing out of a bad spell: people kept at home, houses fill faster while
## empty, enemies stay away after the army is wiped out, food buildings work unpaid.

var terrains := TerrainLibrary.load_all()


func _state() -> KingdomState:
	var gen := PieceGenerator.new(PieceShapeLibrary.load_all(), terrains, 1)
	var state := KingdomState.new(BoardData.create_starting_board(12), PieceHand.new(gen), terrains,
			BuildingData.load_all(), UnitData.load_all(), 3)
	state.start()
	return state


func _place(state: KingdomState, id: StringName, corner: Vector2i, terrain: StringName, side: int = 1) -> void:
	for y in side:
		for x in side:
			state.board.set_land(corner + Vector2i(x, y), terrain, false)
	check(state.board.place_building(id, corner, Vector2i.ONE * side), "Placed %s" % id)


## A home battle in which the kingdom's only squad ends with `left` of its 20 soldiers.
func _lost_record(state: KingdomState, squad: Army.Squad, left: int) -> BattleRecord:
	var bandits := BattleSide.new("Quân cướp")
	bandits.add_unit(state.units[&"swordsman"], 20)
	var home := BattleSide.new("Ta")
	home.add_unit(state.units[&"swordsman"], squad.soldiers, squad)
	var record := BattleSimulator.simulate(bandits, home, 1)
	record.winner = BattleRecord.ATTACKER
	var unit: BattleSide.Unit = record.sides[BattleRecord.DEFENDER].units[0]
	unit.broken = left == 0
	unit.soldiers = left
	return record


func test_barracks_leave_people_at_home() -> void:
	KingdomState.population_on = true
	KingdomState.reserve_on = true
	var state := _state()
	_place(state, &"barracks", Vector2i(0, 0), &"grass")
	state.reserve = 0
	var kept := ceili(Population.room(state) * Population.KEEP_SHARE)
	check_eq(state.population.kept(state), kept, "30% of the homes")
	state.population.people = kept + 2
	check_eq(state._train_reserve(), 2, "Only those above it")
	check_eq(state.population.people, kept, "The rest stay")
	check_eq(state._train_reserve(), 0, "Nobody to spare")
	state.population.people = kept - 5
	check_eq(state._train_reserve(), 0, "Nor below it")
	check_eq(state.population.people, kept - 5, "Nobody is sent home either")
	check_eq(state.population.draft(10), 10, "The player's own orders may go below")
	KingdomState.population_on = false
	KingdomState.reserve_on = false


func test_houses_fill_faster_while_empty() -> void:
	var state := _state()
	state.castle_level = 4
	for x in 3:
		_place(state, &"house", Vector2i(x * 2, 0), &"grass")
	check_eq(Housing.count_standing(state.board), 3, "Three houses")
	var room := Population.room(state)
	state.population.people = 100
	check(100 < room * Population.ROOMY_SHARE, "Less than half full")
	check_eq(state.population.growth(state), roundi((10 + 100 * 0.04) * 1.5 + 100 * 0.03), "1% of the people a house")
	state.population.people = ceili(room * 0.5)
	check_eq(state.population.growth(state), roundi(10 + state.population.people * 0.04), "Half full: it stops")
	_place(state, Housing.BLOCK, Vector2i(0, 9), &"grass", 2)
	check_eq(Housing.count_standing(state.board), 7, "A merged block counts for its four houses")
	state.board.get_cell(Vector2i(0, 0)).building_turns = 1
	check_eq(Housing.count_standing(state.board), 6, "A foundation does not count")


func test_wiped_out_brings_a_lull() -> void:
	for level in 4:
		var state := _state()
		state.difficulty = level
		state.army.squads.clear()
		state.army.add_squad(&"swordsman", 20)
		var squad: Army.Squad = state.army.squads.back()
		state.events.raid_forced = true
		var result := state.finish_raid(_lost_record(state, squad, 0))
		check_eq(result.lull, [8, 6, 4, 2][level], "Turns by difficulty")
		check_eq(state.lull, result.lull, "Counting")
		check(not state.events.raid_forced, "A warned raid is off")
		state.turn = 30
		check_eq(RaidSystem.get_raid_chance(state, state.raid), 0.0, "No raids")
		var copy := _state()
		copy.load_save(state.to_save())
		check_eq(copy.lull, state.lull, "Saved")


func test_no_attack_during_the_lull() -> void:
	var state := _state()
	state.turn = 40
	state.raid = RaidData.new()
	state.raid.first_turn = 1
	state.raid.base_chance = 1.0
	state.raid.max_chance = 1.0
	state.raid.unit_weights = {&"bandit_thug": 1.0} as Dictionary[StringName, float]
	state.lull = 3
	for i in 3:
		var report := state.end_turn()
		check(not report.has("pending_raid") and not report.has("pending_invasion"), "Quiet turn %d" % i)
	check_eq(state.lull, 0, "Over")
	var after := state.end_turn()
	check(after.has("pending_raid") or after.has("pending_invasion"), "They are back")


func test_a_surviving_army_gets_no_lull() -> void:
	var state := _state()
	state.army.squads.clear()
	state.army.add_squad(&"swordsman", 20)
	var squad: Army.Squad = state.army.squads.back()
	state.army.add_squad(&"swordsman", 20)
	state.army.squads.back().away = true
	var result := state.finish_raid(_lost_record(state, squad, 0))
	check_eq(result.lull, 0, "Half of all the soldiers are still there")


func test_attacking_ends_the_lull() -> void:
	var state := _state()
	state.army.add_squad(&"swordsman", 20)
	var target: StringName = &""
	for clan_id: StringName in state.wars.fronts:
		if state.wars.is_neighbor(clan_id):
			target = clan_id
			break
	state.lull = 5
	check(state.start_attack(target) == null, "Not at war")
	check_eq(state.lull, 5, "Nothing happened")
	state.wars.fronts[target].at_war = true
	check(state.start_attack(target) != null, "Attacks")
	check_eq(state.lull, 0, "No longer left alone")


func test_unpaid_farms_work_at_half() -> void:
	var state := _state()
	_place(state, &"farm", Vector2i(0, 0), &"field")
	_place(state, &"lumber_mill", Vector2i(3, 0), &"forest")
	var farm := state.board.get_cell(Vector2i(0, 0))
	var mill := state.board.get_cell(Vector2i(3, 0))
	var full: int = state.working_production(farm)[&"food"]
	check(full > 0 and not state.working_production(mill).is_empty(), "Both work")
	state.buildings_supplied = false
	check_eq(state.working_production(farm), {&"food": roundi(full * 0.5)} as Dictionary[StringName, int], "Half the food")
	check(state.working_production(mill).is_empty(), "The mill stops")
	var income := state.get_turn_yield()
	check_eq(income.get(&"food", 0), Economy.board_yield(state.board, terrains).get(&"food", 0) + roundi(full * 0.5), "In the income")


func test_the_income_is_never_negative() -> void:
	KingdomState.population_on = true
	var state := _state()
	_place(state, &"lumber_mill", Vector2i(3, 0), &"forest")
	state.board.set_building_level(Vector2i(3, 0), 6)
	state.buildings_worn = true
	state.population.people = 0
	state.population.order = 0
	state.population.set_tax(Population.Tax.VERY_LOW)
	for amount: int in state.get_turn_yield().values():
		check(amount >= 0, "Never below zero")
	KingdomState.population_on = false


func test_officers_eat_less() -> void:
	var state := _state()
	var food := []
	for stars in range(1, 7):
		food.append(state.generals.ranks[stars].upkeep[&"food"])
	check_eq(food, [2, 2, 3, 3, 4, 5], "From 2★ up")
