extends "res://tests/test_suite.gd"
## M30d (GDD §56e): fewer clicks: marches of several turns, armies told to hold, one job for every
## resting general.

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


func _force(state: KingdomState, town: int) -> Realm.Force:
	var general := state.generals.generate(4)
	state.generals.add(general)
	state.army.add_squad(&"royal_swordguard", 20)
	var squads: Array[Army.Squad] = [state.army.squads.back()]
	check_eq(state.realm.form(state, general, squads), Realm.Result.OK, "Formed")
	state.realm.forces.back().town = town
	return state.realm.forces.back()


## Every town but the nations' capitals is ours, as if it always were (no revolts).
func _own_the_land(state: KingdomState) -> void:
	for town in state.realm.towns:
		if not town.is_capital():
			town.owner = Realm.PLAYER
			town.nation = Realm.PLAYER


func test_a_long_march_goes_one_road_a_turn() -> void:
	var state := _realm_state()
	var realm := state.realm
	realm.ai_enabled = false
	RealmEvents.enabled = false
	_own_the_land(state)
	var force := _force(state, Realm.HOME_CAPITAL)
	var goal := -1
	for town in realm.towns:
		if realm.is_friendly(town) and realm.march_path(Realm.HOME_CAPITAL, town.id).size() == 3:
			goal = town.id
	check(goal >= 0, "A town three roads away")
	check_eq(realm.order_march(force, goal, state.turn), Realm.Result.OK, "Ordered")
	check(force.has_order(), "Not waiting any more")
	var report := realm.end_turn(state)
	check_eq(realm.march_path(force.town, goal).size(), 2, "One road done")
	check_eq(report.marched[0].left, 2, "The report says so")
	check(Notices.march_line(realm, report.marched[0]).contains("còn 2 chặng"), "and the notice")
	check_eq(force.order, Realm.MARCH, "It goes on by itself")
	realm.end_turn(state)
	realm.end_turn(state)
	check_eq([force.town, force.order], [goal, &""], "There, waiting for orders")
	RealmEvents.enabled = true


func test_a_march_on_an_enemy_town_stops_next_to_it() -> void:
	var state := _realm_state()
	var realm := state.realm
	realm.ai_enabled = false
	RealmEvents.enabled = false
	_own_the_land(state)
	var force := _force(state, Realm.HOME_CAPITAL)
	var goal := 22  # a capital whose ring is reached without crossing another capital
	check(not RealmMap.are_neighbors(force.town, goal), "Far away")
	check_eq(realm.order_march(force, goal, state.turn), Realm.Result.OK, "Ordered")
	for i in 20:
		if not force.has_order():
			break
		realm.end_turn(state)
	check(RealmMap.are_neighbors(force.town, goal) and realm.is_friendly(realm.towns[force.town]), "Next to it, on our land")
	check_eq(force.order, &"", "It attacks only when told")
	check_eq(realm.check_march(force, goal), Realm.Result.ALREADY_THERE, "No march left to do")
	RealmEvents.enabled = true


func test_a_blocked_march_stops_and_says_so() -> void:
	var state := _realm_state()
	var realm := state.realm
	realm.ai_enabled = false
	RealmEvents.enabled = false
	_own_the_land(state)
	var force := _force(state, Realm.HOME_CAPITAL)
	var goal := -1
	for town in realm.towns:
		if realm.is_friendly(town) and realm.march_path(Realm.HOME_CAPITAL, town.id).size() == 3:
			goal = town.id
	realm.order_march(force, goal, state.turn)
	var enemy := realm.nation_in(8).id
	for town in realm.towns:
		if town.id != force.town and town.id != goal:
			town.owner = enemy
	var report := realm.end_turn(state)
	check_eq([force.town, force.order], [Realm.HOME_CAPITAL, &""], "It stays and waits")
	check(Notices.march_line(realm, report.marched[0]).contains("bị chặn"), "Told")
	check_eq(realm.check_march(force, goal), Realm.Result.NO_ROUTE, "No way through")
	RealmEvents.enabled = true


func test_a_holding_army_is_left_alone() -> void:
	var state := _realm_state()
	var realm := state.realm
	realm.ai_enabled = false
	RealmEvents.enabled = false
	var force := _force(state, Realm.HOME_CAPITAL)
	var waits := func() -> bool:
		return EndTurnReminder.items(state).any(func(item: Dictionary) -> bool: return item.key == EndTurnReminder.ARMIES)
	check(waits.call(), "Waiting for orders")
	realm.order_hold(force, state.turn)
	check(not waits.call(), "Holding: no reminder")
	realm.end_turn(state)
	check_eq(force.order, Realm.HOLD, "Turn after turn")
	var again := _state()
	again.load_save(JSON.parse_string(JSON.stringify(state.to_save())))
	check_eq(again.realm.forces[0].order, Realm.HOLD, "Saved")
	realm.cancel_order(force)
	check(waits.call(), "Until called off")
	RealmEvents.enabled = true


func test_one_job_for_every_resting_general() -> void:
	var state := _state()
	var generals: Array[General] = []
	for i in 4:
		generals.append(state.generals.generate(3))
		state.generals.add(generals.back())
	generals[1].job = GeneralJobs.PATROL
	generals[2].wounded_turns = 3
	generals[3].away = true
	var resting := state.resting_generals().size()
	check_eq(state.set_job_for_resting(GeneralJobs.TRAIN), resting, "All who can")
	check_eq(generals.map(func(g: General) -> StringName: return g.job),
			[GeneralJobs.TRAIN, GeneralJobs.PATROL, GeneralJobs.REST, GeneralJobs.REST], "The others keep theirs")
	check_eq(state.set_job_for_resting(GeneralJobs.TRAIN), 0, "Nobody left")
