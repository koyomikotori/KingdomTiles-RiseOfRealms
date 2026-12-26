extends "res://tests/test_suite.gd"
## M27g (GDD §53g): the time of day follows the hand, the lamps, the night between two turns.

const TEST_SETTINGS := "user://test_day_settings.cfg"

var terrains := TerrainLibrary.load_all()


func _state() -> KingdomState:
	var gen := PieceGenerator.new(PieceShapeLibrary.load_all(), terrains, 1)
	var state := KingdomState.new(BoardData.create_starting_board(12), PieceHand.new(gen), terrains,
			BuildingData.load_all(), UnitData.load_all(), 3)
	state.start()
	return state


func _hour(state: KingdomState) -> int:
	return DayCycle.phase_of(state.hand.pieces.size(), state.hand.hand_size)


func test_the_day_follows_the_pieces() -> void:
	var state := _state()
	for phase: int in [DayCycle.Phase.MORNING, DayCycle.Phase.NOON, DayCycle.Phase.AFTERNOON]:
		check_eq(_hour(state), phase, "Hour %d" % phase)
		state.hand.take(0)
	check_eq(_hour(state), DayCycle.Phase.DUSK, "Nothing left to place")
	state.hand.draw_extra(1)
	check_eq(_hour(state), DayCycle.Phase.AFTERNOON, "A gift piece")
	state.end_turn()
	check_eq(_hour(state), DayCycle.Phase.MORNING, "A new day")
	state.hand.draw_extra(2)
	check_eq(_hour(state), DayCycle.Phase.MORNING, "Never before morning")


func test_only_lived_in_buildings_light_up() -> void:
	var state := _state()
	var lamps := DayCycle.board_lamps(state.board)
	var homes := 0
	for cell in state.board.get_all_cells():
		if cell.has_building() and cell.coord == cell.building_origin and not cell.is_idle():
			homes += 1
	check(homes > 0, "At least the castle")
	check_eq(lamps.size(), homes, "One light each")
	for cell in state.board.get_all_cells():
		if cell.has_building():
			cell.disabled_turns = 2
	check_eq(DayCycle.board_lamps(state.board).size(), 0, "Closed: dark")


func test_the_night_ends_the_turn_once() -> void:
	var overlay := DayOverlay.new()
	overlay.set_phase(DayCycle.Phase.DUSK)
	var night := NightScene.new()
	var seen: Array[String] = []
	night.dawned.connect(func() -> void: seen.append("dawn"))
	night.finished.connect(func() -> void: seen.append("done"))
	night.start(overlay, Rect2(0, 0, 800, 600), func() -> Dictionary:
		seen.append("midnight %.1f" % overlay.darkness())
		return {"title": "Lượt 2", "line": "Mùa Xuân"})
	for i in 60:
		if not seen.has("done"):
			night.advance(0.05)
	check_eq(seen, ["midnight 1.0", "dawn", "done"] as Array[String], "In order, once")
	check(overlay.darkness() < 0.01, "Bright again")
	overlay.free()


func test_skipping_still_ends_the_turn() -> void:
	for before: float in [0.1, 0.9, 1.4]:
		var overlay := DayOverlay.new()
		var night := NightScene.new()
		var count := [0, 0]
		night.finished.connect(func() -> void: count[1] += 1)
		night.start(overlay, Rect2(0, 0, 800, 600), func() -> Dictionary:
			count[0] += 1
			return {"title": "", "line": ""})
		var gone := 0.0
		while gone < before:
			night.advance(0.05)
			gone += 0.05
		night.skip()
		night.skip()
		check_eq(count, [1, 1], "Skipped at %.1f" % before)
		overlay.free()


func test_a_skipped_night_after_a_quiet_turn_gets_bright_again() -> void:
	for before: float in [0.1, 0.9, 1.4]:
		var overlay := DayOverlay.new()
		overlay.set_phase(DayCycle.Phase.MORNING, false)
		var night := NightScene.new()
		night.start(overlay, Rect2(0, 0, 800, 600), func() -> Dictionary: return {"title": "", "line": ""})
		var gone := 0.0
		while gone < before:
			night.advance(0.05)
			gone += 0.05
		night.skip()
		# No piece was placed: the new morning is the phase the old day already had.
		overlay.set_phase(DayCycle.Phase.MORNING, false)
		check(overlay._tint_now().is_equal_approx(DayOverlay.TINTS[DayCycle.Phase.MORNING]), "Morning light, skipped at %.1f" % before)
		check(overlay.darkness() < 0.01, "Lamps out")
		overlay.free()


func test_torches_come_from_the_enemys_side() -> void:
	var night := NightScene.new()
	night.area = Rect2(0, 50, 1000, 600)
	for i in NightScene.TORCHES:
		check(night.torch_position(i, ClanData.Direction.NORTH, 1.0).y < 250.0, "North")
		check(night.torch_position(i, ClanData.Direction.SOUTH, 1.0).y > 450.0, "South")
		check(night.torch_position(i, ClanData.Direction.EAST, 1.0).x > 800.0, "East")
		check(night.torch_position(i, ClanData.Direction.WEST, 1.0).x < 200.0, "West")
	night.free()


func test_the_fanfare_waits_for_the_morning() -> void:
	var fanfare := Fanfare.new()
	fanfare.waiting = true
	fanfare.rank_reached("Bá tước", "")
	fanfare._process(10.0)
	check(fanfare.is_playing() and fanfare._age == 0.0, "Kept")
	fanfare.waiting = false
	fanfare._process(0.05)
	check(fanfare._age > 0.0, "Then shown")
	fanfare.free()


func test_the_setting() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	GameSettings.use_file(TEST_SETTINGS)
	check(GameSettings.day_night(), "On at first")
	GameSettings.set_day_night(false)
	GameSettings.use_file(TEST_SETTINGS)
	check(not GameSettings.day_night() and not NightScene.wanted(), "Remembered")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	GameSettings.use_file(GameSettings.PATH)
