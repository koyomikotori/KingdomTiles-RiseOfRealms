extends "res://tests/test_suite.gd"
## M20g (GDD §46.5): strategists follow realm armies, more advisors in the realm phase.

var terrains := TerrainLibrary.load_all()


func _state(seed_value: int = 3) -> KingdomState:
	var gen := PieceGenerator.new(PieceShapeLibrary.load_all(), terrains, 1)
	var state := KingdomState.new(BoardData.create_starting_board(12), PieceHand.new(gen), terrains,
			BuildingData.load_all(), UnitData.load_all(), seed_value)
	state.start()
	return state


func _realm_state(seed_value: int = 3) -> KingdomState:
	var state := _state(seed_value)
	var ids: Array = state.diplomacy.clans.keys()
	for clan_id in ids.slice(0, ids.size() - 1):
		state.wars.fronts[clan_id].annexed = true
		state.diplomacy.clans[clan_id].annexed = true
	state.diplomacy.clans[ids.back()].alliance_turns = 99
	state.victory.check(state)
	state.start_realm()
	state.realm.ai_enabled = false
	state.realm.armies.clear()
	return state


func _run(simulator: BattleSimulator) -> BattleRecord:
	while not simulator.finished:
		simulator.step()
	return simulator.record


func _army(state: KingdomState, squads := 5) -> Realm.Force:
	var general := state.generals.generate(5)
	general.command = 80  # leads 20 squads
	state.generals.add(general)
	var list: Array[Army.Squad] = []
	for i in squads:
		state.army.add_squad(&"royal_swordguard", state.units[&"royal_swordguard"].squad_size)
		state.army.squads.back().xp = 400.0
		list.append(state.army.squads.back())
	check_eq(state.realm.form(state, general, list), Realm.Result.OK, "army formed")
	return state.realm.forces.back()


func _advisor(state: KingdomState, strategy := 6) -> Advisor:
	var advisor := state.advisors.generate(4)
	advisor.strategy = strategy
	advisor.passive = AdvisorPassive.SCHOLAR
	state.advisors.add(advisor)
	return advisor


func _enemy_town(state: KingdomState, force: Realm.Force) -> int:
	var east := RealmMap.town_id(0, RealmMap.Slot.EAST)
	force.town = east
	for id in RealmMap.neighbors(east):
		if state.realm.towns[id].owner != Realm.PLAYER:
			return id
	return -1


func test_the_realm_raises_the_advisor_cap() -> void:
	var state := _state()
	check_eq(state.advisors.max_advisors, Advisors.BASE_ADVISORS, "3 before the realm")
	for i in 3:
		_advisor(state)
	check(state.advisors.is_full(), "full at 3")
	var realm := _realm_state()
	check_eq(realm.advisors.max_advisors, Realm.MAX_ADVISORS, "9 in the realm")
	var copy := _state(9)
	copy.load_save(JSON.parse_string(JSON.stringify(realm.to_save())))
	check_eq(copy.advisors.max_advisors, Realm.MAX_ADVISORS, "kept after loading")


func test_a_strategist_leaves_their_post_and_follows_the_army() -> void:
	var state := _realm_state()
	var force := _army(state)
	var advisor := _advisor(state)
	check_eq(advisor.post, &"admin", "the first advisor holds a post")
	check_eq(state.realm.set_strategist(state, force, advisor), Realm.Result.OK, "assigned")
	check_eq(force.advisor, advisor, "follows the army")
	check_eq(advisor.post, Advisor.NO_POST, "left the post")
	check(advisor.away and not advisor.is_ready(), "away from home")
	check_eq(state.advisors.active(&"admin"), null, "the post is empty")
	check_eq(state.realm.strategist_of(advisor), force, "found by advisor")
	var other := _army(state)
	check_eq(state.realm.check_strategist(state, other, advisor), Realm.Result.ADVISOR_BUSY, "one army at a time")
	var second := _advisor(state)
	check_eq(state.realm.set_strategist(state, force, second), Realm.Result.OK, "replaced")
	check(not advisor.away, "the old strategist came home")
	force.town = RealmMap.town_id(0, RealmMap.Slot.EAST)
	check_eq(state.realm.check_recall_strategist(force), Realm.Result.NOT_AT_CAPITAL, "recalled only at the capital")
	check_eq(state.realm.check_strategist(state, force, advisor), Realm.Result.NOT_AT_CAPITAL, "assigned only at the capital")
	force.town = Realm.HOME_CAPITAL
	check_eq(state.realm.recall_strategist(state, force), Realm.Result.OK, "recalled")
	check(force.advisor == null and not second.away, "home again")
	state.realm.set_strategist(state, force, second)
	state.realm.disband(state, force)
	check(not second.away, "disbanding sends the strategist home")


func test_the_strategist_works_in_the_armys_battles() -> void:
	var state := _realm_state()
	var force := _army(state)
	var advisor := _advisor(state, 8)
	var plain := state.realm.force_side(state, force)
	check_eq(plain.advisor_name, "", "no strategist yet")
	state.realm.set_strategist(state, force, advisor)
	var side := state.realm.force_side(state, force)
	check_eq(side.advisor_name, advisor.name, "the strategist joins the battle")
	check_eq(side.stratagems.size(), advisor.stratagems.size(), "with their stratagems")
	check(side.units[0].morale > plain.units[0].morale, "Mưu lược morale like the Quân sự post")
	check(not advisor.auto_built, "the kingdom's own advisor is never auto-built")
	advisor.wounded_turns = 2
	check_eq(state.realm.force_side(state, force).advisor_name, "", "a wounded strategist does not help")


func test_strategists_learn_from_sieges_and_are_saved() -> void:
	var state := _realm_state()
	var force := _army(state, 20)
	var advisor := _advisor(state)
	state.realm.set_strategist(state, force, advisor)
	var target := _enemy_town(state, force)
	check(target >= 0, "an enemy town next door")
	state.realm.towns[target].garrison = 30
	var result := state.finish_siege([force], target, _run(state.start_siege([force], target)))
	check(result.won, "won")
	check_eq(result.advisor.name, advisor.name, "reported")
	check(result.advisor.xp > 0 and advisor.xp > 0, "the strategist gained XP")
	var copy := _state(9)
	copy.load_save(JSON.parse_string(JSON.stringify(state.to_save())))
	var saved: Realm.Force = copy.realm.forces[0]
	check(saved.advisor != null and saved.advisor.name == advisor.name, "strategist saved")
	check(saved.advisor.away, "still away after loading")
	check_eq(saved.advisor.post, Advisor.NO_POST, "no post after loading")


func test_the_advisor_cap_follows_the_castle() -> void:
	check_eq(range(1, 7).map(func(level: int) -> int: return Advisors.cap_for(level)), [3, 3, 3, 4, 5, 6], "By castle level")
	var state := _state()
	var was := state.realm.active
	state.realm.active = false
	state.castle_level = 5
	check_eq(state.advisors.max_advisors, 5, "Set when the castle grows")
	state.realm.active = true
	state.castle_level = 6
	check_eq(state.advisors.max_advisors, Realm.MAX_ADVISORS, "9 in the realm")
	state.realm.active = was
