extends "res://tests/test_suite.gd"
## M20b (GDD §45b): regions, lakes and mountains, the farm that becomes a ranch (M23a), seasons.

var terrains := TerrainLibrary.load_all()
var buildings := BuildingData.load_all()


## A board with a block of owned `terrain_id` from (1, 1) of `size`, nothing else.
func _board(terrain_id: StringName, size: Vector2i) -> BoardData:
	var board := BoardData.new(10, 10)
	for y in size.y:
		for x in size.x:
			board.set_land(Vector2i(1 + x, 1 + y), terrain_id, false)
	return board


func _build(board: BoardData, building_id: StringName, coord: Vector2i) -> CellData:
	board.place_building(building_id, coord, Vector2i.ONE)
	return board.get_cell(coord)


func test_seasons_turn_every_three_turns() -> void:
	var seen: Array = []
	for turn in [1, 3, 4, 7, 10, 12, 13]:
		seen.append(Seasons.of(turn))
	check_eq(seen, [0, 0, 1, 2, 3, 3, 0], "Xuân, Hạ, Thu, Đông, then Xuân again")
	check_eq([Seasons.turns_left(1), Seasons.turns_left(3)], [3, 1], "Turns left in the season")


func test_farms_harvest_in_autumn_and_starve_in_winter() -> void:
	var board := _board(&"farmland", Vector2i(1, 1))
	var cell := _build(board, &"farm", Vector2i(1, 1))
	cell.building_level = 6
	var food := []
	for season in [-1, Seasons.Season.AUTUMN, Seasons.Season.WINTER]:
		board.season = season
		food.append(Economy.production(board, buildings[&"farm"], cell).get(&"food", 0))
	check_eq(food, [17, 21, 13], "+25% in autumn, −25% in winter")
	board.season = Seasons.Season.WINTER
	check_eq(Economy.production(board, buildings[&"lumber_mill"], cell).get(&"wood", 0),
			buildings[&"lumber_mill"].yields_at(6)[&"wood"] - Economy.OWN_CELL_PENALTY, "Only farms")


func test_a_full_3x3_block_is_a_region() -> void:
	var board := _board(&"farmland", Vector2i(3, 3))
	var cell := _build(board, &"farm", Vector2i(2, 2))
	check(Economy.in_region(board, Vector2i(2, 2), &"farmland"), "3×3 of farmland")
	# 5 own (−1) + 8 fields × 2 = 20, +25%.
	check_eq(Economy.production(board, buildings[&"farm"], cell)[&"food"], 25, "+25% in a region")
	var regions := Economy.regions(board)
	check_eq(regions.size(), 1, "One region")
	check_eq(regions[0].cells.size(), 9, "Of 9 cells")
	board.set_land(Vector2i(1, 1), &"forest", false)
	check(not Economy.in_region(board, Vector2i(2, 2), &"farmland"), "Covering a cell breaks it")
	check(Economy.regions(board).is_empty(), "No region left")


func test_regions_merge_and_only_help_their_own_buildings() -> void:
	var board := _board(&"forest", Vector2i(5, 3))
	check_eq(Economy.regions(board).size(), 1, "Overlapping blocks are one region")
	check_eq(Economy.regions(board)[0].cells.size(), 15, "Of all 15 cells")
	check(not Economy.in_own_region(board, buildings[&"farm"], Vector2i(2, 2)), "A farm in a forest gets nothing")
	check(Economy.in_own_region(board, buildings[&"lumber_mill"], Vector2i(2, 2)), "A lumber mill does")
	check(Economy.regions(_board(&"grass", Vector2i(3, 3))).is_empty(), "Grass makes no region")


