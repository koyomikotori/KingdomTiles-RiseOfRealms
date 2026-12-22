extends "res://tests/test_suite.gd"
## M27b (GDD §53b): corps honors of generals and veteran trait paths of squads.

var terrains := TerrainLibrary.load_all()
var unit_list := UnitData.load_all()
var units: Dictionary[StringName, UnitData] = {}


func _init() -> void:
	for unit in unit_list:
		units[unit.unit_id] = unit


func _state() -> KingdomState:
	var gen := PieceGenerator.new(PieceShapeLibrary.load_all(), terrains, 1)
	var state := KingdomState.new(BoardData.create_starting_board(12), PieceHand.new(gen), terrains,
			BuildingData.load_all(), unit_list, 3)
	state.start()
	state.castle_level = 4
	return state


## A general with a corps of `count` squads of `unit_id`.
func _corps(state: KingdomState, unit_id: StringName, count: int) -> General:
	var general := state.generals.generate(5)
	state.generals.add(general, false)
	for i in count:
		state.army.add_squad(unit_id, units[unit_id].squad_size)
		check(state.army.assign(state.army.squads.back(), general), "Into the corps")
	return general


## A record of the corps fighting as the defender, won or lost.
func _record(state: KingdomState, general: General, won: bool) -> BattleRecord:
	var ours := BattleSide.new("Test")
	for squad in state.army.corps_of(general):
		ours.add_unit(units[squad.unit_id], squad.soldiers, squad)
	var enemy := BattleSide.new("Test")
	enemy.add_unit(units[&"swordsman"], 10)
	var record := BattleRecord.new(enemy, ours)
	record.winner = BattleRecord.DEFENDER if won else BattleRecord.ATTACKER
	return record


func test_wins_raise_the_corps_title() -> void:
	var state := _state()
	var general := _corps(state, &"light_cavalry", 3)
	var raised := []
	for i in Honors.WINS[0]:
		var result := BattleOutcome.apply_to_army(state.army, _record(state, general, true), BattleRecord.DEFENDER)
		raised.append_array(result.honors.raised)
	check_eq(Honors.level(general), 1, "First level at 5 wins")
	check_eq(raised.size(), 1, "Announced once")
	check_eq(Honors.title(general), "Long Kỵ doanh", "Named after the cavalry")
	BattleOutcome.apply_to_army(state.army, _record(state, general, false), BattleRecord.DEFENDER)
	check_eq(general.honor_wins, Honors.WINS[0], "A loss adds nothing")
	general.honor_wins = Honors.WINS[2]
	check_eq(Honors.title(general), "Long Kỵ thiên quân", "Top level")
	check_eq(Honors.next_wins(general), 0, "Nothing above")


func test_a_mixed_corps_gets_the_mixed_name() -> void:
	check_eq(Honors.name_for([UnitData.Type.SWORD, UnitData.Type.BOW, UnitData.Type.SPEAR]), Honors.MIXED, "Mixed")
	check_eq(Honors.name_for([UnitData.Type.BOW, UnitData.Type.BOW, UnitData.Type.SPEAR]), "Thần Tiễn", "Mostly archers")


func test_honors_are_lost_with_the_corps_or_the_general() -> void:
	var state := _state()
	var general := _corps(state, &"swordsman", 2)
	general.honor_wins = 16
	general.honor_name = "Thiết Kiếm"
	# Moving the squads out by hand keeps the title.
	state.army.release(general)
	check_eq(Honors.level(general), 2, "Kept when the player moves squads")
	for squad in state.army.garrison():
		state.army.assign(squad, general)
	var record := _record(state, general, false)
	for unit in record.sides[BattleRecord.DEFENDER].units:
		unit.soldiers = 0.0
	var result := BattleOutcome.apply_to_army(state.army, record, BattleRecord.DEFENDER)
	check(result.honors.lost.has(general), "Wiped out")
	check_eq(general.honor_wins, 0, "Title gone")
	general.honor_wins = 30
	state.generals.dismiss(general, false)
	check_eq(general.honor_wins, 0, "Dismissed (or sent as a hostage) loses it")


