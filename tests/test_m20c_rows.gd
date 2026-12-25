extends "res://tests/test_suite.gd"
## M20c (GDD §45c): only the front row fights, row swaps, flanking, resting, formation.

var unit_list := UnitData.load_all()


func _unit(id: StringName, row: UnitData.Row, kind := UnitData.AttackKind.MELEE, attack := 5,
		defense := 5, morale := 50) -> UnitData:
	var unit := UnitData.new()
	unit.unit_id = id
	unit.display_name = String(id)
	unit.row = row
	unit.attack_kind = kind
	unit.melee_attack = attack
	unit.melee_defense = defense
	unit.morale = morale
	unit.reload_time = 5.0
	return unit


func _rider(row := UnitData.Row.MIDDLE) -> UnitData:
	var unit := _unit(&"rider", row, UnitData.AttackKind.MELEE, 8, 5)
	unit.is_cavalry = true
	unit.charge_attack = 20
	return unit


func _archer(resist := 0.0) -> UnitData:
	var unit := _unit(&"archer", UnitData.Row.BACK, UnitData.AttackKind.BOW, 3, 3)
	unit.range_attack = 5
	unit.charge_resist = resist
	return unit


func _wall() -> UnitData:
	return _unit(&"wall", UnitData.Row.FRONT, UnitData.AttackKind.MELEE, 0, 1000, 1000)


func _side(units: Array) -> BattleSide:
	var side := BattleSide.new("test")
	for pair in units:
		side.add_unit(pair[0], pair[1])
	return side


func _run_until(simulator: BattleSimulator, seconds: float) -> void:
	while not simulator.finished and simulator.time < seconds - 0.0001:
		simulator.step()


func test_only_the_front_row_fights() -> void:
	var attacker := _side([[_unit(&"front", UnitData.Row.FRONT), 100], [_unit(&"middle", UnitData.Row.MIDDLE), 100]])
	var defender := _side([[_wall(), 100]])
	var simulator := BattleSimulator.new(attacker, defender, 3)
	simulator.player_side = BattleRecord.ATTACKER
	_run_until(simulator, 20.0)
	check(attacker.units[0].kills > 0.0, "the front row fights")
	check_eq(attacker.units[1].kills, 0.0, "the middle row waits")


func test_swapping_rows_takes_time_and_has_a_cooldown() -> void:
	var attacker := _side([[_unit(&"front", UnitData.Row.FRONT), 100], [_unit(&"middle", UnitData.Row.MIDDLE), 100]])
	var defender := _side([[_wall(), 100]])
	var simulator := BattleSimulator.new(attacker, defender, 3)
	simulator.player_side = BattleRecord.ATTACKER
	_run_until(simulator, 6.0)
	check(simulator.swap_rows(0, UnitData.Row.FRONT, UnitData.Row.MIDDLE), "swap ordered")
	check(attacker.units[0].is_moving() and attacker.units[1].is_moving(), "both rows move")
	check(not simulator.can_swap(0), "no second swap while moving")
	_run_until(simulator, 6.0 + BattleSimulator.SWAP_TIME + 0.2)
	check_eq(int(attacker.units[0].row), UnitData.Row.MIDDLE, "the old front is behind")
	check_eq(int(attacker.units[1].row), UnitData.Row.FRONT, "the middle stepped up")
	check(not simulator.can_swap(0), "cooldown")
	check(simulator.swap_wait(0) > 10.0, "cooldown about 15 s")
	var charges := simulator.record.events.filter(func(e: Dictionary) -> bool:
		return e.type == &"charge" and e.side == 0 and e.unit == 1)
	check_eq(charges.size(), 1, "the unit stepping up charges")
	var kills := attacker.units[0].kills
	_run_until(simulator, 14.0)
	check_eq(attacker.units[0].kills, kills, "the unit sent back stops fighting")
	check(attacker.units[1].kills > 0.0, "the new front fights")


