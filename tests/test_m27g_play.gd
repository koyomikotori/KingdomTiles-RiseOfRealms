extends "res://tests/test_suite.gd"
## Early-game fixes after the M27g playtest: people grow faster with merged homes, a small lake and
## mountain on the starting board, challenges answered on the way, cues of the map's marks, decisions
## that do not stop the battle.

var terrains := TerrainLibrary.load_all()


func _state() -> KingdomState:
	var gen := PieceGenerator.new(PieceShapeLibrary.load_all(), terrains, 1)
	var state := KingdomState.new(BoardData.create_starting_board(12), PieceHand.new(gen), terrains,
			BuildingData.load_all(), UnitData.load_all(), 3)
	state.start()
	state.cheat_fill_resources()
	return state


func _squads(state: KingdomState, unit_id: StringName, count: int) -> Array[Army.Squad]:
	var result: Array[Army.Squad] = []
	for i in count:
		state.army.add_squad(unit_id, state.units[unit_id].squad_size)
		result.append(state.army.squads.back())
	return result


func test_merged_homes_grow_faster() -> void:
	var state := _state()
	var board := state.board
	state.castle_level = 4
	var shares: Array[float] = [0.04, 0.06, 0.08]
	for i in 3:
		if i > 0:
			var side := i + 1
			var corner := Vector2i(0, (i - 1) * 3)
			for y in side:
				for x in side:
					board.set_land(corner + Vector2i(x, y), &"grass", false)
			check(board.place_building([Housing.BLOCK, Housing.QUARTER][i - 1], corner, Vector2i.ONE * side), "Placed")
		state.population.people = roundi(Population.room(state) * 0.7)
		check_eq(state.population.growth(state), roundi(10 + state.population.people * shares[i]), "10 + %d%%" % roundi(shares[i] * 100))
	for cell in board.get_building_cells(Vector2i(0, 3)):
		cell.building_turns = 1
	check_eq(Housing.biggest(board), Housing.BLOCK, "One still being built does not count")


func test_the_starting_board_has_little_water_and_rock() -> void:
	for i in 60:
		var board := BoardData.create_starting_board(12, 2, 1, i * 7919 + 1)
		var counts := {&"lake": 0, &"mountain": 0}
		for cell in board.get_all_cells():
			if BoardData.is_fixed(cell):
				counts[cell.terrain_id] += 1
		check_eq([counts[&"lake"], counts[&"mountain"]], [4, 9], "Seed %d: one small lake, one small mountain" % i)


func test_old_saves_keep_their_world() -> void:
	var old := BoardData.world_features(7, 1)
	var fresh := BoardData.world_features(7)
	check(old != fresh, "Another map now")
	var data: Dictionary = JSON.parse_string(JSON.stringify(BoardData.create_starting_board(12, 2, 1, 7).to_save()))
	check_eq(BoardData.from_save(data).feature_version, BoardData.FEATURE_VERSION, "Saved with the board")
	data.erase("feature_version")
	var board := BoardData.from_save(data)
	check_eq(board.feature_version, 1, "A save from before")
	board.expand(Vector2i.UP, 2)
	board.reveal_features(Rect2i(0, 0, board.width, 2))
	for x in board.width:
		check_eq(board.get_cell(Vector2i(x, 0)).terrain_id, old.get(Vector2i(x, -2), &""), "The old world at %d" % x)


func test_a_challenge_waits_for_the_answer() -> void:
	var state := _state()
	state.castle_level = 3
	state.uprising.start(state.board)
	var general := state.generals.generate(5)
	state.generals.add(general)
	state.start_expedition(general, null, _squads(state, &"royal_swordguard", 5))
	var trip := state.expedition
	var report := {}
	for i in 60:
		var stage := trip.stage
		report = state.end_turn()
		if report.challenge:
			check_eq(trip.stage, stage, "The stage waits")
			break
		if state.expedition == null:
			state.uprising.start(state.board)
			for officer in state.generals.generals:
				officer.wounded_turns = 0
			if state.generals.generals.is_empty():
				general = state.generals.generate(5)
				state.generals.add(general)
			state.start_expedition(state.generals.generals[0], null, _squads(state, &"royal_swordguard", 5))
		trip = state.expedition
	check(report.challenge, "Sooner or later someone bars the way")
	if not report.challenge:
		return
	check(report.expedition.is_empty(), "Nothing fought yet")
	var scene := trip.standoff(state)
	check_eq(scene.sides[1].general_name, trip.challenger.name, "They stand before the team")
	var result := state.answer_challenge(false)
	check(trip.challenger == null, "Answered")
	check_eq([result.duel.accepted, result.team_morale], [false, Expedition.DECLINE_MORALE], "Refusing costs morale")
	check(not result.battles.is_empty(), "And the stage is fought")