func test_honors_lift_the_corps_in_battle() -> void:
	var state := _state()
	var general := _corps(state, &"swordsman", 1)
	var squad := state.army.corps_of(general)[0]
	var plain := BattleSide.Unit.new(units[&"swordsman"], 10, squad)
	general.honor_wins = Honors.WINS[2]
	var honored := BattleSide.Unit.new(units[&"swordsman"], 10, squad)
	check_eq(honored.morale - plain.morale, float(Honors.MORALE[3]), "Morale +3")
	check_eq(honored.attack_bonus - plain.attack_bonus, Honors.TOP_BONUS, "Attack +1 at the top")
	check_eq(honored.defense_bonus - plain.defense_bonus, Honors.TOP_BONUS, "Defense +1 at the top")


func test_every_unit_type_has_two_paths_of_three_steps() -> void:
	for type in UnitData.TYPE_NAMES.size():
		var paths := UnitTraits.paths_of(type)
		check_eq(paths.size(), 2, "Two paths for %s" % UnitData.TYPE_NAMES[type])
		for path: Dictionary in paths:
			check_eq(path.steps.size(), 3, "Three steps in %s" % path.name)
			for step: Dictionary in path.steps:
				check(UnitTraits.describe(step) != "", "Described: %s" % path.name)


func test_traits_are_picked_at_elite_and_open_with_honors() -> void:
	var state := _state()
	var general := _corps(state, &"swordsman", 1)
	var squad := state.army.corps_of(general)[0]
	var data: UnitData = units[&"swordsman"]
	check(not UnitTraits.is_pending(squad, data), "Not before Tinh nhuệ")
	check(not UnitTraits.choose(squad, data, 0), "Cannot choose yet")
	squad.xp = Experience.SQUAD_LEVEL_XP[Experience.ELITE_LEVEL]
	check(UnitTraits.is_pending(squad, data), "Waiting for a pick")
	check(EndTurnReminder.pending_trait(state) == squad, "Reminded at the end of the turn")
	check(UnitTraits.choose(squad, data, 0), "Cuồng chiến")
	check(not UnitTraits.choose(squad, data, 1), "Cannot change")
	check_eq(UnitTraits.steps(squad), 1, "Step 1 only")
	check_eq(UnitTraits.effects(squad, data), {&"attack": 3.0}, "Attack +3")
	general.honor_wins = Honors.WINS[1]
	check_eq(UnitTraits.steps(squad), 2, "Step 2 with honor level 2")
	general.honor_wins = Honors.WINS[2]
	check_eq(UnitTraits.effects(squad, data), {&"attack": 6.0, &"rout_morale": 8.0}, "All three steps")
	squad.xp = 0.0
	check_eq(UnitTraits.path_name(squad, data), "Cuồng chiến", "Kept when the level drops")
	var unit := BattleSide.Unit.new(data, 10, squad)
	check_eq(unit.attack_bonus, 6 + Honors.TOP_BONUS, "Applied in battle")
	check_eq(unit.rout_morale, 8.0, "Rout morale")


func test_a_merge_keeps_the_bigger_squads_path() -> void:
	var state := _state()
	state.army.add_squad(&"swordsman", 30)
	state.army.add_squad(&"swordsman", 10)
	var big := state.army.squads[0]
	var small := state.army.squads[1]
	big.trait_path = 1
	small.trait_path = 0
	state.army.merge(small, big, 100)
	check_eq(small.trait_path, 1, "The bigger squad's path")
	var fresh := Army.Squad.new(&"swordsman", 5)
	state.army.squads.append(fresh)
	state.army.add_squad(&"swordsman", 4)
	var other: Army.Squad = state.army.squads.back()
	other.trait_path = 0
	state.army.merge(fresh, other, 100)
	check_eq(fresh.trait_path, 0, "A squad without a path takes the other's")


