extends "res://tests/test_suite.gd"
## M23c (GDD §49c): finds hidden in the wild land, marks on our land, dungeons and the bandits that
## come out of them.

var terrains := TerrainLibrary.load_all()


## A 12×12 kingdom; `all_ours`: every cell is owned grass.
func _state(all_ours: bool = false) -> KingdomState:
	KingdomState.finds_on = true
	var state := KingdomState.new(BoardData.create_starting_board(12), PieceHand.new(PieceGenerator.new(
			PieceShapeLibrary.load_all(), terrains, 1)), terrains, BuildingData.load_all(), UnitData.load_all(), 3)
	state.start()
	if all_ours:
		for cell in state.board.get_all_cells():
			if cell.building_id != BoardData.CASTLE_ID:
				state.board.set_land(cell.coord, &"grass", false)
	return state


func _squads(state: KingdomState, unit_id: StringName, count: int) -> Array[Army.Squad]:
	var result: Array[Army.Squad] = []
	for i in count:
		state.army.add_squad(unit_id, state.units[unit_id].squad_size)
		result.append(state.army.squads.back())
	return result


func _mark(state: KingdomState, kind: StringName, coord := Vector2i(2, 2)) -> MapFinds.Mark:
	return state.finds._add(coord, kind, &"map_traveler" if kind == MapFinds.EVENT else &"")


func test_finds_lie_in_the_wild_and_are_uncovered() -> void:
	var state := _state()
	check(state.finds.hidden.size() >= 4, "Several finds in a new game (%d)" % state.finds.hidden.size())
	for coord in state.finds.hidden:
		check(not state.board.get_cell(coord).owned, "Only in wild land")
	state.finds.hidden = {Vector2i(1, 1): MapFinds.VILLAGE, Vector2i(2, 1): MapFinds.DUNGEON}
	var found := state.finds.uncover([Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1)] as Array[Vector2i])
	check_eq([found.size(), found[0].event_id, found[1].kind], [2, MapFinds.VILLAGE_EVENT, MapFinds.DUNGEON], "Both show")
	check(state.finds.hidden.is_empty() and state.finds.mark_at(Vector2i(1, 1)) == found[0], "As marks on the map")
	KingdomState.finds_on = false


func test_marks_come_about_every_four_turns_and_leave() -> void:
	var state := _state(true)
	var finds := state.finds
	var born := 0
	for turn in range(2, 42):
		var before := finds.marks.duplicate()
		finds.end_turn(state.board, turn)
		born += finds.marks.filter(func(mark: MapFinds.Mark) -> bool: return not before.has(mark)).size()
		check(finds.marks.filter(func(mark: MapFinds.Mark) -> bool: return mark.kind == MapFinds.DUNGEON).size() <= 1, "One dungeon")
	check(born >= 8 and born <= 13, "About one every four turns (%d in 40)" % born)
	finds.marks.clear()
	finds.next_turn = 1000
	_mark(state, MapFinds.TREASURE)
	for i in MapFinds.LIFE[MapFinds.TREASURE]:
		check(finds.end_turn(state.board, 50).is_empty(), "A treasure does no harm")
	check(finds.marks.is_empty(), "And leaves by itself")
	KingdomState.finds_on = false


func test_a_neglected_dungeon_becomes_a_bandit_zone_even_in_the_realm() -> void:
	for realm_phase in [false, true]:
		var state := _state(true)
		state.realm.active = realm_phase
		state.finds.next_turn = 1000
		state.uprising.next_allowed_turn = 1000
		_mark(state, MapFinds.DUNGEON).turns_left = 2
		state.finds.end_turn(state.board, 5)
		check(not state.uprising.is_active(), "Still a turn left")
		var poured := state.finds.end_turn(state.board, 6)
		check_eq(poured, [Vector2i(2, 2)] as Array[Vector2i], "Then they come out")
		check(state.uprising.pour_out(state.board, poured[0]), "And take land")
		check_eq(state.uprising.cells.size(), 9, "3×3 around it")
		state.uprising.end_turn(state.board, 7, false, not realm_phase)
		state.uprising.end_turn(state.board, 8, false, not realm_phase)
		check(state.uprising.cells.size() > 9, "The zone spreads (realm: %s)" % realm_phase)
	KingdomState.finds_on = false


func test_bandits_out_of_a_dungeon_are_twice_as_many() -> void:
	var counts := {}
	for from_dungeon in [false, true]:
		var state := _state(true)
		state.uprising.start(state.board)
		check(not state.uprising.from_dungeon, "An ordinary zone")
		if from_dungeon:
			state.uprising.clear(state.board, 5)
			state.uprising.pour_out(state.board, Vector2i(2, 2))
			state.uprising.cleared = 0
			var copy := Uprising.new()
			copy.load_save(JSON.parse_string(JSON.stringify(state.uprising.to_save())), state.board)
			check(copy.from_dungeon, "Saved")
		state.start_expedition(null, null, _squads(state, &"royal_swordguard", 3))
		var again := Expedition.from_save(JSON.parse_string(JSON.stringify(state.expedition.to_save(state))), state)
		check_eq(again.enemy_scale, state.expedition.enemy_scale, "The expedition keeps it in a save")
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		var units: Array[int] = []
		for i in 6:
			units.append(state.expedition._enemy_side(state, rng, false).units.size())
			rng.seed = 8 + i
		counts[from_dungeon] = units
		state.uprising.clear(state.board, 9)
		check(not state.uprising.from_dungeon, "Over once cleared")
	for i in 6:
		check_eq(counts[true][i], counts[false][i] * 2, "Twice the units")
	KingdomState.finds_on = false