func test_lakes_and_mountains_feed_their_neighbors() -> void:
	var board := _board(&"farmland", Vector2i(1, 1))
	var farm := _build(board, &"farm", Vector2i(1, 1))
	board.set_land(Vector2i(2, 1), &"lake", false)
	board.set_land(Vector2i(2, 2), &"lake", false)
	check_eq(Economy.production(board, buildings[&"farm"], farm)[&"food"], 4 + 4, "Two lakes: +4 food")
	var hills := _board(&"hill", Vector2i(1, 1))
	var mine := _build(hills, &"mine", Vector2i(1, 1))
	hills.set_land(Vector2i(1, 2), &"mountain", false)
	var made := Economy.production(hills, buildings[&"mine"], mine)
	check_eq(made.get(&"ore", 0), 3, "A mountain: +3 ore")
	check_eq(made[&"stone"], 4, "And no stone field")
	check_eq(Economy.cell_field_yield(hills, buildings, Vector2i(1, 2)), {&"ore": 3} as Dictionary[StringName, int], "Shown on the cell")


func test_land_pieces_claim_lakes_and_mountains_without_changing_them() -> void:
	var board := _board(&"grass", Vector2i(1, 1))
	board.set_terrain(Vector2i(2, 1), &"lake")
	board.set_terrain(Vector2i(3, 1), &"mountain")
	var piece := LandPiece.new(&"i3", [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)] as Array[Vector2i],
			[&"forest", &"forest", &"forest"] as Array[StringName], 1)
	check_eq(PlacementRules.apply(board, piece, Vector2i(2, 1)), PlacementRules.Result.OK, "Placed")
	check_eq([board.get_cell(Vector2i(2, 1)).terrain_id, board.get_cell(Vector2i(3, 1)).terrain_id,
			board.get_cell(Vector2i(4, 1)).terrain_id], [&"lake", &"mountain", &"forest"], "Lake and mountain stay")
	check(board.get_cell(Vector2i(2, 1)).owned and board.get_cell(Vector2i(3, 1)).owned, "But are ours")
	check(not board.get_cell(Vector2i(3, 1)).is_key, "No key cell on a mountain")
	check_eq(board.count_owned_cells(), 2, "Lakes and mountains are not counted as land")
	board.lose_edge_cells(Vector2i.RIGHT, 3)
	check_eq(board.get_cell(Vector2i(3, 1)).terrain_id, &"mountain", "Losing land never takes the mountain")
	check(board.get_cell(Vector2i(3, 1)).owned, "Still ours")
	check(not board.get_cell(Vector2i(4, 1)).owned, "The forest is lost")


func test_land_on_a_lake_counts_for_nothing() -> void:
	var board := _board(&"hill", Vector2i(1, 1))
	var mine := _build(board, &"mine", Vector2i(1, 1))
	board.set_terrain(Vector2i(2, 1), &"lake")
	board.set_terrain(Vector2i(2, 2), &"lake")
	board.set_owned(Vector2i(2, 1), true)
	board.set_owned(Vector2i(2, 2), true)
	var piece := LandPiece.new(&"i2", [Vector2i(0, 0), Vector2i(0, 1)] as Array[Vector2i],
			[&"hill", &"hill"] as Array[StringName], 0)
	check_eq(PlacementRules.apply(board, piece, Vector2i(2, 1)), PlacementRules.Result.OK, "Two hills on the lake")
	check_eq(Economy.production(board, buildings[&"mine"], mine)[&"stone"], 4, "The mine gets nothing from them")
	var stockpile := Stockpile.new()
	stockpile.add({&"wood": 999, &"stone": 999, &"food": 999} as Dictionary[StringName, int])
	check_eq(BuildRules.check(board, stockpile, buildings[&"mine"], Vector2i(2, 2)), BuildRules.Result.WRONG_TERRAIN,
			"No mine on them")
	for id in buildings:
		if id != &"fishing_dock" and buildings[id].size == Vector2i.ONE:
			check(BuildRules.check(board, stockpile, buildings[id], Vector2i(2, 2), 6) != BuildRules.Result.OK,
					"%s not on a lake" % id)


## The great dike too, partly (M28a).
func test_only_a_fishing_dock_stands_on_water() -> void:
	check_eq(buildings[&"fishing_dock"].allowed_terrains, [&"lake"] as Array[StringName], "The dock on lakes")
	for id in buildings:
		if id != &"fishing_dock" and id != &"great_dike":
			check(not buildings[id].allowed_terrains.has(&"lake") and not buildings[id].allowed_terrains.has(&"mountain"),
					"%s not on lakes or mountains" % id)


