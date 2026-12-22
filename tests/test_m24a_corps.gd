extends "res://tests/test_suite.gd"
## M24a: each general leads a corps; the rest is the garrison (GDD §50a).

var terrains := TerrainLibrary.load_all()


func _state() -> KingdomState:
	var gen := PieceGenerator.new(PieceShapeLibrary.load_all(), terrains, 1)
	var state := KingdomState.new(BoardData.create_starting_board(12), PieceHand.new(gen), terrains,
			BuildingData.load_all(), UnitData.load_all(), 3)
	state.start()
	return state


func _general(state: KingdomState, stars: int, command: int = 0) -> General:
	var general := state.generals.generate(stars)
	general.command = command
	state.generals.add(general)
	return general


func _run(simulator: BattleSimulator) -> BattleRecord:
	while not simulator.finished:
		simulator.step()
	return simulator.record


func test_corps_size_by_stars_and_command() -> void:
	var state := _state()
	check_eq(Army.corps_size(_general(state, 1, 0)), 3, "1★: 3")
	check_eq(Army.corps_size(_general(state, 3, 4)), 4, "3★: 4")
	check_eq(Army.corps_size(_general(state, 5, 5)), 6, "5★ and 5 command: 5 + 1")
	check_eq(Army.corps_size(_general(state, 6, 10)), 8, "6★ and 10 command: 6 + 2")


func test_assign_fills_a_corps_up_to_its_size() -> void:
	var state := _state()
	var general := _general(state, 1)
	for i in 5:
		state.army.add_squad(&"swordsman", 10)
	check_eq(state.army.garrison().size(), 5, "New squads are the garrison")
	for i in 3:
		check(state.army.assign(state.army.squads[i], general), "Squad %d joins" % i)
	check(not state.army.assign(state.army.squads[3], general), "The corps is full")
	check_eq(state.army.corps_of(general).size(), 3, "Three in the corps")
	check_eq(state.army.garrison().size(), 2, "Two left in the garrison")
	check(state.army.assign(state.army.squads[0], null), "Back to the garrison")
	state.army.squads[1].away = true
	check(not state.army.assign(state.army.squads[1], null), "Away squads cannot move")


func test_corps_is_saved_and_freed_when_the_general_leaves() -> void:
	var state := _state()
	var first := _general(state, 2)
	var second := _general(state, 2)
	state.army.add_squad(&"swordsman", 10)
	state.army.add_squad(&"archer", 10)
	state.army.assign(state.army.squads[1], second)
	var loaded := _state()
	loaded.load_save(state.to_save())
	check(loaded.army.squads[0].general == null, "The garrison squad stays in the garrison")
	check(loaded.army.squads[1].general == loaded.generals.generals[1], "The archers are the second general's")
	state.generals.dismiss(second)
	check(state.army.squads[1].general == null, "A dismissed general's corps joins the garrison")
	check(first != null, "The first general stays")


func test_old_saves_put_every_squad_in_the_garrison() -> void:
	var state := _state()
	_general(state, 3)
	state.army.add_squad(&"swordsman", 10)
	state.army.assign(state.army.squads[0], state.generals.generals[0])
	var data := state.to_save()
	data.erase("corps")
	for entry: Dictionary in data.army:
		entry.erase("corps")
	var loaded := _state()
	loaded.load_save(data)
	check(loaded.army.squads[0].general == null, "No corps in an old save")


