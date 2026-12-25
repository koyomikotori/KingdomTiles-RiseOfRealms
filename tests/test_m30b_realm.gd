extends "res://tests/test_suite.gd"
## M30b (GDD §56c): the realm phase is about armies: no events about resources, no bandit raids, corps
## that grow with their honors, and the nations' armies under the same rule as ours.


var terrains := TerrainLibrary.load_all()


func _state(difficulty: int = Difficulty.Level.NORMAL) -> KingdomState:
	var gen := PieceGenerator.new(PieceShapeLibrary.load_all(), terrains, 1)
	var state := KingdomState.new(BoardData.create_starting_board(12), PieceHand.new(gen), terrains,
			BuildingData.load_all(), UnitData.load_all(), 3)
	state.difficulty = difficulty
	state.start()
	return state


func _realm_state(difficulty: int = Difficulty.Level.NORMAL) -> KingdomState:
	var state := _state(difficulty)
	var ids: Array = state.diplomacy.clans.keys()
	for clan_id in ids.slice(0, ids.size() - 1):
		state.wars.fronts[clan_id].annexed = true
		state.diplomacy.clans[clan_id].annexed = true
	state.diplomacy.clans[ids.back()].alliance_turns = 99
	state.victory.check(state)
	state.start_realm()
	return state


func _run(simulator: BattleSimulator) -> BattleRecord:
	while not simulator.finished:
		simulator.step()
	return simulator.record


func test_no_resource_events_in_the_realm() -> void:
	var state := _state()
	state.turn = 60
	state.unlocks.open_all()
	for id in EventSystem.NOT_IN_REALM:
		check(state.events.events.has(id), "%s exists" % id)
	check(state.events.can_happen(state, state.events.events[&"flood"]), "Floods before the realm")
	var realm := _realm_state()
	realm.turn = 60
	realm.unlocks.open_all()
	for id in EventSystem.NOT_IN_REALM:
		check(not realm.events.can_happen(realm, realm.events.events[id]), "No %s in the realm" % id)
	check(realm.hand.pieces.size() > 0, "Land is still dealt")


func test_no_raids_in_the_realm() -> void:
	var state := _state()
	state.turn = 60
	check(RaidSystem.get_raid_chance(state, state.raid) > 0.0, "Bandits raid the clans' land")
	var realm := _realm_state()
	realm.turn = 60
	check_eq(RaidSystem.get_raid_chance(realm, realm.raid), 0.0, "Not the realm")
	realm.events.raid_forced = true
	check(not realm.end_turn().has("pending_raid"), "Not even a forced one")


func test_a_corps_grows_with_its_honors_in_the_realm_only() -> void:
	var state := _state()
	var general := state.generals.generate(3)
	state.generals.add(general)
	var plain := Army.corps_size(general)
	general.honor_wins = 30
	check_eq(Army.corps_size(general), plain, "Not before the realm")
	var realm := _realm_state()
	var hero := realm.generals.generate(3)
	realm.generals.add(hero)
	plain = Army.corps_size(hero)
	for step in [[4, 0], [5, 1], [15, 2], [30, 3], [90, 3]]:
		hero.honor_wins = step[0]
		check_eq(Army.corps_size(hero), plain + step[1], "%d wins: +%d squads" % step)
	hero.honor_wins = 5
	var squads: Array[Army.Squad] = []
	for i in plain + 2:
		realm.army.add_squad(&"swordsman", 20)
		squads.append(realm.army.squads.back())
	check_eq(realm.realm.check_form(realm, hero, squads), Realm.Result.TOO_MANY_SQUADS, "An army is the general's corps")
	check_eq(realm.realm.check_form(realm, hero, squads.slice(0, plain + 1)), Realm.Result.OK, "Honors included")


func test_the_nations_follow_the_same_rule() -> void:
	for difficulty in 4:
		var state := _realm_state(difficulty)
		for nation in RealmWar.live_nations(state.realm):
			var own := state.realm.armies_of(nation.id)
			check_eq(own.size(), RealmWar.ARMIES_BY_DIFFICULTY[difficulty], "Harder: more armies")
			for army in own:
				check_eq(army.max_soldiers, Army.corps_size(army.general) * RealmWar.SQUAD_SOLDIERS, "As many squads as ours")
				check(army.max_soldiers <= 240, "No giant armies")
	var realm := _realm_state().realm
	var near := realm.nation_in(1)
	var far := realm.nation_in(5)
	check(RealmWar.general_stars(far, 1) > RealmWar.general_stars(near, 1), "Far nations: better generals")
	check(RealmWar.troop_level(far, 1) > RealmWar.troop_level(near, 1), "and seasoned soldiers")
	check(RealmWar.troop_level(near, 3) > RealmWar.troop_level(near, 1), "Harder: seasoned soldiers")