func test_a_farm_becomes_a_ranch_with_horses_at_level_3() -> void:
	var farm: BuildingData = buildings[&"farm"]
	for level in range(1, 7):
		check_eq(farm.yields_at(level).get(&"horses", 0), maxi(0, level - 2), "Horses at level %d" % level)
	check_eq([farm.name_at(2), farm.sprite_at(2)], ["Nông trại", &"farm"], "A farm up to level 2")
	check_eq([farm.name_at(3), farm.sprite_at(3)], ["Trang trại", &"farm_ranch"], "Then a ranch")
	check(GameArt.building(&"farm_ranch") != null and GameArt.building_anim(&"farm_ranch") != null, "With its own picture")
	check(not terrains.has(&"steppe") and not buildings.has(&"horse_ranch"), "Steppe and its ranch are gone")
	check_eq(MapAmbience.sounds_in_sight(_ranch_board(), Transform2D.IDENTITY, Vector2(2000, 2000)).keys(),
			[&"near_horse"], "Horses are heard there")


func _ranch_board() -> BoardData:
	var board := _board(&"farmland", Vector2i(3, 1))
	var ranch := _build(board, &"farm", Vector2i(2, 1))
	board.set_building_level(ranch.coord, 3)
	return board


func test_old_saves_lose_the_steppe() -> void:
	var board := _board(&"farmland", Vector2i(3, 1))
	var origin := _build(board, &"farm", Vector2i(2, 1)).coord
	board.set_building_level(origin, 4)
	var data: Dictionary = JSON.parse_string(JSON.stringify(board.to_save()))
	var turned := 0
	for cell: Dictionary in data.cells:
		if cell.terrain == "farmland":
			cell.terrain = "steppe"
			turned += 1
		if cell.building == "farm":
			cell.building = "horse_ranch"
	check(turned > 1, "Some steppe to lose")
	var loaded := BoardData.from_save(data)
	check_eq([loaded.get_cell(origin).building_id, loaded.get_cell(origin).terrain_id, loaded.get_building_level(origin)],
			[&"farm", &"farmland", 4], "The ranch is a farm of the same level")
	for cell in loaded.get_all_cells():
		check(cell.terrain_id != &"steppe", "No steppe left at %s" % cell.coord)
	var piece := LandPiece.from_save({"shape": "x", "offsets": [[0, 0], [1, 0]], "terrains": ["steppe", "steppe"], "key": 1})
	check_eq(piece.terrains, [&"grass", &"farmland"] as Array[StringName], "Pieces in hand too; a key cell stays useful")


func test_the_world_has_clustered_lakes_and_mountains_away_from_the_castle() -> void:
	var world_side := BoardData.WORLD_BASE + BoardData.WORLD_MARGIN * 2
	var castle := Rect2i(BoardData.WORLD_CASTLE, Vector2i(2, 2)).grow(BoardData.FEATURE_CLEARANCE)
	for seed_value in [3, 7, 11, 19, 23]:
		var features := BoardData.world_features(seed_value)
		check_eq(BoardData.world_features(seed_value), features, "Same seed, same world")
		for terrain_id: StringName in BoardData.FIXED_TERRAINS:
			var side: int = BoardData.FEATURE_SIZE[terrain_id]
			var cells := features.keys().filter(func(coord: Vector2i) -> bool: return features[coord] == terrain_id)
			var budget := roundi(world_side * world_side * BoardData.FEATURE_SHARE[terrain_id])
			check(cells.size() >= budget / 2 and cells.size() <= budget, "Seed %d: %d %s cells (budget %d)" % [
					seed_value, cells.size(), terrain_id, budget])
			for coord: Vector2i in cells:
				check(not castle.has_point(coord), "Away from the castle")
				var in_block := false
				for top in range(coord.y - side + 1, coord.y + 1):
					for left in range(coord.x - side + 1, coord.x + 1):
						var full := true
						for y in side:
							for x in side:
								full = full and features.get(Vector2i(left + x, top + y), &"") == terrain_id
						in_block = in_block or full
				check(in_block, "Seed %d: %s at %s is in a %d×%d block" % [seed_value, terrain_id, coord, side, side])
		# Clusters: far fewer pieces than blocks.
		var clusters := 0
		var seen := {}
		for coord: Vector2i in features:
			if seen.has(coord):
				continue
			clusters += 1
			var stack: Array[Vector2i] = [coord]
			seen[coord] = true
			while not stack.is_empty():
				var here: Vector2i = stack.pop_back()
				for offset in BoardData.NEIGHBOR_OFFSETS:
					if features.has(here + offset) and not seen.has(here + offset):
						seen[here + offset] = true
						stack.append(here + offset)
		check(clusters <= 10, "Seed %d: a few big clusters (%d)" % [seed_value, clusters])


