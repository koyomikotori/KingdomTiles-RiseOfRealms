extends "res://tests/test_suite.gd"
## M21a (GDD §47a): kills by kind, charge events, the battle report's best row, unit cards and
## the 4-frame unit sheets.

var unit_list := UnitData.load_all()


func _units() -> Dictionary:
	var by_id := {}
	for unit in unit_list:
		by_id[unit.unit_id] = unit
	return by_id


func _run(simulator: BattleSimulator) -> void:
	while not simulator.finished:
		simulator.step()


func _side(pairs: Array) -> BattleSide:
	var side := BattleSide.new("test")
	for pair in pairs:
		side.add_unit(pair[0], pair[1])
	return side


func test_kills_by_kind_add_up() -> void:
	var units := _units()
	var attacker := _side([[units[&"heavy_cavalry"], 40], [units[&"elite_archer"], 60], [units[&"swordsman"], 80]])
	var defender := _side([[units[&"swordsman"], 80], [units[&"archer"], 60]])
	var simulator := BattleSimulator.new(attacker, defender, 7)
	_run(simulator)
	var charged := 0.0
	for side in [attacker, defender]:
		for unit in side.units:
			var total := 0.0
			for kind in BattleSimulator.KILL_KINDS:
				total += unit.kills_by[kind]
			check(is_equal_approx(total, unit.kills), "%s: kills by kind add up" % unit.data.unit_id)
			if unit.data.is_cavalry:
				charged += unit.kills_by[&"charge"]
			if unit.data.unit_id == &"elite_archer":
				check(unit.kills_by[&"ranged"] > 0.0, "Archers kill by shooting")
	check(charged > 0.0, "The cavalry's charge kills are counted apart")


func test_charge_events_say_kills_and_blocks() -> void:
	var units := _units()
	var riders := _side([[units[&"heavy_cavalry"], 40]])
	var pikes := _side([[units[&"royal_pikeguard"], 80]])
	var simulator := BattleSimulator.new(riders, pikes, 3)
	_run(simulator)
	var charges := simulator.record.events.filter(func(e: Dictionary) -> bool: return e.type == &"charge")
	check(not charges.is_empty(), "A charge event")
	check_eq(charges[0].get("blocked", false), true, "Pikes block the charge")
	check(charges[0].has("killed"), "The charge event says how many fell")
	var swords := _side([[units[&"swordsman"], 80]])
	var riders2 := _side([[units[&"heavy_cavalry"], 40]])
	var open := BattleSimulator.new(riders2, swords, 3)
	_run(open)
	var hits := open.record.events.filter(func(e: Dictionary) -> bool: return e.type == &"charge")
	check_eq(hits[0].blocked, false, "Swordsmen do not block")
	check(int(hits[0].killed) > 0, "The charge kills swordsmen")
	check_eq(int(hits[0].killed), roundi(riders2.units[0].kills_by[&"charge"]), "Killed = the charge's kills")


func test_stratagem_kills_are_counted() -> void:
	var stratagems := StratagemData.load_all()
	var units := _units()
	var mine := _side([[units[&"swordsman"], 20]])
	mine.advisor_name = "Test"
	mine.strategy = 10
	var fire: StratagemData = stratagems[&"fire_attack"].duplicate()
	fire.trigger = StratagemData.Trigger.OPENING
	mine.stratagems.append(fire)
	var enemy := _side([[units[&"spearman"], 20]])
	var simulator := BattleSimulator.new(mine, enemy, 1)
	simulator.step()
	check(is_equal_approx(mine.stratagem_kills, 20.0 - enemy.units[0].soldiers), "Fire kills go to the stratagem count")


func test_best_row_is_the_top_killer() -> void:
	var rows: Array[Dictionary] = [{"kills": 3.0}, {"kills": 12.0}, {"kills": 5.0}]
	check_eq(BattleReport.best_row(rows), 1, "Most kills")
	var none: Array[Dictionary] = [{"kills": 0.0}, {"kills": 0.2}]
	check_eq(BattleReport.best_row(none), -1, "Nobody killed anyone")


func test_unit_card_roles_and_matchups() -> void:
	var units := _units()
	var heavy: UnitData = units[&"heavy_cavalry"]
	check(UnitCard.roles(heavy).has("Kỵ binh"), "Cavalry tag")
	var strong := UnitCard.strong_against(heavy, unit_list)
	check(strong.has(UnitData.Type.BOW), "Heavy cavalry beats bows")
	var weak := UnitCard.weak_against(heavy, unit_list)
	check(weak.has(UnitData.Type.SPEAR), "Heavy cavalry fears spears")
	var pikes: UnitData = units[&"royal_pikeguard"]
	check(UnitCard.strong_against(pikes, unit_list).has(UnitData.Type.CAVALRY), "Pikes beat cavalry")
	check(UnitCard.roles(pikes).any(func(t: String) -> bool: return t.begins_with("Chống kỵ")), "Anti-cavalry tag")
	var archer: UnitData = units[&"archer"]
	check(UnitCard.weak_against(archer, unit_list).has(UnitData.Type.CAVALRY), "Back-row archers fear riders")
	var maxima := UnitCard.maxima(unit_list)
	check(maxima[&"melee_attack"] >= heavy.melee_attack, "Maxima cover every unit")


func test_unit_sheets_have_attack_frames_and_a_charge_row() -> void:
	for id in [&"swordsman", &"heavy_cavalry", &"horse_archer", &"light_artillery", &"general_guard"]:
		var sheet := GameArt.unit_sheet(id)
		check(sheet != null, "%s sheet" % id)
		if sheet == null:
			continue
		var frame := GameArt.unit_frame(sheet, &"attack", 0)
		check_eq(Vector2i(sheet.get_size()), Vector2i(frame.size) * Vector2i(GameArt.UNIT_FRAMES, GameArt.UNIT_STATES.size()),
				"%s: 4 frames × 6 states" % id)
		var image := sheet.get_image()
		var distinct := {}
		for f in GameArt.UNIT_FRAMES:
			var region := GameArt.unit_frame(sheet, &"attack", f)
			distinct[image.get_region(Rect2i(region)).get_data().hex_encode()] = true
		check(distinct.size() >= 3, "%s: the attack has distinct frames" % id)