func test_no_zone_starts_by_itself_in_the_realm() -> void:
	var state := _state(true)
	state.uprising.next_allowed_turn = 0
	state.uprising.chance_scale = 100.0
	check_eq(state.uprising.end_turn(state.board, 60, false, false), &"", "Not in the realm")
	check_eq(state.uprising.end_turn(state.board, 60, false), &"started", "But before it")
	KingdomState.finds_on = false


func test_treasures_and_events_open() -> void:
	var state := _state(true)
	var items := 0
	for i in 40:
		var held := state.stockpile.get_all().duplicate()
		var found := state.take_treasure(_mark(state, MapFinds.TREASURE))
		if found.item != null:
			items += 1
		for resource_id: StringName in found.amounts:
			check_eq(state.stockpile.get_amount(resource_id), held.get(resource_id, 0) + found.amounts[resource_id], "Paid")
		check(found.item != null or not found.amounts.is_empty(), "Never empty")
	check(items > 0 and items < 20, "Sometimes an item (%d)" % items)
	state.open_find_event(_mark(state, MapFinds.EVENT))
	check_eq(state.events.current_event().event_id, &"map_traveler", "The event to answer now")
	check(state.finds.marks.is_empty(), "Its mark is gone")
	for event_id in MapFinds.LAND_EVENTS + ([MapFinds.VILLAGE_EVENT, MapFinds.SHRINE_EVENT] as Array[StringName]):
		check(state.events.events.has(event_id) and state.events.events[event_id].scripted, "%s only from the map" % event_id)
	KingdomState.finds_on = false


func test_dungeons_grow_with_the_castle_past_an_expedition() -> void:
	for level in range(1, 7):
		check(Dungeon.floors_for(level) > Expedition.stages_for(level), "Castle %d: more floors" % level)
		check(Dungeon.waves_for(level) > Expedition.ambushes_for(level), "Castle %d: more waves" % level)
	check(Dungeon.floors_for(6) > Dungeon.floors_for(1), "Deeper with a greater castle")
	check(Dungeon.floor_loot(2, 1)[&"food"] > Dungeon.floor_loot(0, 1)[&"food"], "More loot below")


func test_a_floor_heals_only_a_part_and_the_loot_comes_home() -> void:
	var state := _state(true)
	var team := _squads(state, &"royal_swordguard", 3)
	var full := state.units[&"royal_swordguard"].squad_size
	for squad in team:
		squad.soldiers = roundi(full * 0.6)
	var mark := _mark(state, MapFinds.DUNGEON)
	check_eq(state.start_dungeon(mark, null, team), KingdomState.ExpeditionResult.OK, "Off they go")
	var food := state.stockpile.get_amount(&"food")
	var report := state.run_dungeon_floor()
	check(report.won and not report.finished, "The first floor is won, another below")
	check_eq(report.battles.size(), Dungeon.waves_for(1), "Every wave fought")
	check(report.healed > 0 and team[0].soldiers < full, "Healed, not to full")
	check_eq(state.stockpile.get_amount(&"food"), food, "The loot is not ours yet")
	var rewards := state.leave_dungeon()
	check_eq(state.stockpile.get_amount(&"food"), food + rewards.resources[&"food"], "Until they are home")
	check(state.finds.marks.is_empty() and state.finds.cleared == 0 and rewards.scrolls == 0, "The dungeon is gone, not cleared")
	KingdomState.finds_on = false


func test_a_lost_floor_costs_the_loot_and_half_the_team() -> void:
	var state := _state(true)
	state.castle_level = 6
	var team := _squads(state, &"swordsman", 2)
	var general := state.generals.generate(1)
	state.generals.add(general)
	state.start_dungeon(_mark(state, MapFinds.DUNGEON), general, team)
	state.dungeon.stage = 5
	state.dungeon.resources[&"food"] = 100
	var food := state.stockpile.get_amount(&"food")
	var report := state.run_dungeon_floor()
	check(not report.won and report.finished, "Lost")
	check_eq(state.stockpile.get_amount(&"food"), food, "No loot")
	check_eq(state.army.squads.size(), 2, "Both squads came back")
	check(team[0].soldiers >= 1 and team[0].soldiers <= ceili(state.units[&"swordsman"].squad_size / 2.0), "With half their soldiers")
	check(general.wounded_turns > 0 and state.generals.generals.has(general), "The general is wounded, not dead")
	check_eq(state.finds.marks.size(), 1, "The dungeon is still there")
	check(state.dungeon == null and not team[0].away and not general.away, "Everyone is home")
	KingdomState.finds_on = false


func test_finds_are_saved_and_move_with_the_board() -> void:
	var state := _state()
	_mark(state, MapFinds.EVENT)
	state.finds.cleared = 2
	var data: Dictionary = JSON.parse_string(JSON.stringify(state.finds.to_save()))
	var copy := MapFinds.new()
	copy.load_save(data, state.board, 5)
	check_eq(copy.hidden, state.finds.hidden, "Hidden finds")
	check_eq([copy.marks[0].coord, copy.marks[0].event_id, copy.cleared], [Vector2i(2, 2), &"map_traveler", 2], "Marks")
	copy.shift(Vector2i(2, 0))
	check_eq(copy.marks[0].coord, Vector2i(4, 2), "Shifted")
	var old := MapFinds.new()
	old.load_save({}, state.board, 30)
	check(not old.hidden.is_empty() and old.next_turn > 30, "An older save gets finds too")
	KingdomState.finds_on = false
