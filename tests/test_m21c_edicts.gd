extends "res://tests/test_suite.gd"
## M21c (GDD §47c): edicts (one short goal at a time) and the ruler's renown and rank.


func _state() -> KingdomState:
	var terrains := TerrainLibrary.load_all()
	var gen := PieceGenerator.new(PieceShapeLibrary.load_all(), terrains, 1)
	var state := KingdomState.new(BoardData.create_starting_board(12), PieceHand.new(gen), terrains,
			BuildingData.load_all(), UnitData.load_all(), 3)
	state.start()
	return state


func _give(state: KingdomState, id: String) -> void:
	state.edicts.give(state, Edicts.find(id))


func test_every_edict_is_complete() -> void:
	var ids := {}
	var resources := ResourceTypeData.load_all().map(func(type: ResourceTypeData) -> String: return String(type.resource_id))
	var state := _state()
	check(Edicts.all().size() >= 20, "The list loads")
	for entry in Edicts.all():
		check(not ids.has(entry.id), "%s is unique" % entry.id)
		ids[entry.id] = true
		check(entry.phase in ["any", "clans", "realm"], "%s has a phase" % entry.id)
		check(int(entry.turns) in range(3, 8) and int(entry.renown) in range(4, 13), "%s: 3–7 turns, 4–12 renown" % entry.id)
		check(entry.amounts.size() == 1 or String(entry.text).contains("{n}"), "%s names its amount" % entry.id)
		for resource_id in entry.reward:
			check(resources.has(resource_id), "%s pays a known resource" % entry.id)
		Edicts.can_give(state, entry)


func test_an_edict_counts_pays_and_ends() -> void:
	var state := _state()
	_give(state, "recruit")
	var wanted := int(state.edicts.active.amount)
	var food := state.stockpile.get_amount(&"food")
	var done := []
	state.edicts.completed.connect(func(edict: Dictionary) -> void: done.append(edict.id))
	state.note_deed(&"built")
	check_eq(int(state.edicts.active.progress), 0, "Other deeds do not count")
	for i in wanted - 1:
		state.note_deed(&"recruited")
	check(state.edicts.is_running(), "Not there yet")
	state.note_deed(&"recruited")
	check_eq(done, ["recruit"], "Completed once")
	check(not state.edicts.is_running(), "It ended")
	check_eq(state.stockpile.get_amount(&"food"), food + 50, "Paid")
	check_eq(state.renown.points, 5, "And renown")
	state.note_deed(&"recruited")
	check_eq(state.renown.points, 5, "Never paid twice")
	check_eq(state.edicts.next_turn, state.turn + 10, "10 turns until the next one")
	state.turn += 1
	state.edicts.end_turn(state)
	check(not state.edicts.active.is_empty(), "Shown for one more turn")
	state.turn += 1
	state.edicts.end_turn(state)
	check(state.edicts.active.is_empty(), "Then gone")


func test_running_out_of_time_costs_nothing() -> void:
	var state := _state()
	_give(state, "recruit")
	var held := state.stockpile.get_all().duplicate()
	var last := int(state.edicts.active.last_turn)
	state.turn = last
	state.edicts.end_turn(state)
	check(state.edicts.is_running(), "Still running on its last turn")
	check_eq(state.edicts.turns_left(last), 1, "One turn left")
	state.turn = last + 1
	state.edicts.end_turn(state)
	check_eq(int(state.edicts.active.status), Edicts.Status.EXPIRED, "Out of time")
	check_eq(state.stockpile.get_all(), held, "Nothing lost")
	check_eq(state.renown.points, 0, "No renown lost")
	state.turn = last + 7
	state.edicts.end_turn(state)
	check(not state.edicts.is_running(), "Not yet")
	state.turn = last + 8
	state.edicts.end_turn(state)
	check(state.edicts.is_running(), "The next one comes")
	check(state.edicts.active.id != "recruit", "Another one")


