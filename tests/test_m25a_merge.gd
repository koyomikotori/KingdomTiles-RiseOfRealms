extends "res://tests/test_suite.gd"
## M25a (GDD §51a): merging understrength squads and the auto-split.

var terrains := TerrainLibrary.load_all()


func _state() -> KingdomState:
	var gen := PieceGenerator.new(PieceShapeLibrary.load_all(), terrains, 1)
	var state := KingdomState.new(BoardData.create_starting_board(12), PieceHand.new(gen), terrains,
			BuildingData.load_all(), UnitData.load_all(), 3)
	state.start()
	for squad in state.army.squads.duplicate():
		state.army.remove_squad(squad)
	return state


func _squad(state: KingdomState, unit_id: StringName, soldiers: int, xp: float = 0.0) -> Army.Squad:
	state.army.add_squad(unit_id, soldiers)
	var squad: Army.Squad = state.army.squads.back()
	squad.xp = xp
	return squad


func _general(state: KingdomState, stars: int) -> General:
	var general := state.generals.generate(stars)
	general.command = 0
	state.generals.add(general)
	return general


func test_merge_moves_soldiers_and_averages_xp() -> void:
	var state := _state()
	var full: int = state.units[&"swordsman"].squad_size
	var a := _squad(state, &"swordsman", full - 5, 100.0)
	var b := _squad(state, &"swordsman", 8, 0.0)
	check_eq(state.army.merge(a, b, full), 5, "Fills up to full")
	check_eq(a.soldiers, full, "Full now")
	check(is_equal_approx(a.xp, 100.0 * (full - 5) / full), "XP averaged by soldiers")
	check_eq(b.soldiers, 3, "The rest stays")
	check(state.army.squads.has(b), "Not emptied: kept")
	var c := _squad(state, &"swordsman", 2)
	b.soldiers = 1
	state.army.merge(c, b, full)
	check(not state.army.squads.has(b), "Emptied: gone")
	var spear := _squad(state, &"spearman", 3)
	check(not state.army.can_merge(c, spear, full), "Different types never merge")


func test_merge_short_per_group() -> void:
	var state := _state()
	var full: int = state.units[&"swordsman"].squad_size
	for i in 3:
		_squad(state, &"swordsman", full / 2)
	var general := _general(state, 3)
	var corps := _squad(state, &"swordsman", 4)
	state.army.assign(corps, general)
	check_eq(state.merge_short(), 1, "Three halves make one full and one half")
	check_eq(state.army.corps_of(general).size(), 1, "The corps squad is not merged with the garrison")


func test_auto_split_balances_rows() -> void:
	var state := _state()
	var general := _general(state, 1)
	for unit_id: StringName in [&"swordsman", &"swordsman", &"archer", &"archer", &"swordsman"]:
		_squad(state, unit_id, 20)
	check_eq(state.auto_split(), 3, "A 1★ corps takes three")
	var rows := state.army.corps_of(general).map(func(s: Army.Squad) -> int: return state.squad_row(s))
	check(rows.has(int(UnitData.Row.BACK)) and rows.has(int(UnitData.Row.FRONT)), "Both rows in the corps")
	check_eq(state.army.garrison().size(), 2, "The rest stays home")