func test_honors_and_traits_are_saved() -> void:
	var state := _state()
	var general := _corps(state, &"archer", 1)
	general.honor_wins = 7
	general.honor_name = "Thần Tiễn"
	state.army.squads.back().trait_path = 1
	var copy := General.from_save(JSON.parse_string(JSON.stringify(general.to_save())))
	check_eq(copy.honor_wins, 7, "Wins saved")
	check_eq(copy.honor_name, "Thần Tiễn", "Name saved")
	var army := Army.new()
	army.load_save(JSON.parse_string(JSON.stringify(state.army.to_save(state.generals.generals))), units)
	check_eq(army.squads.back().trait_path, 1, "Path saved")


func _duel(ours: BattleSide.Unit, theirs: UnitData, soldiers: int) -> BattleSimulator:
	var a := BattleSide.new("Test")
	a.units.append(ours)
	var b := BattleSide.new("Test")
	b.add_unit(theirs, soldiers)
	return BattleSimulator.new(a, b, 7)


func test_traits_change_the_battle() -> void:
	# Tốc xạ step 3: a volley at once.
	var archer := BattleSide.Unit.new(units[&"archer"], 40, null)
	archer.opening_volley = true
	var sim := _duel(archer, units[&"swordsman"], 40)
	sim.step()
	check(sim.record.events.any(func(e: Dictionary) -> bool: return e.type == &"arrow_volley"), "Shot on the first tick")
	# Tinh binh step 3: a second gun volley.
	var gun := BattleSide.Unit.new(units[&"light_artillery"], 20, null)
	gun.gun_shots = 2
	sim = _duel(gun, units[&"swordsman"], 200)
	for i in 30:
		sim.step()
	check_eq(sim.record.events.filter(func(e: Dictionary) -> bool: return e.type == &"gun_volley").size(), 2, "Two volleys")
	# Xạ kỵ step 3: never closes in.
	var rider := BattleSide.Unit.new(units[&"horse_archer"], 30, null)
	rider.stay_back = true
	rider.volleys = 10
	check(not rider.has_closed_in(), "Stays back")
	# Thuẫn tường: fewer losses to arrows.
	var losses: Array[float] = []
	for cut in [0.0, 0.5]:
		var shield := BattleSide.Unit.new(units[&"shield_peasant"], 60, null)
		shield.ranged_cut = cut
		var a := BattleSide.new("Test")
		a.add_unit(units[&"archer"], 60)
		var b := BattleSide.new("Test")
		b.units.append(shield)
		var fight := BattleSimulator.new(a, b, 3)
		for i in 25:
			fight.step()
		losses.append(60.0 - shield.soldiers)
	check(losses[1] < losses[0], "Shields cut the arrows (%.1f < %.1f)" % [losses[1], losses[0]])
	# Kim cương: cannot break early.
	var monk := BattleSide.Unit.new(units[&"monk"], 30, null)
	monk.unbreakable_until = 15.0
	monk.morale = -5.0
	sim = _duel(monk, units[&"swordsman"], 10)
	sim.step()
	check(not monk.broken, "Holds in the first 15 seconds")


func test_a_realm_army_fights_under_its_general() -> void:
	var state := _state()
	var home := _corps(state, &"archer", 1)
	var leader := state.generals.generate(4)
	state.generals.add(leader, false)
	var force := Realm.Force.new()
	force.general = leader
	var squad := state.army.corps_of(home)[0]
	squad.force = force
	check(squad.leader() == leader, "The army's general leads it")
	var ours := BattleSide.new("Test")
	ours.add_unit(units[&"archer"], squad.soldiers, squad)
	var enemy := BattleSide.new("Test")
	enemy.add_unit(units[&"swordsman"], 10)
	var record := BattleRecord.new(enemy, ours)
	record.winner = BattleRecord.DEFENDER
	BattleOutcome.apply_to_army(state.army, record, BattleRecord.DEFENDER)
	check_eq(leader.honor_wins, 1, "The win goes to the army's general")
	check_eq(home.honor_wins, 0, "Not to the home corps' general")
	leader.honor_wins = Honors.WINS[2]
	check_eq(BattleSide.Unit.new(units[&"archer"], 10, squad).morale,
			BattleSide.Unit.new(units[&"archer"], 10, Army.Squad.new(&"archer", 10)).morale + Honors.MORALE[3],
			"The army general's title lifts it")
	squad.force = null
	check(squad.leader() == home, "Back home under its corps")