func test_growing_the_board_reveals_the_same_world() -> void:
	var board := BoardData.create_starting_board(12, 2, 1, 7)
	var features := BoardData.world_features(7)
	for cell in board.get_all_cells():
		if not cell.owned or BoardData.is_fixed(cell):
			check_eq(cell.terrain_id, features.get(cell.coord, &""), "Board %s shows the world" % cell.coord)
			check_eq(cell.owned, BoardData.is_fixed(cell), "Seen lakes and mountains are ours")
	board.expand(Vector2i.UP, 2)
	board.reveal_features(Rect2i(0, 0, board.width, 2))
	board.expand(Vector2i.LEFT, 2)
	board.reveal_features(Rect2i(0, 0, 2, board.height))
	check_eq(board.world_offset(), Vector2i(2, 2), "World (0, 0) moved with the castle")
	for cell in board.get_all_cells():
		if not cell.owned or BoardData.is_fixed(cell):
			check_eq(cell.terrain_id, features.get(cell.coord + Vector2i(-2, -2), &""), "Grown board %s shows the world" % cell.coord)
	var copy := BoardData.from_save(JSON.parse_string(JSON.stringify(board.to_save())))
	check_eq(copy.feature_seed, 7, "The seed is saved")


func test_the_season_shapes_new_pieces_and_grass_has_no_key_cell() -> void:
	var counts := []
	for scale: Dictionary in [{}, Seasons.PIECE_SCALE[Seasons.Season.SUMMER]]:
		var gen := PieceGenerator.new(PieceShapeLibrary.load_all(), terrains, 5)
		gen.set_terrain_scale(scale)
		var hills := 0
		for i in 400:
			var piece := gen.generate()
			hills += piece.terrains.count(&"hill")
			if piece.key_index != LandPiece.NO_KEY:
				check(piece.terrains[piece.key_index] != &"grass", "No key cell on grass")
		counts.append(hills)
	check(counts[1] > counts[0] * 1.25, "More hills in summer (%s)" % [counts])


func test_the_kingdom_follows_the_season() -> void:
	var gen := PieceGenerator.new(PieceShapeLibrary.load_all(), terrains, 1)
	var state := KingdomState.new(BoardData.create_starting_board(12), PieceHand.new(gen), terrains,
			buildings, UnitData.load_all(), 3)
	state.start()
	state.cheat_fill_resources()
	check_eq(state.board.season, Seasons.Season.SPRING, "Turn 1: spring")
	for i in 3:
		state.end_turn()
	check_eq([state.turn, state.board.season], [4, Seasons.Season.SUMMER], "Turn 4: summer")
	var copy := KingdomState.new(BoardData.from_save(state.board.to_save()), PieceHand.new(
			PieceGenerator.new(PieceShapeLibrary.load_all(), terrains, 1)), terrains, buildings, UnitData.load_all(), 3)
	var data: Dictionary = JSON.parse_string(JSON.stringify(state.to_save()))
	data.erase("land_features")
	copy.load_save(data)
	check_eq(copy.board.season, Seasons.Season.SUMMER, "Loaded in summer")
	check(copy.board.feature_seed != 0, "An old board gets a world of lakes and mountains")
	var features := BoardData.world_features(copy.board.feature_seed)
	for cell in copy.board.get_all_cells():
		if not cell.owned or BoardData.is_fixed(cell):
			check_eq(cell.terrain_id, features.get(cell.coord - copy.board.world_offset(), &""), "Shown at %s" % cell.coord)