func test_a_beaten_challenger_leaves_their_best_piece() -> void:
	var state := _state()
	state.castle_level = 3
	state.uprising.start(state.board)
	var won := 0
	var armed := 0
	for i in 40:
		var trip := Expedition.new()
		trip.general = state.generals.generate(5)
		trip.general.might = 40
		trip.general.command = 40
		trip.squads = _squads(state, &"royal_swordguard", 1)
		trip.stage = 3
		while not trip.roll_challenge(state, state.rng):
			pass
		var gear := trip.challenger.items.values()
		armed += int(not gear.is_empty())
		var battles: Array[BattleRecord] = []
		var duel := trip._face_challenger(state, state.rng, true, battles, 0, 0)
		if duel.won:
			won += 1
			check_eq(trip.items.size(), mini(1, gear.size()), "One piece, if they wore any")
			for item: Item in gear:
				check(item.rarity <= duel.loot.rarity, "The best one")
	check(won > 0 and armed > 0, "Some won, some armed (%d, %d)" % [won, armed])


func test_a_duel_in_a_dungeon_never_kills() -> void:
	var state := _state()
	state.castle_level = 3
	var general := state.generals.generate(1)
	general.might = 0
	general.command = 0
	state.generals.add(general)
	var mark := state.finds._add(Vector2i(5, 4), MapFinds.DUNGEON)
	check_eq(state.start_dungeon(mark, general, _squads(state, &"royal_swordguard", 5)), KingdomState.ExpeditionResult.OK, "In")
	state.dungeon.cleared_before = 12
	while not state.dungeon.roll_challenge(state, state.rng):
		pass
	var report := state.run_dungeon_floor(true)
	check(report.duel.accepted and report.duel.index == 0, "Fought first")
	check(not report.duel.won, "Lost")
	check(state.generals.generals.has(general) and general.wounded_turns > 0, "Wounded, not dead")
	if report.won:
		check_eq(report.battles.size(), report.waves + 1, "The duel is no wave")
	check(ExpeditionScreen.dungeon_lines(report)[0].ends_with("/%d đợt." % report.waves), "Counted apart")


func test_every_mark_has_a_cue() -> void:
	for kind: StringName in MapFinds.LIFE:
		var cue := StringName("find_%s" % kind)
		check(Sfx.EFFECTS.has(cue) and Sfx.load_stream(Sfx.SFX_DIR, cue) != null, "%s sounds" % cue)


func test_the_general_makes_orders_likelier() -> void:
	var side := BattleSide.new("ta")
	check_eq(BattleDecision.nerve(side, 0), 0.0, "Nobody leads")
	var general := General.new()
	general.might = 12
	general.command = 50
	side.general_officer = general
	check(is_equal_approx(BattleDecision.nerve(side, 1), 0.12), "Võ lực for the bold one")
	check(is_equal_approx(BattleDecision.nerve(side, 0), BattleDecision.MAX_NERVE), "Thống suất for the safe one, capped")
	side.general_fallen = true
	check_eq(BattleDecision.nerve(side, 0), 0.0, "Fallen")


