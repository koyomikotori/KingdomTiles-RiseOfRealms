extends "res://tests/test_suite.gd"
## M23b (GDD §49b): land that matches its neighbors pays at once, full regions pay once, and pieces
## left at the end of the turn turn into resources.

const FIELD := &"farmland"


func _board(cells: Array[Vector2i], terrain_id: StringName = FIELD) -> BoardData:
	var board := BoardData.new(10, 10)
	for coord in cells:
		board.set_land(coord, terrain_id, false)
	return board


func _piece(terrain_ids: Array[StringName]) -> LandPiece:
	var offsets: Array[Vector2i] = []
	for i in terrain_ids.size():
		offsets.append(Vector2i(i, 0))
	return LandPiece.new(&"bar", offsets, terrain_ids)


func _state() -> KingdomState:
	KingdomState.land_rewards_on = true
	var terrains := TerrainLibrary.load_all()
	return KingdomState.new(BoardData.create_starting_board(12), PieceHand.new(PieceGenerator.new(
			PieceShapeLibrary.load_all(), terrains, 1)), terrains, BuildingData.load_all(), UnitData.load_all(), 3)


func test_every_matching_edge_pays() -> void:
	var board := _board([Vector2i(1, 1), Vector2i(2, 1), Vector2i(4, 2)] as Array[Vector2i])
	# Under two fields and beside a third: three edges. Its own two cells do not match each other.
	var reward := LandMatch.of(board, _piece([FIELD, FIELD, FIELD] as Array[StringName]), Vector2i(1, 2))
	check_eq(reward.edges.size(), 3, "Three edges")
	check_eq(reward.amounts, {&"food": 3} as Dictionary[StringName, int], "One food each")
	reward = LandMatch.of(board, _piece([&"forest", &"grass"] as Array[StringName]), Vector2i(1, 2))
	check(reward.amounts.is_empty(), "Other land pays nothing")
	board.set_land(Vector2i(6, 6), &"grass", false)
	reward = LandMatch.of(board, _piece([&"grass"] as Array[StringName]), Vector2i(7, 6))
	check(reward.amounts.is_empty(), "Nor does grass by grass")


func test_the_same_land_laid_again_pays_nothing() -> void:
	var board := _board([Vector2i(1, 1), Vector2i(2, 1)] as Array[Vector2i])
	check(LandMatch.of(board, _piece([FIELD] as Array[StringName]), Vector2i(1, 1)).amounts.is_empty(), "Nothing new")
	board.set_land(Vector2i(1, 1), &"forest", false)
	check_eq(LandMatch.of(board, _piece([FIELD] as Array[StringName]), Vector2i(1, 1)).edges.size(), 1, "Changed land counts")


func test_a_region_pays_each_cell_once() -> void:
	var state := _state()
	var cells: Array[Vector2i] = []
	for i in 8:
		cells.append(Vector2i(i % 3, i / 3))
	for coord in cells:
		state.board.set_land(coord, FIELD, false)
	var before := state.stockpile.get_amount(&"food")
	state.hand.pieces = [_piece([FIELD] as Array[StringName])] as Array[LandPiece]
	var promised := state.land_reward(state.hand.pieces[0], Vector2i(2, 2))
	check_eq(state.place_piece(0, Vector2i(2, 2)), PlacementRules.Result.OK, "The last cell of 3×3")
	check_eq(state.stockpile.get_amount(&"food") - before, 2 + 9 * 2, "Two edges and nine region cells")
	check_eq(promised.amounts[&"food"], 20, "As the preview said")
	# Broken and mended: only the edges pay again.
	state.board.set_land(Vector2i(2, 2), &"forest", false)
	check_eq(state.land_reward(_piece([FIELD] as Array[StringName]), Vector2i(2, 2)).amounts[&"food"], 2, "A region pays once")
	var copy := BoardData.from_save(JSON.parse_string(JSON.stringify(state.board.to_save())))
	check(copy.get_cell(Vector2i(0, 0)).region_paid, "Remembered in the save")
	KingdomState.land_rewards_on = false


func test_leftover_pieces_turn_into_resources() -> void:
	var state := _state()
	state.start()
	state.hand.pieces = [_piece([FIELD, &"grass", &"hill"] as Array[StringName]), _piece([FIELD] as Array[StringName])] as Array[LandPiece]
	check_eq(state.leftover_yield(), {&"food": 2, &"stone": 1} as Dictionary[StringName, int], "One per cell, none for grass")
	var stone := state.stockpile.get_amount(&"stone")
	state.end_turn()
	check_eq(state.stockpile.get_amount(&"stone"), stone + 1, "Paid at the end of the turn")
	KingdomState.land_rewards_on = false


func test_matches_float_up_on_rising_notes() -> void:
	var board := _board([Vector2i(1, 1), Vector2i(2, 1)] as Array[Vector2i])
	var fx := MapFx.new(1)
	fx.show_match(LandMatch.of(board, _piece([FIELD, FIELD] as Array[StringName]), Vector2i(1, 2)))
	check_eq(fx.gains.size(), 2, "One number per cell")
	for i in 20:
		fx.update(0.05)
	check_eq(fx.sounds, [&"match_1", &"match_2"] as Array[StringName], "Rising")
	check(fx.shows.is_empty(), "No fireworks without a region")