func test_flankers_hit_the_rear_and_silence_archers() -> void:
	var attacker := _side([[_unit(&"front", UnitData.Row.FRONT, UnitData.AttackKind.MELEE, 5, 50), 100], [_rider(), 60]])
	var defender := _side([[_wall(), 100], [_archer(), 100]])
	var simulator := BattleSimulator.new(attacker, defender, 3)
	simulator.player_side = BattleRecord.ATTACKER
	check_eq(simulator.flankers(0), [1] as Array[int], "the rider behind may flank")
	check_eq(simulator.flank(0), 1, "one unit goes round")
	check(attacker.units[1].is_flanking(), "flanking")
	check(simulator.flankers(0).is_empty(), "once a battle")
	_run_until(simulator, BattleSimulator.CONTACT_TIME + BattleSimulator.FLANK_TIME - 0.5)
	check_eq(defender.units[1].alive(), 100, "not there yet")
	_run_until(simulator, BattleSimulator.CONTACT_TIME + BattleSimulator.FLANK_TIME + 3.0)
	check(defender.units[1].alive() < 100 or defender.units[1].broken, "the archers are hit from behind")
	check(attacker.units[1].lost() > 0, "the archers fight back")
	var volleys_before := simulator.record.events.filter(func(e: Dictionary) -> bool:
		return e.type == &"arrow_volley" and e.side == 1 and e.time > BattleSimulator.CONTACT_TIME + BattleSimulator.FLANK_TIME + 0.2)
	check(volleys_before.is_empty(), "archers stop shooting with riders among them")


func test_spears_at_the_rear_blunt_the_flank_charge() -> void:
	var losses: Array[float] = []
	for resist in [0.0, 0.8]:
		var attacker := _side([[_unit(&"front", UnitData.Row.FRONT, UnitData.AttackKind.MELEE, 5, 50), 100], [_rider(), 60]])
		var defender := _side([[_wall(), 100], [_archer(resist), 100]])
		var simulator := BattleSimulator.new(attacker, defender, 3)
		simulator.player_side = BattleRecord.ATTACKER
		simulator.flank(0)
		_run_until(simulator, BattleSimulator.CONTACT_TIME + BattleSimulator.FLANK_TIME + 0.15)
		losses.append(100.0 - defender.units[1].soldiers)
	check(losses[1] < losses[0] * 0.5, "charge resist cuts the flank charge (%s)" % [losses])


func test_units_out_of_melee_recover_morale() -> void:
	var attacker := _side([[_unit(&"front", UnitData.Row.FRONT), 100], [_unit(&"middle", UnitData.Row.MIDDLE), 100]])
	var defender := _side([[_wall(), 100]])
	var simulator := BattleSimulator.new(attacker, defender, 3)
	simulator.player_side = BattleRecord.ATTACKER
	var unit := attacker.units[1]
	_run_until(simulator, 6.0)
	unit.morale = unit.start_morale - 5.0
	unit.last_melee = simulator.time
	_run_until(simulator, 6.0 + BattleSimulator.REST_DELAY - 0.5)
	check_eq(unit.morale, unit.start_morale - 5.0, "no rest right after fighting")
	_run_until(simulator, 6.0 + BattleSimulator.REST_DELAY + 2.0)
	check(unit.morale > unit.start_morale - 5.0, "rest brings morale back")
	check(unit.morale < unit.start_morale - 3.5, "about 0.5 a second")
	_run_until(simulator, 30.0)
	check_eq(unit.morale, unit.start_morale, "never above the start")