func test_their_soldiers_fight_with_their_experience() -> void:
	var state := _realm_state()
	var realm := state.realm
	var far := realm.nation_in(5)
	var army := realm.armies_of(far.id)[0]
	var side := RealmWar.army_side(realm, state, [army], "a")
	check_eq(side.units[0].level, 2, "Tinh nhuệ")
	var plain := side.units[0].defense_bonus
	army.general.honor_wins = 30
	side = RealmWar.army_side(realm, state, [army], "a")
	check_eq(side.units[0].defense_bonus, plain + Honors.TOP_BONUS, "Honors count too")
	var garrison := BattleSide.new("b")
	realm.add_nation_units(garrison, far, 1000, state)
	RealmWar.drill(realm, state, garrison, [army], 1000)
	check_eq(garrison.units[0].level, 0, "A garrison with one army among many is not seasoned")
	RealmWar.drill(realm, state, garrison, [], 1000)
	check_eq(garrison.units[0].level, 0, "Nor one alone")


func test_a_nations_general_rises_and_falls() -> void:
	var state := _realm_state()
	var realm := state.realm
	var nation := realm.nation_in(1)
	var army := realm.armies_of(nation.id)[0]
	var size := army.max_soldiers
	for i in 4:
		RealmWar.note_win(realm, [army])
	check_eq(Honors.title(army.general), "", "No title yet")
	RealmWar.note_win(realm, [army])
	check(Honors.title(army.general) != "" and army.general.honor_name != "", "A title")
	check_eq(army.max_soldiers, size + RealmWar.SQUAD_SOLDIERS, "One squad more")
	var again := NationArmy.from_save(JSON.parse_string(JSON.stringify(army.to_save())))
	check_eq([Honors.title(again.general), again.max_soldiers], [Honors.title(army.general), army.max_soldiers], "Saved")
	RealmWar.note_beaten(realm, [army])
	check_eq([Honors.title(army.general), army.max_soldiers], ["", size], "Beaten by us: the title is gone")


func test_armies_of_neighboring_towns_strike_together() -> void:
	var state := _realm_state()
	var realm := state.realm
	for road in RealmMap.roads():
		var from := realm.towns[road.x]
		var town := realm.towns[road.y]
		if from.owner == town.owner or from.owner == Realm.PLAYER or town.owner == Realm.PLAYER:
			continue
		var other := -1
		for id in RealmMap.neighbors(town.id):
			if id != from.id and realm.towns[id].owner != town.owner:
				other = id
		if other < 0:
			continue
		realm.towns[other].owner = from.owner
		var pair := realm.armies_of(from.owner)
		pair[0].town = from.id
		pair[1].town = other
		check_eq(RealmWar.mates_against(realm, from.owner, town.id).size(), 2, "Both count")
		pair[1].target = from.id + 1 if from.id + 1 != town.id else from.id + 2
		check_eq(RealmWar.mates_against(realm, from.owner, town.id).size(), 1, "Not one busy elsewhere")
		return
	check(false, "A border town with two enemy neighbors")


func test_the_nation_gathers_its_armies() -> void:
	var state := _realm_state()
	var realm := state.realm
	var army := realm.armies_of(realm.nation_in(5).id)[0]
	for id in RealmMap.TOWN_COUNT:
		var step := RealmWar.step_toward(realm, army, id)
		check(step < 0 or realm.towns[step].owner == army.nation, "Through its own towns")
		if RealmMap.neighbors(id).has(army.town):
			check_eq(step, -1, "Already next to it")
	check_eq(RealmWar._strongest([5.0, 1.0, 9.0, 3.0] as Array[float], 2), 14.0, "The two strongest")
	check_eq(RealmWar._strongest([5.0] as Array[float], 0), 0.0, "None")


func test_an_old_save_gets_the_new_armies() -> void:
	var state := _realm_state()
	var realm := state.realm
	var nation := realm.nation_in(1)
	for army in realm.armies_of(nation.id).slice(1):
		realm.remove_army(army)
	var big := realm.armies_of(nation.id)[0]
	big.max_soldiers = 380
	big.soldiers = 380
	var data: Dictionary = JSON.parse_string(JSON.stringify(state.to_save()))
	data.realm["v"] = 3
	var again := _state()
	again.load_save(data)
	var own := again.realm.armies_of(nation.id)
	check_eq(own.size(), RealmWar.start_armies(state.difficulty), "More armies")
	check(own.all(func(army: NationArmy) -> bool: return army.soldiers <= RealmWar.army_size(army.general)), "of the right size")


func test_a_long_war_runs() -> void:
	var state := _realm_state()
	for i in 12:
		state.realm.end_turn(state)
		state.realm.pending_attacks.clear()
		state.turn += 1
	for army in state.realm.armies:
		check(army.soldiers > 0 and army.soldiers <= army.max_soldiers, "No army past its size")
