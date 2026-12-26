extends "res://tests/test_suite.gd"
## M31b (GDD §58b): sieges in two stages, the enemy's choice at the gate, fortress levels.

var units := _by_id()


func _by_id() -> Dictionary[StringName, UnitData]:
	var result: Dictionary[StringName, UnitData] = {}
	for unit in UnitData.load_all():
		result[unit.unit_id] = unit
	return result


func _side(squads: Array) -> BattleSide:
	var side := BattleSide.new("Quân")
	for entry in squads:
		for i in entry[1]:
			side.add_unit(units[entry[0]], entry[2] if entry.size() > 2 else units[entry[0]].squad_size)
	return side


func _attackers() -> BattleSide:
	return _side([[&"elite_swordsman", 4], [&"shield_veteran", 4], [&"elite_archer", 4], [&"lancer_cavalry", 2]])


func _defenders() -> BattleSide:
	return _side([[&"spearman", 3], [&"swordsman", 2], [&"archer", 4], [&"light_cavalry", 1]])


func _to_the_breach(sim: SiegeSimulator) -> void:
	while not sim.finished and sim.stage == SiegeSimulator.Stage.WALL:
		sim.step()


func _breach(sim: SiegeSimulator) -> Dictionary:
	for event in sim.record.events:
		if event.type == &"breached":
			return event
	return {}


func test_the_level_sets_the_wall() -> void:
	for level in range(1, 7):
		var sim := SiegeSimulator.new(_attackers(), _side([[&"archer", 9], [&"spearman", 6]]), 1, level)
		check_eq(sim.slots.size(), SiegeSimulator.WALL_SQUADS[level - 1], "Places on a level %d wall" % level)
	var sim := SiegeSimulator.new(_attackers(), _defenders(), 1, 6)
	for i in sim.slots:
		check(not sim._sides[1].units[i].data.is_cavalry, "No riders on the wall")
	check(sim.slots.any(func(i: int) -> bool: return not sim._sides[1].units[i].data.is_ranged()), "Some fighters among the archers")
	var low := SiegeSimulator.new(_attackers(), _defenders(), 1, 1)
	var high := SiegeSimulator.new(_attackers(), _defenders(), 1, 5)
	_to_the_breach(low)
	_to_the_breach(high)
	check(high.wall_duration > low.wall_duration, "A stronger fortress holds longer")


func test_rows_have_their_work() -> void:
	var sim := SiegeSimulator.new(_attackers(), _defenders(), 1, 2)
	check_eq([sim.role_of(0), sim.role_of(4), sim.role_of(8), sim.role_of(12)],
			[SiegeSimulator.Role.GATE, SiegeSimulator.Role.CLIMB, SiegeSimulator.Role.SHOOT, SiegeSimulator.Role.WAIT], "By rows")
	sim._sides[0].units[0].row = UnitData.Row.MIDDLE
	check_eq(sim.role_of(0), SiegeSimulator.Role.CLIMB, "Follows the formation until the start")
	check(not sim.can_swap(0) and sim.flankers(0).is_empty() and not sim.can_use_skill(0), "No orders at the wall")


func test_the_gate_falls_and_the_city_follows() -> void:
	var attackers := _attackers()
	var sim := SiegeSimulator.new(attackers, _defenders(), 3, 1)
	_to_the_breach(sim)
	check_eq(_breach(sim).by, &"gate", "The front row breaks the gate")
	check_eq(sim.time, 0.0, "The city has its own clock")
	check(sim.wall_duration > 5.0, "It took a while")
	check_eq(attackers.units[12].row, UnitData.Row.FRONT, "Riders go in first")
	check_eq(attackers.units[12].lost(), 0, "They waited out of reach")
	for side in sim.record.sides:
		for unit in side.units:
			check(not unit.broken, "Everyone left goes on")
	while not sim.finished:
		sim.step()
	check(sim.record.duration > sim.wall_duration, "Both stages count")


