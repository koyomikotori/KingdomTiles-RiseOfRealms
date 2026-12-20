extends "res://tests/test_suite.gd"
## M22c (GDD §48c): the armies' places before the charge, fleeing units and their flags, elite
## flags, the skill cut-in, the shake setting and the urgent music.

const TEST_SETTINGS := "user://test_settings.cfg"


func _unit(id: StringName) -> UnitData:
	for unit in UnitData.load_all():
		if unit.unit_id == id:
			return unit
	return null


func _general() -> General:
	var general := General.new()
	general.name = "Thử"
	general.stars = 5
	general.might = 6
	general.command = 6
	general.look = OfficerLook.from_seed("Thử")
	return general


func _state() -> KingdomState:
	var terrains := TerrainLibrary.load_all()
	var gen := PieceGenerator.new(PieceShapeLibrary.load_all(), terrains, 1)
	var state := KingdomState.new(BoardData.create_starting_board(12), PieceHand.new(gen), terrains,
			BuildingData.load_all(), UnitData.load_all(), 3)
	state.start()
	return state


func _side(state: KingdomState) -> BattleSide:
	var side := BattleSide.new("test")
	for id: StringName in [&"swordsman", &"spearman", &"archer"]:
		side.add_unit(_unit(id), 40)
	state.generals.lead_officer(side, _general())
	return side


func _view(simulator: BattleSimulator, width: float) -> BattleView:
	var view := BattleView.new()
	view.setup(simulator, BattleRecord.ATTACKER)
	view.size = Vector2(width, 560)
	view.update_view(0.0, [])
	return view


func test_the_armies_face_each_other_across_open_ground() -> void:
	var state := _state()
	for width: float in [768.0, 1024.0, 1400.0, 1900.0]:
		var simulator := BattleSimulator.new(_side(state), _side(state), 5)
		var view := _view(simulator, width)
		var middle := width * 0.5
		while simulator.time < BattleSimulator.CONTACT_TIME:
			for s in 2:
				for unit_view: BattleView.UnitView in view._views[s]:
					var ahead := (middle - unit_view.pos.x) * (1.0 if unit_view.screen_side == 0 else -1.0)
					if simulator.time < BattleSimulator.CONTACT_TIME - BattleView.CHARGE_LEAD:
						check(ahead >= BattleView.HOME_GAP - 0.01, "%s waits short of the middle (%d)" % [unit_view.unit.data.unit_id, width])
					else:
						check(ahead >= 0.0, "%s stays on its own half (%d)" % [unit_view.unit.data.unit_id, width])
			var guard: BattleView.UnitView = view._views[0].filter(func(v: BattleView.UnitView) -> bool: return v.unit.is_general_guard)[0]
			if simulator.time == 0.0:
				for unit_view: BattleView.UnitView in view._views[0]:
					check(unit_view == guard or unit_view.pos.x < guard.pos.x, "The general rides ahead")
			simulator.step()
			view.update_view(BattleSimulator.TICK, [])
		view.free()


func test_broken_units_drop_their_flag_and_run() -> void:
	var state := _state()
	var simulator := BattleSimulator.new(_side(state), _side(state), 5)
	var view := _view(simulator, 1024.0)
	simulator.record.sides[1].units[0].broken = true
	view.update_view(0.05, [])
	check_eq(view._fallen_flags.size(), 1, "One flag on the ground")
	view.update_view(0.05, [])
	check_eq(view._fallen_flags.size(), 1, "Only once")
	simulator.retreat(BattleRecord.DEFENDER)
	view.update_view(0.05, [])
	for unit_view: BattleView.UnitView in view._views[1]:
		for figure in unit_view.figures:
			check(figure.state != BattleView.Figure.State.STAND, "The losers all run")
	check(view._views[0].all(func(v: BattleView.UnitView) -> bool:
		return v.figures.any(func(f: BattleView.Figure) -> bool: return f.state == BattleView.Figure.State.STAND)), "The winners stay")
	view.free()


func test_only_elite_squads_carry_the_gold_flag() -> void:
	var unit := BattleSide.Unit.new(_unit(&"swordsman"), 20, null)
	for level in 3:
		unit.level = level
		check_eq(BattleView.is_elite(unit), Experience.SQUAD_LEVEL_NAMES[level] == "Tinh nhuệ", "Level %d" % level)


func test_the_skill_cut_in_holds_then_lets_go() -> void:
	var side := _side(_state())
	check(side.general_officer != null and side.skill != &"", "The side knows its general")
	var cut := SkillCutIn.new()
	cut.size = Vector2(1024, 560)
	cut.show_skill(BattleSide.new("no general"), true)
	check(not cut.is_playing(), "Nobody to show")
	cut.show_skill(side, true)
	cut.show_skill(side, false)
	var seconds := 0.0
	while cut.is_playing() and seconds < 10.0:
		cut.advance(0.05, 1.0)
		seconds += 0.05
	check(seconds > 1.9 and seconds < 2.3, "Two skills, a second each: %.2f" % seconds)
	cut.show_skill(side, true)
	seconds = 0.0
	while cut.is_playing() and seconds < 10.0:
		cut.advance(0.05, 4.0)
		seconds += 0.05
	check(seconds < 0.75, "Shorter at x4: %.2f" % seconds)
	cut.show_skill(side, true)
	cut.clear()
	check(not cut.is_playing(), "Skipping drops it")
	cut.free()


func test_shaking_can_be_turned_off() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	GameSettings.use_file(TEST_SETTINGS)
	check(GameSettings.screen_shake(), "On by default")
	var view := BattleView.new()
	view.shake(5.0)
	check(view.shake_offset(0.01) != Vector2.ZERO, "Shakes")
	check_eq(view.shake_offset(1.0), Vector2.ZERO, "And stops")
	GameSettings.set_screen_shake(false)
	GameSettings.use_file(TEST_SETTINGS)
	check(not GameSettings.screen_shake(), "Remembered")
	view.shake(5.0)
	check_eq(view.shake_offset(0.01), Vector2.ZERO, "Off")
	view.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	GameSettings.use_file(GameSettings.PATH)


func test_the_music_turns_urgent_when_a_side_is_nearly_broken() -> void:
	var state := _state()
	var simulator := BattleSimulator.new(_side(state), _side(state), 5)
	check(not BattleScreen.is_tense(simulator.record), "Calm at the start")
	for unit in simulator.record.sides[0].units:
		unit.soldiers *= 0.5
	check(not BattleScreen.is_tense(simulator.record), "Half are left")
	simulator.record.sides[0].units[0].broken = true
	simulator.record.sides[0].units[1].broken = true
	check(BattleScreen.is_tense(simulator.record), "Few are still fighting")
