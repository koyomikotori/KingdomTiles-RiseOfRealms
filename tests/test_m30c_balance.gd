extends "res://tests/test_suite.gd"
## M30c (GDD §56d): the realm balanced up to the crowning: held conquests, bolder wars, allied nations
## striking together, passage through vassal land, the tide, militia that grows, Thông thương's burden.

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


func _border(state: KingdomState) -> Array[Realm.Town]:
	for road in RealmMap.roads():
		var a := state.realm.towns[road.x]
		var b := state.realm.towns[road.y]
		if a.owner != b.owner and a.owner != Realm.PLAYER and b.owner != Realm.PLAYER and not a.is_capital() and not b.is_capital():
			return [a, b]
	return []


func _army(state: KingdomState, nation: StringName, town: int, soldiers: int) -> NationArmy:
	var army := RealmWar.raise_army(state.realm, state, state.realm.nations[nation])
	army.town = town
	army.max_soldiers = soldiers
	army.soldiers = soldiers
	return army


func _force(state: KingdomState, town: int) -> Realm.Force:
	var general := state.generals.generate(4)
	state.generals.add(general)
	state.army.add_squad(&"royal_swordguard", 20)
	var squads: Array[Army.Squad] = [state.army.squads.back()]
	check_eq(state.realm.form(state, general, squads), Realm.Result.OK, "Formed")
	state.realm.forces.back().town = town
	return state.realm.forces.back()


func test_a_taken_town_is_held_and_its_takers_rest() -> void:
	var state := _realm_state()
	var realm := state.realm
	var pair := _border(state)
	realm.armies.clear()
	var army := _army(state, pair[0].owner, pair[0].id, 3000)
	RealmWar.fight(realm, state, [army], pair[1])
	check_eq(pair[1].owner, army.nation, "Taken")
	check_eq(pair[1].garrison, roundi(pair[1].max_garrison * RealmWar.HOLD_SHARE), "Held at once")
	check_eq([army.town, army.rest_until], [pair[1].id, state.turn + RealmWar.REST_AFTER_CAPTURE], "They rest there")
	RealmWar.run_turn(realm, state)
	check(not army.has_target() and army.town == pair[1].id, "No new march yet")


func test_a_quiet_war_makes_nations_bolder() -> void:
	var state := _realm_state()
	var realm := state.realm
	var pair := _border(state)
	var war := realm.diplomacy.pair(pair[0].owner, pair[1].owner)
	war.war_since = state.turn
	check_eq(RealmWar.wanted_ratio(realm, state, pair[0].owner, pair[1]), RealmWar.NATION_RATIO, "Careful at first")
	state.turn += RealmWar.PATIENCE + 4
	check(is_equal_approx(RealmWar.wanted_ratio(realm, state, pair[0].owner, pair[1]), RealmWar.NATION_RATIO - 4 * RealmWar.BOLDER), "Bolder")
	state.turn += 50
	check_eq(RealmWar.wanted_ratio(realm, state, pair[0].owner, pair[1]), RealmWar.BOLDEST, "Never reckless")
	check_eq(RealmWar.wanted_ratio(realm, state, pair[0].owner, realm.towns[Realm.HOME_CAPITAL]), RealmWar.ATTACK_RATIO, "Not against us")


func test_fights_at_the_same_time_settle_in_order() -> void:
	var state := _realm_state()
	var realm := state.realm
	realm.armies.clear()
	var fights: Array[Dictionary] = []
	var used := {}
	for road in RealmMap.roads():
		var a := realm.towns[road.x]
		var b := realm.towns[road.y]
		if a.owner == b.owner or a.owner == Realm.PLAYER or b.owner == Realm.PLAYER or a.is_capital() or b.is_capital() \
				or used.has(a) or used.has(b):
			continue
		used[a] = true
		used[b] = true
		fights.append({"group": [_army(state, a.owner, a.id, 3000)], "town": b})
	check(fights.size() >= 3, "Several fights")
	# The first town is wanted by another army too: its fight comes later and is called off.
	var other := _army(state, fights[1].group[0].nation, fights[1].group[0].town, 3000)
	other.target = fights[0].town.id
	fights.append({"group": [other], "town": fights[0].town})
	var news := RealmWar.fight_all(realm, state, fights)
	check_eq(news.size(), fights.size() - 1, "One line a fight, none for the one called off")
	check_eq(other.target, -1, "Free again")
	for entry in fights.slice(0, fights.size() - 1):
		check_eq(entry.town.owner, entry.group[0].nation, "Taken")


