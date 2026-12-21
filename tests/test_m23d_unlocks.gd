extends "res://tests/test_suite.gd"
## M23d: the game opens part by part for new players (GDD §49d).


func _state(gradual: bool = true) -> KingdomState:
	var terrains := TerrainLibrary.load_all()
	var gen := PieceGenerator.new(PieceShapeLibrary.load_all(), terrains, 1)
	var state := KingdomState.new(BoardData.create_starting_board(12), PieceHand.new(gen), terrains,
			BuildingData.load_all(), UnitData.load_all(), 3)
	state.setup_new_game({"tutorial": false, "gradual": gradual})
	state.give_starting_resources()
	state.give_starting_army()
	state.start()
	return state


func _add_squads(state: KingdomState, total: int) -> void:
	while state.army.count_squads() < total:
		state.army.add_squad(&"swordsman", 10)


func test_off_means_everything_open() -> void:
	var state := _state(false)
	for part in Unlocks.PARTS:
		check(state.unlocks.is_open(part), "%s open" % part)
	state.unlocks.update(state)
	check_eq(state.unlocks.current(), &"", "Nobody introduces anything")
	check(state.unlocks.all_open(), "All open")


func test_parts_open_on_their_turn() -> void:
	var state := _state()
	state.unlocks.update(state)
	for turn in range(1, 9):
		state.turn = turn
		state.unlocks.update(state)
		for part in Unlocks.PARTS:
			check_eq(state.unlocks.is_open(part), turn >= Unlocks.PARTS[part], "%s on turn %d" % [part, turn])
	check(state.unlocks.all_open(), "Everything by turn 8")
	check_eq(state.unlocks.waiting, [Unlocks.OFFICERS, Unlocks.DIPLOMACY, Unlocks.PEOPLE, Unlocks.GAMES,
			Unlocks.POLICIES] as Array[StringName], "Each introduced once, events without a word")


func test_end_turn_opens_them() -> void:
	var state := _state()
	state.end_turn()
	check(not state.unlocks.is_open(Unlocks.OFFICERS), "Turn 2: not yet")
	state.end_turn()
	check(state.unlocks.is_open(Unlocks.OFFICERS), "Turn 3: open")


func test_doing_well_opens_sooner() -> void:
	var state := _state()
	state.unlocks.update(state)
	check(not state.unlocks.is_open(Unlocks.OFFICERS), "The starting squads are not enough")
	_add_squads(state, 4)
	state.unlocks.update(state)
	check(state.unlocks.is_open(Unlocks.OFFICERS), "Four squads: officers")
	check(not state.unlocks.is_open(Unlocks.DIPLOMACY), "Not diplomacy")
	_add_squads(state, 5)
	state.unlocks.update(state)
	check(state.unlocks.is_open(Unlocks.DIPLOMACY), "Five squads: diplomacy")
	for i in 3:
		state.generals.generals.append(state.generals.generate(1))
	state.unlocks.update(state)
	check(state.unlocks.is_open(Unlocks.GAMES), "Three officers: the mini games")
	check(not state.unlocks.is_open(Unlocks.POLICIES), "No rank yet")
	state.renown.points = Renown.RANK_POINTS[1]
	state.unlocks.update(state)
	check(state.unlocks.is_open(Unlocks.POLICIES), "First rank: policies")
	var castle := _state()
	castle.castle_level = 2
	castle.unlocks.update(castle)
	check(castle.unlocks.is_open(Unlocks.EVENTS) and castle.unlocks.is_open(Unlocks.DIPLOMACY),
			"Castle level 2: events and diplomacy")


func test_moments_wait_for_the_real_thing() -> void:
	var state := _state()
	state.finds.marks.clear()
	state.turn = 9
	state.unlocks.update(state)
	check(not state.unlocks.waiting.has(Unlocks.FINDS), "Nothing on the map: nothing to say")
	state.finds._add(Vector2i(4, 4), MapFinds.EVENT)
	state.unlocks.update(state)
	check(state.unlocks.waiting.has(Unlocks.FINDS), "The first mark is introduced")