func test_the_ai_swaps_a_tired_front() -> void:
	var tired := _unit(&"tired", UnitData.Row.FRONT, UnitData.AttackKind.MELEE, 5, 50, 50)
	var attacker := _side([[tired, 100], [_unit(&"fresh", UnitData.Row.MIDDLE), 100]])
	var defender := _side([[_wall(), 100]])
	var simulator := BattleSimulator.new(attacker, defender, 3)
	_run_until(simulator, BattleSimulator.CONTACT_TIME + 0.2)
	attacker.units[0].morale = attacker.units[0].start_morale * 0.3
	_run_until(simulator, BattleSimulator.CONTACT_TIME + BattleSimulator.AI_INTERVAL + 0.3)
	check(attacker.units[0].is_moving(), "the AI pulls the tired front back")
	# The player's own side gets no AI orders.
	var attacker2 := _side([[tired, 100], [_unit(&"fresh", UnitData.Row.MIDDLE), 100]])
	var simulator2 := BattleSimulator.new(attacker2, _side([[_wall(), 100]]), 3)
	simulator2.player_side = BattleRecord.ATTACKER
	_run_until(simulator2, BattleSimulator.CONTACT_TIME + 0.2)
	attacker2.units[0].morale = attacker2.units[0].start_morale * 0.3
	_run_until(simulator2, BattleSimulator.CONTACT_TIME + 3.0)
	check(not attacker2.units[0].is_moving() and attacker2.units[0].row == UnitData.Row.FRONT, "no AI for the player")


func test_the_ai_flanks_an_unguarded_rear() -> void:
	var attacker := _side([[_unit(&"front", UnitData.Row.FRONT, UnitData.AttackKind.MELEE, 5, 50), 100], [_rider(), 60]])
	var simulator := BattleSimulator.new(attacker, _side([[_wall(), 100], [_archer(), 100]]), 3)
	_run_until(simulator, BattleSimulator.CONTACT_TIME + 3.5)
	check(attacker.units[1].has_flanked, "riders go round archers")
	var guarded := _side([[_unit(&"front", UnitData.Row.FRONT, UnitData.AttackKind.MELEE, 5, 50), 100], [_rider(), 60]])
	var simulator2 := BattleSimulator.new(guarded, _side([[_wall(), 100], [_archer(0.8), 100]]), 3)
	_run_until(simulator2, BattleSimulator.CONTACT_TIME + 3.5)
	check(not guarded.units[1].has_flanked, "not into spears")


func test_squads_remember_their_row() -> void:
	var army := Army.new()
	army.add_squad(&"swordsman", 50)
	var squad := army.squads[0]
	squad.row = UnitData.Row.MIDDLE
	var units: Dictionary[StringName, UnitData] = {}
	for unit in unit_list:
		units[unit.unit_id] = unit
	var loaded := Army.new()
	loaded.load_save(army.to_save(), units)
	check_eq(loaded.squads[0].row, UnitData.Row.MIDDLE, "saved")
	var side := BattleSide.new("test")
	side.add_unit(units[&"swordsman"], 50, loaded.squads[0])
	check_eq(int(side.units[0].row), UnitData.Row.MIDDLE, "the battle unit stands there")
	var old := Army.new()
	var data := army.to_save()
	data[0].erase("row")
	old.load_save(data, units)
	check_eq(old.squads[0].row, -1, "older saves keep the unit type's row")


func _formation_side(army: Army) -> BattleSide:
	var units: Dictionary[StringName, UnitData] = {}
	for unit in unit_list:
		units[unit.unit_id] = unit
	var side := BattleSide.new("test")
	for squad in army.squads:
		side.add_unit(units[squad.unit_id], squad.soldiers, squad)
	return side


func test_formation_panel_moves_units() -> void:
	var army := Army.new()
	army.add_squad(&"swordsman", 50)
	army.add_squad(&"swordsman", 50)
	army.add_squad(&"spearman", 50)
	army.add_squad(&"archer", 50)
	var side := _formation_side(army)
	var panel := FormationPanel.new()
	panel.setup(side)
	panel.move_units([0], UnitData.Row.MIDDLE)
	check_eq(int(side.units[0].row), UnitData.Row.MIDDLE, "one icon moved")
	check_eq(int(side.units[1].row), UnitData.Row.FRONT, "the other stays")
	panel.move_units([3], UnitData.Row.MIDDLE)
	panel.apply_to_squads()
	check_eq(army.squads[0].row, UnitData.Row.MIDDLE, "remembered")
	check_eq(army.squads[1].row, -1, "own row = no override")
	check_eq(army.squads[3].row, UnitData.Row.MIDDLE, "the archers remember the middle")
	panel.free()