func test_climbers_take_the_wall() -> void:
	var sim := SiegeSimulator.new(_side([[&"royal_swordguard", 8], [&"elite_archer", 4]]), _defenders(), 4, 3)
	for unit in sim._sides[0].units.slice(0, 8):
		unit.row = UnitData.Row.MIDDLE
	_to_the_breach(sim)
	check_eq(_breach(sim).by, &"wall", "Taken from above")
	check(sim.gate > 0.0, "The gate never fell")
	check(sim.slots.all(func(i: int) -> bool: return i < 0), "Nobody holds the wall")
	# They leave with half of their soldiers or morale, not to the last man.
	var left := 0
	for event in sim.record.events:
		if event.type == &"wall_left" and sim._sides[1].units[event.unit].alive() > 0:
			left += 1
	check(left > 0, "Beaten squads go down into the city")


func test_climbers_draw_the_fire() -> void:
	var with_climbers := SiegeSimulator.new(_side([[&"shield_veteran", 5], [&"elite_archer", 4]]), _defenders(), 5, 6)
	var without := SiegeSimulator.new(_side([[&"shield_veteran", 5], [&"elite_archer", 4]]), _defenders(), 5, 6)
	for unit in without._sides[0].units.slice(0, 5):
		unit.row = UnitData.Row.BACK
	for sim: SiegeSimulator in [with_climbers, without]:
		sim._begin_wall()
		sim._ticks = 1
		sim.time = 3.5
		sim._hits = [[], []]
		for s in 2:
			for unit in sim._sides[s].units:
				sim._hits[s].append([])
		sim._shoot_down()
	var hurt := func(sim: SiegeSimulator) -> float:
		var total := 0.0
		for i in range(5, 9):
			for hit in sim._hits[0][i]:
				total += hit[1]
		return total
	check(hurt.call(with_climbers) < hurt.call(without) * 0.6, "The archers below are spared")


func test_cannon_fire_once() -> void:
	var sim := SiegeSimulator.new(_side([[&"elite_swordsman", 3], [&"light_artillery", 2]]), _defenders(), 2, 6)
	var before := sim.gate
	while sim.time < BattleSimulator.CONTACT_TIME - 0.05:
		sim.step()
	check(sim.gate < before, "The balls hurt the gate")
	_to_the_breach(sim)
	var shots := sim.record.events.filter(func(event: Dictionary) -> bool: return event.type == &"gun_volley" and event.side == 0)
	check_eq(shots.size(), 2, "One shot for each battery")
	check(shots.all(func(event: Dictionary) -> bool: return event.time < BattleSimulator.CONTACT_TIME), "Before anyone climbs")


func test_nobody_is_stuck_below() -> void:
	for squads in [[[&"lancer_cavalry", 8]], [[&"elite_archer", 8]], [[&"light_artillery", 6]], [[&"elite_monk", 1, 5]]]:
		var sim := SiegeSimulator.new(_side(squads), _defenders(), 6, 6)
		while not sim.finished:
			sim.step()
		check(sim.record.duration <= BattleSimulator.TIME_LIMIT * 2.0 + 0.1, "It ends")
	var hopeless := SiegeSimulator.new(_side([[&"swordsman", 1]]), _side([[&"marksman_archer", 12]]), 6, 6)
	while not hopeless.finished:
		hopeless.step()
	check_eq(hopeless.record.winner, BattleRecord.DEFENDER, "One squad fails")
	check_eq(hopeless.stage, SiegeSimulator.Stage.WALL, "At the wall")


func test_same_seed_same_siege() -> void:
	var a := SiegeSimulator.new(_attackers(), _defenders(), 8, 3)
	var b := SiegeSimulator.new(_attackers(), _defenders(), 8, 3)
	for sim: SiegeSimulator in [a, b]:
		while not sim.finished:
			sim.step()
	check_eq(a.record.duration, b.record.duration, "Same length")
	check_eq(a._sides[0].alive_total(), b._sides[0].alive_total(), "Same losses")