func test_introduced_and_open_all() -> void:
	var state := _state()
	state.turn = 5
	state.unlocks.update(state)
	check_eq(state.unlocks.current(), Unlocks.OFFICERS, "Oldest first")
	state.unlocks.introduced(Unlocks.OFFICERS)
	check_eq(state.unlocks.current(), Unlocks.DIPLOMACY, "Then the next")
	var newly: Array[StringName] = []
	state.unlocks.opened.connect(func(part: StringName) -> void: newly.append(part))
	state.unlocks.open_all()
	check(state.unlocks.all_open(), "Mở hết")
	check_eq(state.unlocks.current(), &"", "Without introductions")
	check_eq(newly, [Unlocks.PEOPLE, Unlocks.GAMES, Unlocks.POLICIES] as Array[StringName], "Only those still closed")


func test_locked_parts_stay_quiet() -> void:
	var state := _state()
	var events := state.events.events
	var clan_event: EventData = null
	var request: EventData = null
	var plain: EventData = null
	for id: StringName in events:
		var event: EventData = events[id]
		if event.needs_clan:
			clan_event = event
		elif event.officer_request != &"":
			request = event
		else:
			plain = event
	check(not state.unlocks.allows_event(plain), "No events before they open")
	state.unlocks.seen.append(Unlocks.EVENTS)
	check(state.unlocks.allows_event(plain), "Then the plain ones")
	check(not state.unlocks.allows_event(clan_event), "Clans later")
	check(not state.unlocks.allows_event(request), "Wishes later")
	check(not state.unlocks.allows_deed("trade") and not state.unlocks.allows_deed("spars_won"), "Edicts too")
	check(state.unlocks.allows_deed("built"), "Building is always there")
	# A hostile neighbor waits until the player has met the clans.
	for id: StringName in state.diplomacy.clans:
		state.diplomacy.change_relation(id, -200, Diplomacy.MEMORY_EVENT)
	var rng := RandomNumberGenerator.new()
	state.wars.calm = true
	for i in 60:
		check(state.wars.end_turn(rng, 1).is_empty(), "No war while calm")


func test_saved_and_older_saves_open() -> void:
	var state := _state()
	state.turn = 5
	state.unlocks.update(state)
	var data: Dictionary = JSON.parse_string(JSON.stringify(state.to_save()))
	var loaded := _state(false)
	loaded.load_save(data)
	check_eq(loaded.unlocks.seen, state.unlocks.seen, "Same parts")
	check_eq(loaded.unlocks.waiting, state.unlocks.waiting, "Same introductions")
	check(not loaded.unlocks.is_open(Unlocks.PEOPLE), "Still closed")
	data.erase("unlocks")
	var older := _state()
	older.load_save(data)
	check(older.unlocks.is_open(Unlocks.POLICIES), "Older saves: everything open")


func test_every_part_is_told_by_both() -> void:
	var parts: Array[StringName] = []
	parts.assign(Unlocks.PARTS.keys())
	parts.append_array(Unlocks.MOMENTS)
	for part in parts:
		if Unlocks.SILENT.has(part):
			continue
		check(Unlocks.TITLES.has(part), "%s has a title" % part)
		for speaker in [Counselor.LINH_NHI, Counselor.TU_UYEN]:
			var lines := Counsel.tutorial_lines("unlock_" + part, speaker)
			check(lines.size() == 1, "%s by %s" % [part, speaker])
			if not lines.is_empty():
				check(not String(lines[0].text).contains("bạn"), "%s by %s never says bạn" % [part, speaker])


func test_setting_is_remembered() -> void:
	var before := GameSettings.file_path
	var path := "user://test_m23d_settings.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	GameSettings.use_file(path)
	check(GameSettings.gradual_unlock(), "On for the first game")
	GameSettings.set_gradual_unlock(false)
	GameSettings.use_file(path)
	check(not GameSettings.gradual_unlock(), "Remembered")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	GameSettings.use_file(before)