func test_an_empty_front_pulls_the_middle_forward() -> void:
	var army := Army.new()
	army.add_squad(&"swordsman", 50)
	army.add_squad(&"shield_guard", 50)
	army.add_squad(&"archer", 50)
	var side := _formation_side(army)
	var panel := FormationPanel.new()
	panel.setup(side)
	panel.move_units([0], UnitData.Row.BACK)
	check_eq(int(side.units[1].row), UnitData.Row.FRONT, "the middle steps up")
	check_eq(int(side.units[0].row), UnitData.Row.BACK, "the back stays")
	panel.move_units([1], UnitData.Row.BACK)
	check(side.units.all(func(u: BattleSide.Unit) -> bool: return u.row == UnitData.Row.BACK), "the back row never moves up")
	panel.free()


func test_formation_details_show_the_numbers() -> void:
	var army := Army.new()
	army.add_squad(&"spearman", 10)
	var side := _formation_side(army)
	var lines := FormationPanel.describe(side.units[0], side.units[0].morale)
	var text := "\n".join(lines)
	check(text.contains("Quân: 10/%d" % side.units[0].data.squad_size), "soldiers now / full")
	check(text.contains("Nhuệ khí"), "morale")
	check(text.contains("Cận chiến") and text.contains("Phòng thủ"), "stats")


func test_double_click_picks_the_whole_type() -> void:
	var army := Army.new()
	army.add_squad(&"swordsman", 50)
	army.add_squad(&"archer", 50)
	army.add_squad(&"swordsman", 50)
	var side := _formation_side(army)
	var panel := FormationPanel.new()
	panel.setup(side)
	panel.pick_type(0)
	check_eq(panel.dragged_with(0).size(), 2, "both swordsmen picked")
	check(not panel.dragged_with(0).has(1), "not the archers")
	panel.move_units(panel.dragged_with(2), UnitData.Row.MIDDLE)
	check(side.units[0].row == UnitData.Row.FRONT and side.units[2].row == UnitData.Row.FRONT, "an empty Tiền pulls them back up")
	panel.move_units([1], UnitData.Row.FRONT)
	panel.pick_type(0)
	panel.move_units(panel.dragged_with(0), UnitData.Row.MIDDLE)
	check(side.units[0].row == UnitData.Row.MIDDLE and side.units[2].row == UnitData.Row.MIDDLE, "the type moved together")
	panel.pick_type(0)
	panel.pick_type(0)
	check_eq(panel.dragged_with(0).size(), 1, "a second double click drops the pick")
	panel.free()


func test_the_columns_sort_their_units_by_kind() -> void:
	var army := Army.new()
	army.add_squad(&"spearman", 20)
	army.add_squad(&"swordsman", 30)
	army.add_squad(&"royal_swordguard", 10)
	army.add_squad(&"spearman", 30)
	army.add_squad(&"swordsman", 40)
	army.add_squad(&"archer", 20)
	var side := _formation_side(army)
	var panel := FormationPanel.new()
	panel.setup(side)
	check_eq(panel.groups_in(UnitData.Row.FRONT), [[2, 4, 1], [3, 0]], "Swords then spears, the best and fullest first")
	check_eq(panel.groups_in(UnitData.Row.BACK), [[5]], "The archers behind")
	check_eq(panel.find_children("*", "Button", true, false).filter(func(b: Node) -> bool: return b is FormationPanel.Tile).size(),
			6, "Every unit shown once")
	panel.free()


func test_icons_shrink_until_a_full_column_shows_whole() -> void:
	var room := Vector2(200, 390)
	var few := [[range(3)], [], [range(4)]]
	var many := [[range(12), range(12)], [], [range(5)]]
	check_eq(FormationPanel.tile_step(few, room), 0, "Roomy for a small army")
	var step := FormationPanel.tile_step(many, room)
	check(step > 0, "Smaller for a big one")
	check(FormationPanel.column_height(many[0], step, room.x) <= room.y, "and nothing hidden")
	check_eq(FormationPanel.tile_step([[range(200)]], room), FormationPanel.TILE_SIZES.size() - 1, "The smallest at worst")