func test_attack_takes_only_the_chosen_corps() -> void:
	var state := _state()
	var chief := _general(state, 3)
	var deputy := _general(state, 2)
	for i in 6:
		state.army.add_squad(&"swordsman", 20)
	for i in 2:
		state.army.assign(state.army.squads[i], chief)
	state.army.assign(state.army.squads[2], deputy)
	state.wars.declare_war(&"north_wolves")
	var home := state.army.garrison()
	var simulator := state.start_attack(&"north_wolves", [chief, deputy])
	var side := simulator.record.sides[BattleRecord.ATTACKER]
	var squads := 0
	var deputy_guards := 0
	for unit in side.units:
		if unit.squad != null:
			squads += 1
			check(unit.squad.general != null, "Only corps squads go")
		if unit.deputy == deputy:
			deputy_guards += 1
	check_eq(squads, 3, "Two of the chief's and one of the deputy's")
	check_eq(side.general_name, chief.name, "The first general leads")
	check_eq(deputy_guards, 1, "The deputy's bodyguard joins")
	var result := state.finish_attack(&"north_wolves", _run(simulator))
	check_eq(result.deputies.size(), 1, "The deputy's fate is reported")
	check_eq(home.size(), 3, "Three squads stayed home")
	for squad in home:
		check(state.army.squads.has(squad) and squad.soldiers == 20, "Garrison squads keep every soldier")


func test_attack_party_needs_someone_ready() -> void:
	var state := _state()
	var general := _general(state, 2)
	state.wars.declare_war(&"north_wolves")
	check(not state.party_ready([null]), "An empty garrison is nobody")
	check(state.party_ready([general]), "A ready general can go alone")
	general.wounded_turns = 2
	check(not state.party_ready([general]), "Not a wounded one")
	check(state.start_attack(&"north_wolves", [general]) == null, "No attack")
	state.army.add_squad(&"swordsman", 20)
	check(state.start_attack(&"north_wolves", [null]) != null, "The garrison alone can attack")


func test_empty_party_is_the_whole_army() -> void:
	var state := _state()
	_general(state, 2)
	state.army.add_squad(&"swordsman", 20)
	state.army.add_squad(&"swordsman", 20)
	state.army.assign(state.army.squads[0], state.generals.generals[0])
	state.wars.declare_war(&"north_wolves")
	var side := state.start_attack(&"north_wolves").record.sides[BattleRecord.ATTACKER]
	var squads := side.units.filter(func(u: BattleSide.Unit) -> bool: return u.squad != null).size()
	check_eq(squads, 2, "Every squad at home, as before corps")


func test_deputy_passive_works_on_their_own_corps() -> void:
	var state := _state()
	var chief := _general(state, 3)
	var deputy := _general(state, 3)
	chief.passive = GeneralPassive.RENOWNED
	deputy.passive = GeneralPassive.MOUNTAIN_BORN
	state.army.add_squad(&"swordsman", 20)
	state.army.add_squad(&"swordsman", 20)
	state.army.assign(state.army.squads[0], chief)
	state.army.assign(state.army.squads[1], deputy)
	var side := state.create_kingdom_side(&"north_wolves", false, [chief, deputy])
	var mine: BattleSide.Unit = null
	var theirs: BattleSide.Unit = null
	for unit in side.units:
		if unit.squad == state.army.squads[0]:
			theirs = unit
		elif unit.squad == state.army.squads[1]:
			mine = unit
	check(mine.defense_mult > theirs.defense_mult, "Sinh ra ở núi only helps the deputy's own squads")


func test_dungeon_takes_a_big_corps() -> void:
	var state := _state()
	var general := _general(state, 6, 10)
	for i in 8:
		state.army.add_squad(&"swordsman", 10)
		state.army.assign(state.army.squads[i], general)
	check_eq(state.check_dungeon(general, state.army.corps_of(general)), KingdomState.ExpeditionResult.OK,
			"A general's whole corps may enter")
	check_eq(state.check_dungeon(null, state.army.corps_of(general)), KingdomState.ExpeditionResult.TOO_MANY_SQUADS,
			"Without a general the old limit stays")


func test_assign_many_moves_what_fits() -> void:
	var state := _state()
	var general := _general(state, 1)
	for i in 5:
		state.army.add_squad(&"swordsman", 10)
	check_eq(state.army.assign_many(state.army.squads, general), 3, "A 1★ corps takes three")
	check_eq(state.army.garrison().size(), 2, "Two stay in the garrison")
	check_eq(state.army.assign_many(state.army.corps_of(general), null), 3, "All three come back")