func test_the_decision_panel_never_holds_a_watcher() -> void:
	var side := BattleSide.new("ta")
	var panel := DecisionPanel.new()
	panel.size = Vector2(1000, 600)
	panel.setup(BattleDecision.GENERAL_FALLEN, side, BattleSide.new("địch"))
	var answers: Array[int] = []
	panel.answered.connect(func(choice: int) -> void: answers.append(choice))
	panel.advance(DecisionPanel.TIME * 2.0, true)
	check(answers.is_empty(), "Paused: the clock waits")
	panel.advance(DecisionPanel.TIME + 0.1, false)
	check_eq(answers, [-1] as Array[int], "Time out: the machine decides")
	panel.answer(1)
	check_eq(answers.size(), 1, "Only once")
	panel.free()
	for situation in BattleDecision.SITUATIONS:
		check(DecisionPanel.SHOUTS.has(situation) and OrderCard.SCENES[situation].size() == 2, "%s has its scenes" % situation)
		for scene: Dictionary in OrderCard.SCENES[situation]:
			for key in ["ours", "foe"]:
				check(not scene.has(key) or GameArt.unit_sheet(scene[key]) != null, "Art for %s" % scene.get(key, ""))


func test_soldiers_strike_in_time_with_their_drawings() -> void:
	check_eq(SoldierFx.attack_time(0.0), 0.0, "Starts with the wind-up")
	check_eq(SoldierFx.attack_time(1.0), 2.0, "A beat is two attack frames")
	check(SoldierFx.step(0.2) == 0.0 and SoldierFx.step(1.2) > 0.0, "Winds up, then steps into the blow")
	check_eq(SoldierFx.step(0.0), SoldierFx.step(2.0), "And loops")
	var units := {}
	for unit in UnitData.load_all():
		units[unit.unit_id] = unit
	check_eq(SoldierFx.blow_of(units[&"swordsman"]), SoldierFx.Blow.SLASH, "Swords slash")
	check_eq(SoldierFx.blow_of(units[&"spearman"]), SoldierFx.Blow.THRUST, "Spears thrust")
	check_eq(SoldierFx.blow_of(units[&"archer"]), SoldierFx.Blow.NONE, "Archers have no blow")


func test_the_stronger_line_pushes_the_weaker_back() -> void:
	var units := {}
	for unit in UnitData.load_all():
		units[unit.unit_id] = unit
	for left in [0, 1]:
		var strong := BattleSide.new("Mạnh")
		var weak := BattleSide.new("Yếu")
		strong.add_unit(units[&"swordsman"], 90)
		weak.add_unit(units[&"swordsman"], 45)
		var simulator := BattleSimulator.new(strong, weak, 3)
		var view := BattleView.new()
		view.size = Vector2(1000, 500)
		view.setup(simulator, left)
		for i in 400:
			if simulator.finished:
				break
			simulator.step()
			view.update_view(BattleSimulator.TICK, [] as Array[Dictionary])
		check(view.line_shift * (1.0 if left == 0 else -1.0) > 20.0, "Side 0 gains ground from screen side %d" % left)
		check(absf(view.line_shift) <= BattleView.MAX_PUSH, "Up to a point")
		view.free()


func test_stratagems_wait_their_turn_on_screen() -> void:
	var cut := StratagemCutIn.new()
	cut.size = Vector2(1000, 500)
	var side := BattleSide.new("Ta")
	side.advisor_name = "Trần Văn"
	cut.show_stratagem(side, true, "Hỏa công", false)
	cut.show_stratagem(side, false, "Mai phục", true)
	check(cut.is_playing() and cut._queue.size() == 2, "The second waits")
	check(not cut._portrait.visible, "No portrait without an officer")
	cut._scroll._age = 60.0
	cut._process(0.01)
	check_eq(cut._queue.size(), 1, "Then takes its place")
	check(cut._scroll.center_x > 500.0, "On its own side")
	cut.clear()
	check(not cut.is_playing(), "Cleared")
	cut.free()


func test_the_rulers_decrees_reach_the_screen() -> void:
	var fanfare := Fanfare.new()
	fanfare.decree("Chiếu chỉ: Trịnh", "TUYÊN CHIẾN")
	check(fanfare.is_playing() and fanfare._scroll != null, "On a scroll")
	fanfare.skip()
	for i in 8:
		fanfare._process(0.05)
	check(not fanfare.is_playing() and fanfare._scroll == null, "And gone again")
	fanfare.free()


func test_a_duel_names_its_winner() -> void:
	var loser := BattleSide.new("a")
	var winner := BattleSide.new("b")
	winner.general_name = "Lê Đạt"
	var record := BattleRecord.new(loser, winner)
	record.winner = 1
	check_eq(ExpeditionView.duel_word(record), "LÊ ĐẠT THẮNG", "In capitals")
