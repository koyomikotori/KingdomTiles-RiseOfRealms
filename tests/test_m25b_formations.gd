extends "res://tests/test_suite.gd"
## M25b (GDD §51b): corps formations.

var terrains := TerrainLibrary.load_all()


func _state() -> KingdomState:
	var gen := PieceGenerator.new(PieceShapeLibrary.load_all(), terrains, 1)
	var state := KingdomState.new(BoardData.create_starting_board(12), PieceHand.new(gen), terrains,
			BuildingData.load_all(), UnitData.load_all(), 3)
	state.start()
	for squad in state.army.squads.duplicate():
		state.army.remove_squad(squad)
	return state


func _corps(state: KingdomState, stars: int, unit_ids: Array) -> General:
	var general := state.generals.generate(stars)
	general.command = 0
	state.generals.add(general)
	for unit_id: StringName in unit_ids:
		state.army.add_squad(unit_id, 20)
		state.army.assign(state.army.squads.back(), general)
	return general


func _first_of(kind: UnitData.Type, state: KingdomState) -> StringName:
	for id: StringName in state.units:
		if state.units[id].unit_type == kind:
			return id
	return &""


func test_formations_by_make_up() -> void:
	var state := _state()
	var cav := _first_of(UnitData.Type.CAVALRY, state)
	check_eq(state.corps_formation(_corps(state, 1, [&"swordsman", &"archer"])), CorpsFormation.NONE, "Two squads: none")
	check_eq(state.corps_formation(_corps(state, 1, [&"spearman", &"shield_peasant", &"archer"])), CorpsFormation.WALL,
			"Spears and shields are half or more: Thiết bích")
	check_eq(state.corps_formation(_corps(state, 3, [&"archer", &"archer", &"swordsman", cav])), CorpsFormation.ARROWS, "Half ranged")
	check_eq(state.corps_formation(_corps(state, 3, [cav, cav, &"archer", &"swordsman"])), CorpsFormation.CAVALRY, "Half cavalry")
	check_eq(state.corps_formation(_corps(state, 1, [&"swordsman", &"swordsman", &"archer"])), CorpsFormation.NONE,
			"Two rows only: none")


func test_triad_needs_three_rows() -> void:
	var state := _state()
	var general := _corps(state, 3, [&"swordsman", &"shield_peasant", &"archer", &"swordsman"])
	check_eq(state.corps_formation(general), CorpsFormation.TRIAD, "Front, middle and back, no half of one kind")
	var arrows := _corps(state, 3, [&"swordsman", &"shield_peasant", &"archer", &"archer"])
	check_eq(state.corps_formation(arrows), CorpsFormation.ARROWS, "A special formation wins over Tam tài")


func test_bonus_in_battle_only_for_the_corps() -> void:
	var state := _state()
	var general := _corps(state, 3, [&"archer", &"archer", &"swordsman"])
	state.army.add_squad(&"archer", 20)
	var side := state.create_kingdom_side(&"", true)
	var corps_archer: BattleSide.Unit = null
	var home_archer: BattleSide.Unit = null
	for unit in side.units:
		if unit.squad != null and unit.data.unit_id == &"archer":
			if unit.squad.general == general:
				corps_archer = unit
			else:
				home_archer = unit
	check(corps_archer != null and home_archer != null, "Both archers fight")
	check(is_equal_approx(corps_archer.range_mult - home_archer.range_mult, CorpsFormation.RANGE), "Vạn tiễn: +15% shooting")