func test_allies_strike_our_town_as_one() -> void:
	var state := _realm_state(Difficulty.Level.LEGENDARY)
	var realm := state.realm
	var town := realm.towns[RealmMap.town_id(0, RealmMap.Slot.EAST)]
	var near: Array[int] = []
	for id in RealmMap.neighbors(town.id):
		if realm.towns[id].owner != Realm.PLAYER:
			near.append(id)
	check(not near.is_empty(), "An enemy next door")
	var first: StringName = realm.towns[near[0]].owner
	var second: StringName = &""
	for nation in RealmWar.live_nations(realm):
		if nation.id != first:
			second = nation.id
	check(RealmWar.fights_beside(realm, first, second), "One bloc on Legendary")
	realm.armies.clear()
	var a := _army(state, first, near[0], 900)
	var b := _army(state, second, near[0], 400)
	check_eq(RealmWar.mates_against(realm, first, town.id).size(), 2, "Both count against us")
	for army: NationArmy in [a, b]:
		army.target = town.id
		army.order_turn = state.turn - 1
	RealmWar.run_turn(realm, state)
	check_eq(realm.pending_attacks.size(), 1, "One battle")
	check_eq(realm.pending_attacks[0].armies.size(), 2, "of both")
	check_eq(RealmWar.names_of(realm, [b, a]), "%s và %s" % [realm.nations[first].name, realm.nations[second].name], "The stronger first")
	var simulator := state.start_enemy_attack()
	check(simulator.record.sides[BattleRecord.ATTACKER].display_name.begins_with("Liên quân"), "Named so")
	while not simulator.finished:
		simulator.step()
	var result := state.finish_enemy_attack(simulator.record)
	check(not result.won, "Too many")
	check_eq([town.owner, a.town, b.town], [first, town.id, near[0]], "The stronger one takes it, its ally stays")
	check(town.garrison > 0, "and holds it")
	realm.diplomacy.set_pact(realm, state, first, second, RealmDiplomacy.Pact.NEUTRAL)
	check(not RealmWar.fights_beside(realm, first, second), "Set at odds they fight alone")


func test_our_armies_cross_vassal_land() -> void:
	var state := _realm_state()
	var realm := state.realm
	var town := realm.towns[RealmMap.town_id(0, RealmMap.Slot.EAST)]
	var next := -1
	for id in RealmMap.neighbors(town.id):
		if realm.towns[id].owner != Realm.PLAYER:
			next = id
	var nation: Realm.Nation = realm.nations[realm.towns[next].owner]
	var force := _force(state, town.id)
	check_eq(realm.check_move(force, next), Realm.Result.ENEMY_TOWN, "An enemy town")
	realm.submit(state, nation)
	check_eq(realm.order(force, next, state.turn), Realm.Result.OK, "Ordered through")
	realm.ai_enabled = false
	realm.end_turn(state)
	check_eq(force.town, next, "Marched")
	check(realm.replenish_share(next, 0.2) > 0.0, "It rests there")
	check(not realm.route(next, Realm.HOME_CAPITAL).is_empty(), "and finds its way home")
	nation.submitted = false
	realm.end_turn(state)
	check(realm.is_friendly(realm.towns[force.town]), "It leaves when the vassal breaks away")


func test_the_tide() -> void:
	var state := _realm_state()
	var realm := state.realm
	var before := Realm.submission_chance(state)
	check(not realm.has_tide(), "Not at the start")
	var last := realm.nation_in(8)
	for town in realm.towns:
		if town.owner != last.id and not town.is_capital() and realm.count_owned(Realm.PLAYER) < Realm.TIDE_TOWNS:
			town.owner = Realm.PLAYER
	check(realm.has_tide(), "Half the map")
	check(is_equal_approx(Realm.submission_chance(state), before + Realm.TIDE_CHANCE), "They give in sooner")
	var report := realm._submission_turn(state)
	check(report.news.any(func(line: String) -> bool: return line.begins_with("Đại thế")), "Told")
	check(not realm._submission_turn(state).news.any(func(line: String) -> bool: return line.begins_with("Đại thế")), "Once")
	realm.submit(state, last)
	for army in realm.armies_of(last.id):
		army.soldiers = 9000
	realm._submission_turn(state)
	check_eq(last.loyalty, Realm.LOYALTY_START, "No vassal feels our equal with the tide on our side")
	var again := _state()
	again.load_save(JSON.parse_string(JSON.stringify(state.to_save())))
	check(again.realm.tide_known, "Saved")


func test_the_militia_of_a_conquest_grows() -> void:
	var state := _realm_state()
	var town := state.realm.towns[RealmMap.town_id(1, RealmMap.Slot.WEST)]
	state.realm.capture(state, town)
	check_eq(state.realm.militia_soldiers(town), Realm.MILITIA_BASE, "Few at first")
	state.realm.now += 3
	check_eq(state.realm.militia_soldiers(town), Realm.MILITIA_BASE + 3 * Realm.MILITIA_GROWTH, "More every turn")
	state.realm.now += 100
	check_eq(state.realm.militia_soldiers(town), Realm.MILITIA_MAX, "Up to a point")


func test_a_leader_killed_among_two_armies() -> void:
	var state := _realm_state()
	var force := _force(state, Realm.HOME_CAPITAL)
	var other := _force(state, Realm.HOME_CAPITAL)
	force.general = null
	check_eq(Realm.leader_of([force, other]), other, "The other leads")
	other.general = null
	check(Realm.leader_of([force, other]) == null, "Nobody left")


func test_trade_costs_food_in_the_realm() -> void:
	var state := _state()
	state.policies.active[&"trade"] = state.turn
	check(is_equal_approx(state.policies.value(&"unrest"), 0.3), "Unrest among the clans")
	var realm := _realm_state()
	realm.policies.active[&"trade"] = realm.turn
	check_eq(realm.policies.value(&"unrest"), 0.0, "Not in the realm")
	check(is_equal_approx(realm.policies.value(&"army_food"), 0.1), "Its army eats more")
	check(realm.policies.burden_text(&"trade") != state.policies.burden_text(&"trade"), "and the window says so")
