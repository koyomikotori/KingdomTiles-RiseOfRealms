extends "res://tests/test_suite.gd"
## M29b (GDD §55b): pieces left over give land points, the black market sells star cells for them,
## and late in the game clans still ally with the kingdom.

var terrains := TerrainLibrary.load_all()


func _state() -> KingdomState:
	var gen := PieceGenerator.new(PieceShapeLibrary.load_all(), terrains, 1)
	var state := KingdomState.new(BoardData.create_starting_board(12), PieceHand.new(gen), terrains,
			BuildingData.load_all(), UnitData.load_all(), 3)
	state.start()
	return state


func test_leftover_cells_become_points() -> void:
	KingdomState.land_rewards_on = true
	var state := _state()
	var cells := 0
	for piece in state.hand.pieces:
		cells += piece.offsets.size()
	check_eq(state.leftover_points(), cells, "One a cell")
	state.end_turn()
	check_eq(state.land_points, cells, "Kept")
	var copy := _state()
	copy.load_save(JSON.parse_string(JSON.stringify(state.to_save())))
	check_eq(copy.land_points, cells, "Saved")
	KingdomState.land_rewards_on = false


func test_star_cells_for_points() -> void:
	var state := _state()
	var market := state.black_market
	market.arrive(state.equipment)
	check_eq(market.land_offers.size(), 3, "Three cells")
	for offer in market.land_offers:
		check_eq(offer.piece.offsets.size(), 1, "One cell")
		check(offer.piece.is_key_cell(0) and BlackMarket.LAND_TERRAINS.has(offer.piece.terrains[0]), "A star on land that yields")
	check_eq(market.buy_land(0, state), BlackMarket.Result.NO_POINTS, "Points first")
	state.land_points = BlackMarket.LAND_PRICE + 4
	var hand := state.hand.pieces.size()
	check_eq(market.buy_land(0, state), BlackMarket.Result.OK, "Bought")
	check_eq([state.land_points, state.hand.pieces.size()], [4, hand + 1], "Paid, in the hand")
	check_eq(market.buy_land(0, state), BlackMarket.Result.SOLD, "Only once")
	var copy := _state()
	copy.load_save(JSON.parse_string(JSON.stringify(state.to_save())))
	check(copy.black_market.land_offers.size() == 3 and copy.black_market.land_offers[0].sold, "The shelf is saved")
	check(copy.hand.pieces.back().kept, "So is the bought cell")
	state.end_turn()
	state.end_turn()
	check_eq(state.hand.pieces.size(), hand + 1, "It waits in the hand")
	check(state.hand.pieces.back().kept, "Last")
	check_eq(state.hand.count_fresh(), hand, "And is not counted as unplaced")
	var bought: LandPiece = state.hand.pieces.back()
	var only: Array[LandPiece] = [bought]
	check_eq(LandMatch.leftover_points(only), 0, "Nor turned into points")
	check(LandMatch.leftovers(only).is_empty(), "Nor resources")


func test_a_star_cell_covers_plain_land() -> void:
	var state := _state()
	state.board.set_land(Vector2i(4, 4), &"forest", false)
	state.hand.pieces.clear()
	state.hand.add(LandPiece.new(&"single", [Vector2i.ZERO] as Array[Vector2i], [&"farmland"] as Array[StringName], 0))
	check_eq(state.place_piece(0, Vector2i(4, 4)), PlacementRules.Result.OK, "Placed")
	var cell := state.board.get_cell(Vector2i(4, 4))
	check(cell.is_key and cell.terrain_id == &"farmland", "A star cell now")


func test_refresh_changes_one_shelf() -> void:
	var state := _state()
	state.stockpile.add({&"ore": 100, &"hardwood": 100})
	var market := state.black_market
	market.arrive(state.equipment)
	var items := market.offers.duplicate()
	var land := market.land_offers.duplicate()
	market.refresh(state.stockpile, state.equipment, true)
	check(market.offers[0] == items[0] and not is_same(market.land_offers[0], land[0]), "The land")
	land = market.land_offers.duplicate()
	market.refresh(state.stockpile, state.equipment)
	check(is_same(market.land_offers[0], land[0]) and not is_same(market.offers[0], items[0]), "The items")
	check_eq(market.refreshes_left, 1, "From the same three")


func test_wariness_stops_by_personality() -> void:
	var state := _state()
	state.diplomacy.threat = 400
	for id: StringName in state.diplomacy.clans:
		var personality := state.diplomacy.clans[id].data.personality
		check_eq(state.diplomacy.wariness_target(id), [20, 40, 16, 32][personality], "Personality %d" % personality)


func test_a_big_neighbor_is_feared_more() -> void:
	var state := _state()
	state.diplomacy.threat = 400
	var pair: Array[StringName] = []
	for a: StringName in state.diplomacy.clans:
		for b: StringName in state.diplomacy.clans:
			if pair.is_empty() and state.diplomacy.clan_distance(a, b) == 1 and not state.diplomacy.clans[a].data.friends.has(b) \
					and not state.diplomacy.clans[b].data.friends.has(a):
				pair = [a, b]
	var small := state.diplomacy.clans[pair[0]]
	small.memories[&"gift"] = 60 - small.relation
	var before := state.diplomacy.wariness_target(pair[0])
	var chance := state.alliances.alliance_chance(pair[0])
	check_eq(state.diplomacy.feared_neighbor(pair[0]), &"", "Nobody yet")
	var far := Vector2i(50, 50)
	state.diplomacy.clans[pair[1]].extra_squares = [far, far, far] as Array[Vector2i]
	check_eq(state.diplomacy.feared_neighbor(pair[0]), pair[1], "The big one")
	check_eq(state.diplomacy.wariness_target(pair[0]), roundi(before * 0.5), "Half as wary of us")
	check(is_equal_approx(state.alliances.alliance_chance(pair[0]) - chance, Alliances.FEAR_CHANCE), "Likelier to ally")
	check_eq(state.diplomacy.feared_neighbor(pair[1]), &"", "The big one fears nobody")
