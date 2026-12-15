extends "res://tests/test_suite.gd"
## M20a (GDD §45a): clans invade only when they can win and with all their soldiers (fewer early
## on), and the hand has a hold slot and shows the next turn's pieces once unlocked.

var terrains := TerrainLibrary.load_all()


func _state() -> KingdomState:
	var gen := PieceGenerator.new(PieceShapeLibrary.load_all(), terrains, 1)
	var state := KingdomState.new(BoardData.create_starting_board(12), PieceHand.new(gen), terrains,
			BuildingData.load_all(), UnitData.load_all(), 3)
	state.start()
	return state


func _side(unit_id: StringName, squads: int, soldiers: int = 20) -> BattleSide:
	var data: UnitData = load("res://data/units/%s.tres" % unit_id)
	var side := BattleSide.new(String(unit_id))
	for i in squads:
		side.units.append(BattleSide.Unit.new(data, soldiers, null))
	return side


func test_clans_send_everyone() -> void:
	var state := _state()
	state.wars.declare_war(&"north_wolves")
	check_eq(state.wars.invasion_size(&"north_wolves"), state.wars.fronts[&"north_wolves"].strength, "All soldiers")


func test_a_clan_only_invades_when_it_can_win() -> void:
	check(Wars.dares_invade(_side(&"swordsman", 6), _side(&"swordsman", 3)), "Twice as strong: comes")
	check(not Wars.dares_invade(_side(&"swordsman", 3), _side(&"swordsman", 3)), "Even: stays home")
	check(not Wars.dares_invade(_side(&"swordsman", 3), _side(&"swordsman", 6)), "Weaker: stays home")


func test_a_weak_clan_holds_back_instead_of_invading() -> void:
	var state := _state()
	state.wars.declare_war(&"north_wolves")
	var front := state.wars.fronts[&"north_wolves"]
	# A kingdom far stronger than the clan (which regrows during the turn).
	for i in 30:
		state.army.add_squad(&"royal_swordguard", 40)
	state.cheat_fill_resources()  # paid upkeep: nobody deserts
	var held_back := false
	for i in 30:
		front.turns_since_invasion = 100
		front.strength = 10
		var report := state.end_turn()
		check(not report.has("pending_invasion"), "Never invades a far stronger kingdom")
		if report.get("invasion_held_back", &"") == &"north_wolves":
			held_back = true
	check(held_back, "It rolled to invade and held back")


func test_early_invasions_are_milder() -> void:
	check(not Wars.dares_invade(_side(&"swordsman", 4), _side(&"swordsman", 3), true), "1.33× is not enough early")
	check(Wars.dares_invade(_side(&"swordsman", 4), _side(&"swordsman", 3), false), "But it is later")
	check_eq([Wars.is_early(40, Difficulty.Level.EASY), Wars.is_early(41, Difficulty.Level.EASY)], [true, false], "Dễ: 40 turns")
	check_eq([Wars.is_early(30, Difficulty.Level.NORMAL), Wars.is_early(31, Difficulty.Level.NORMAL)], [true, false], "Bình thường: 30")
	check_eq([Wars.is_early(20, Difficulty.Level.HARD), Wars.is_early(21, Difficulty.Level.HARD)], [true, false], "Khó: 20")
	check_eq([Wars.is_early(10, Difficulty.Level.LEGENDARY), Wars.is_early(11, Difficulty.Level.LEGENDARY)], [true, false], "Huyền thoại: 10")
	var defenders := _side(&"swordsman", 3).power()
	var power_of := func(soldiers: int) -> float: return _side(&"swordsman", 1, soldiers).power()
	var early := Wars.early_invasion_size(300, defenders, true, power_of)
	check(power_of.call(early) <= defenders * Wars.EARLY_POWER_CAP, "Early: at most 1.9× our power")
	check(power_of.call(early) >= defenders * 1.5, "Still a real threat")
	check_eq(Wars.early_invasion_size(300, defenders, false, power_of), 300, "Later: everyone")