func test_only_goals_that_can_be_worked_on() -> void:
	var state := _state()
	for id in ["take_town", "hold_towns", "clear_rebels", "forge", "win_battle", "spar", "memory"]:
		check(not Edicts.can_give(state, Edicts.find(id)), "%s cannot be done now" % id)
	check(Edicts.can_give(state, Edicts.find("plant_forest")), "Land can always be placed")
	check(Edicts.can_give(state, Edicts.find("recruit")), "There are free squad slots")
	state.tutorial.start(state)
	state.turn = 5
	state.edicts.end_turn(state)
	check(state.edicts.active.is_empty(), "None during the tutorial")


func test_real_actions_are_counted() -> void:
	var state := _state()
	_give(state, "expand_land")
	var placed := false
	for y in state.board.height:
		for x in state.board.width:
			if not placed and state.place_piece(0, Vector2i(x, y)) == PlacementRules.Result.OK:
				placed = true
	check(placed, "A piece fits somewhere")
	check_eq(int(state.edicts.active.progress), 1, "A placed piece counts")
	state.give_starting_resources()
	var clan: StringName = &""
	for id in state.diplomacy.clans:
		if state.diplomacy.in_reach(id):
			clan = id
	_give(state, "gift")
	check_eq(state.diplomacy.give_gift(state.stockpile, clan, {&"food": 40}), Diplomacy.GiftResult.OK, "A gift")
	check_eq(int(state.edicts.active.progress), 1, "A gift counts")


func test_holding_towns_restarts_after_a_loss() -> void:
	var state := _state()
	_give(state, "hold_towns")
	state.note_deed(&"held_turn")
	state.note_deed(&"held_turn")
	state.note_deed(&"town_lost")
	check_eq(int(state.edicts.active.progress), 0, "A lost town starts it over")


func test_ranks_follow_renown() -> void:
	check_eq(Renown.RANK_NAMES.size(), Renown.RANK_POINTS.size(), "A threshold per rank")
	var renown := Renown.new()
	var seen := []
	renown.promoted.connect(func(rank: int) -> void: seen.append(rank))
	renown.add(59)
	check_eq(renown.rank(), 0, "Trấn chủ")
	renown.add(1)
	renown.add(500)
	check_eq(seen, [1, 4], "Told once per rise, even over several ranks")
	check_eq(renown.next_points(), 900, "Vương at 900")
	renown.add(1000)
	check_eq(renown.next_points(), 0, "The top")
	renown.honor_clan(&"a", 2)
	var before := renown.points
	renown.honor_clan(&"a", 2)
	check_eq(renown.points, before, "A clan counts once")


func test_the_ruler_carries_the_rank() -> void:
	var state := _state()
	check_eq(state.ruler_title(), "Chúa công · Trấn chủ", "The default name")
	state.ruler = Ruler.from_preset(0, "Minh")
	state.renown.add(160)
	check_eq(state.ruler_title(), "Thái thú Minh", "The rank in front of the name")
	state.victory.emperor = true
	check_eq(state.ruler_title(), "Hoàng đế Minh", "Crowned")


func test_saved_and_counted_for_old_saves() -> void:
	var state := _state()
	_give(state, "win_battle")
	state.renown.add(70)
	state.renown.honored.append(&"someone")
	var data: Dictionary = JSON.parse_string(JSON.stringify(state.to_save()))
	var loaded := _state()
	loaded.load_save(data)
	check_eq(loaded.renown.points, 70, "Points")
	check_eq(loaded.renown.honored, [&"someone"] as Array[StringName], "Honored clans")
	check_eq(loaded.edicts.text(), state.edicts.text(), "The running edict")
	loaded.note_deed(&"battle_won", int(loaded.edicts.active.amount))
	check(not loaded.edicts.is_running(), "It can still be finished")
	data.erase("renown")
	data.erase("edicts")
	data.castle_level = 3
	data.stats.battles_won = 5
	var old := _state()
	old.load_save(data)
	check_eq(old.renown.points, 30, "Battles and castle levels so far")
	check(old.edicts.active.is_empty(), "No edict yet")


func test_the_turn_gives_the_first_edict() -> void:
	var state := _state()
	state.raid = null
	KingdomState.edicts_on = true
	state.end_turn()
	check(state.edicts.active.is_empty(), "None on turn 2")
	state.end_turn()
	KingdomState.edicts_on = false
	check(state.edicts.is_running(), "The first on turn 3")