func test_playback_stops_at_the_breach() -> void:
	var sim := SiegeSimulator.new(_attackers(), _defenders(), 3, 1)
	var playback := BattlePlayback.new(sim)
	for i in 200:
		if playback.advance(0.35).any(func(event: Dictionary) -> bool: return event.type == &"breached"):
			break
	check_eq([sim.stage, sim.time], [SiegeSimulator.Stage.CITY, 0.0], "The city waits for the change of scene")
	playback.skip()
	check(sim.finished, "And can be skipped")


func test_the_enemy_chooses() -> void:
	check(Realm.holds_wall(70, 30, 0.99), "Far fewer: always inside")
	check(Realm.holds_wall(65, 35, 0.6) and not Realm.holds_wall(65, 35, 0.8), "Fewer: mostly")
	check(Realm.holds_wall(55, 45, 0.4) and not Realm.holds_wall(55, 45, 0.6), "Even: a coin")
	check(Realm.holds_wall(40, 60, 0.2) and not Realm.holds_wall(40, 60, 0.3), "More of them: they come out")


func test_fortress_levels_of_towns() -> void:
	var state: KingdomState = load("res://tests/test_m31a_castles.gd").new()._realm_state()
	var realm := state.realm
	for town in realm.towns:
		var far := clampi(RealmMap.region_distance(RealmMap.region_of(town.id)), 1, 3)
		check_eq(town.fort, far + (2 if town.is_capital() else 0), "%s by distance" % town.name)
	state.castle_level = 5
	check_eq(realm.fort_level(realm.towns[Realm.HOME_CAPITAL], state.castle_level), 5, "Our capital is the castle")
	realm.towns[7].fort = 6
	var saved: Dictionary = JSON.parse_string(JSON.stringify(realm.to_save(state)))
	realm.towns[7].fort = 1
	realm.load_save(saved, state)
	check_eq(realm.towns[7].fort, 6, "Saved")
	for entry: Dictionary in saved.towns:
		entry.erase("fort")
	realm.load_save(saved, state)
	check_eq(realm.towns[7].fort, Realm.fort_for(7), "Older saves get the usual level")


func test_every_style_is_drawn() -> void:
	var styles: Array = [&"home"]
	for nation in RealmMap.NATIONS:
		styles.append(nation.id)
	var seen := {}
	for style: StringName in styles:
		for piece: StringName in [&"wall", &"gate", &"door", &"city", &"floor"]:
			var texture := GameArt.siege(style, piece)
			check(texture != null and not seen.has(texture), "%s %s" % [style, piece])
			seen[texture] = true
	check_eq(GameArt.siege(Realm.PLAYER, &"wall"), GameArt.siege(&"home", &"wall"), "Our own towns")
	check(GameArt.siege_tool(&"ladder") != null and GameArt.siege_tool(&"ram") != null, "Ladder and ram")


func test_the_wall_view_follows() -> void:
	var sim := SiegeSimulator.new(_attackers(), _defenders(), 3, 2)
	sim.record.siege = {"style": &"xich_viem", "capital": false, "level": 2, "sally": false, "color": Color.RED}
	var view := SiegeView.new()
	view.size = Vector2(980, 600)
	view.setup(sim, BattleRecord.ATTACKER)
	view.play(0.5)
	view.begin()
	var playback := BattlePlayback.new(sim)
	var ladders := {}
	while sim.stage == SiegeSimulator.Stage.WALL and not sim.finished:
		view.update_view(0.1, playback.advance(0.1))
		check(ladders.keys().all(func(at: Vector2i) -> bool: return view._ladders.has(at)), "Ladders stay where they stand")
		ladders = view._ladders.duplicate()
	check(not ladders.is_empty() and ladders.size() <= 4, "One ladder a squad, raised once")
	check_eq(view._scene, SiegeView.Scene.RUSH, "The rush begins")
	for i in 40:
		view.play(0.1)
	var left := 0
	for unit_view: BattleView.UnitView in view._views[0]:
		left += unit_view.figures.filter(func(f: BattleView.Figure) -> bool: return f.state == BattleView.Figure.State.STAND).size()
	check_eq(left, 0, "Everyone is through the gate")
	view.free()