func test_early_neighbours_bring_fewer_soldiers() -> void:
	var state := _state()
	state.give_starting_army()
	state.cheat_fill_resources()  # paid upkeep: nobody deserts
	state.wars.declare_war(&"north_wolves")
	state.wars.fronts[&"north_wolves"].strength = 400
	state.wars.fronts[&"north_wolves"].turns_since_invasion = 100
	state.events.invasion_forced = &"north_wolves"
	var report := state.end_turn()
	var simulator: BattleSimulator = report.pending_invasion.simulator
	var ratio := simulator.record.sides[BattleRecord.ATTACKER].power() / simulator.record.sides[BattleRecord.DEFENDER].power()
	check(ratio <= Wars.EARLY_POWER_CAP + 0.01, "At most 1.9× (was %.2f)" % ratio)


func test_hold_keeps_a_piece_for_the_next_turn() -> void:
	var state := _state()
	var hand := state.hand
	hand.hold(0)
	check(hand.held == null, "Locked at first")
	hand.hold_unlocked = true
	check_eq(hand.upcoming.size(), PieceHand.DEFAULT_SIZE, "Next turn's pieces drawn ahead")
	var next := JSON.stringify(hand.upcoming.map(func(piece: LandPiece) -> Dictionary: return piece.to_save()))
	var kept := hand.pieces[1]
	hand.hold(1)
	check_eq(hand.held, kept, "Held")
	check_eq(hand.pieces.size(), 2, "Out of the hand")
	var other := hand.pieces[0]
	hand.hold(0)
	check_eq(hand.held, other, "Swapped")
	check_eq(hand.pieces[0], kept, "The held one came back")
	state.end_turn()
	check_eq(hand.held, other, "Still held after the turn")
	check_eq(JSON.stringify(hand.pieces.map(func(piece: LandPiece) -> Dictionary: return piece.to_save())), next,
			"The hand is what was shown")
	check_eq(hand.upcoming.size(), PieceHand.DEFAULT_SIZE, "And the next one is drawn")
	var index := hand.take_held()
	check_eq(hand.pieces[index], other, "Taken back")
	check(hand.held == null, "Slot empty")


func test_the_castle_unlocks_preview_and_hold() -> void:
	var state := _state()
	var seen: Array = []
	for level in range(1, 7):
		state.castle_level = level
		seen.append([state.hand.preview_count, state.hand.hold_unlocked])
	check_eq(seen, [[0, false], [1, false], [2, false], [3, true], [3, true], [3, true]], "Level 2: 1, 3: 2, 4: 3 + hold")
	var data := state.to_save()
	var gen := PieceGenerator.new(PieceShapeLibrary.load_all(), terrains, 9)
	var copy := KingdomState.new(BoardData.create_starting_board(12), PieceHand.new(gen), terrains,
			BuildingData.load_all(), UnitData.load_all(), 9)
	copy.load_save(JSON.parse_string(JSON.stringify(data)))
	check_eq([copy.hand.preview_count, copy.hand.hold_unlocked], [3, true], "Follows the castle after loading")


func test_hold_and_upcoming_are_saved() -> void:
	var state := _state()
	state.hand.hold_unlocked = true
	state.hand.preview_count = 2
	state.hand.hold(0)
	var data := state.to_save()
	var gen := PieceGenerator.new(PieceShapeLibrary.load_all(), terrains, 9)
	var copy := KingdomState.new(BoardData.create_starting_board(12), PieceHand.new(gen), terrains,
			BuildingData.load_all(), UnitData.load_all(), 9)
	copy.load_save(JSON.parse_string(JSON.stringify(data)))
	check_eq(JSON.stringify(copy.hand.extra_to_save()), JSON.stringify(state.hand.extra_to_save()), "Same hold and next pieces")
	data.erase("hand_extra")
	var old := KingdomState.new(BoardData.create_starting_board(12), PieceHand.new(gen), terrains,
			BuildingData.load_all(), UnitData.load_all(), 9)
	old.load_save(JSON.parse_string(JSON.stringify(data)))
	check(old.hand.held == null, "An old save holds nothing")
	check(not old.hand.hold_unlocked and old.hand.preview_count == 0, "And has nothing unlocked")
	check_eq(old.hand.upcoming.size(), PieceHand.DEFAULT_SIZE, "And draws the next pieces")
