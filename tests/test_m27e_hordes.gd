extends "res://tests/test_suite.gd"
## M27e part b (GDD §53e): the horde from beyond the border and the seal of the realm.

var terrains := TerrainLibrary.load_all()


func _new_state(seed_value: int = 3) -> KingdomState:
	var gen := PieceGenerator.new(PieceShapeLibrary.load_all(), terrains, 1)
	var state := KingdomState.new(BoardData.create_starting_board(12), PieceHand.new(gen), terrains,
			BuildingData.load_all(), UnitData.load_all(), seed_value)
	state.start()
	return state


func _state(seed_value: int = 3) -> KingdomState:
	var state := _new_state(seed_value)
	var ids: Array = state.diplomacy.clans.keys()
	for clan_id in ids.slice(0, ids.size() - 1):
		state.wars.fronts[clan_id].annexed = true
		state.diplomacy.clans[clan_id].annexed = true
	state.diplomacy.clans[ids.back()].alliance_turns = 99
	state.victory.check(state)
	state.start_realm()
	state.realm.ai_enabled = false
	state.realm.armies.clear()
	for i in 10:
		state.army.add_squad(&"swordsman", 100)
	state.stockpile.add({&"food": 5000, &"wood": 5000, &"stone": 5000})
	return state


func _advisor(state: KingdomState, stat: StringName, points: int) -> Advisor:
	var advisor := state.advisors.generate(4)
	advisor.set({&"admin": "admin", &"military": "strategy", &"diplomacy": "diplomacy"}[stat], points)
	state.advisors.advisors.append(advisor)
	return advisor


func _army(state: KingdomState, town: int, nation: StringName, soldiers: int) -> NationArmy:
	var army := NationArmy.new()
	army.id = state.realm.next_army_id
	state.realm.next_army_id += 1
	army.nation = nation
	army.general = state.generals.generate(3)
	army.soldiers = soldiers
	army.max_soldiers = soldiers
	army.town = town
	state.realm.armies.append(army)
	return army


func _nation(state: KingdomState, region: int) -> Realm.Nation:
	return state.realm.nation_in(region)


## A wave riding for `target` with armies of `soldiers`.
func _wave(state: KingdomState, target: int, soldiers: int = 0, count: int = 1) -> Array[NationArmy]:
	state.realm.events.hordes.ride_in(state.realm, state, count)
	var riders := Hordes.armies(state.realm)
	riders[0].target = target
	if soldiers > 0:
		for army in riders:
			army.soldiers = soldiers
			army.max_soldiers = soldiers
	return riders


func _end(state: KingdomState) -> Dictionary:
	return state.end_turn()


func test_the_first_check_waits_and_the_odds_grow() -> void:
	RealmEvents.enabled = true
	var state := _state()
	var hordes := state.realm.events.hordes
	check_eq(hordes.next_check, state.turn + Hordes.FIRST_AFTER, "A quiet start")
	var threats: Array[Dictionary] = []
	hordes.chance = -10.0
	hordes.next_check = state.turn + 1
	hordes._check(state.realm, state, threats)
	check_eq(hordes.chance, Hordes.CHANCE, "No horde: the odds start anew")
	check_eq(hordes.next_check, state.turn + 1 + Hordes.EVERY, "The next check")
	hordes.ride_in(state.realm, state, 2)
	hordes.chance = Hordes.CHANCE
	hordes.next_check = state.turn + 1
	hordes._check(state.realm, state, threats)
	check(is_equal_approx(hordes.chance, Hordes.CHANCE + Hordes.CHANCE_STEP), "Two left alone: likelier")
	hordes.ride_in(state.realm, state, Hordes.MOST - Hordes.armies(state.realm).size())
	hordes.chance = 1.0
	hordes.next_check = state.turn + 1
	hordes._check(state.realm, state, threats)
	check_eq(Hordes.armies(state.realm).size(), Hordes.MOST, "Never more than that")
	RealmEvents.enabled = false


func test_a_wave_is_seen_a_turn_ahead() -> void:
	RealmEvents.enabled = true
	var state := _state()
	var realm := state.realm
	_army(state, RealmMap.town_id(4, 0), _nation(state, 4).id, 400)
	realm.events.next_turn = 999
	realm.events.hordes.next_check = state.turn + 1
	realm.events.hordes.chance = 1.0
	realm.events.hordes.rng.seed = 5
	for i in 30:
		realm.events.hordes.next_check = state.turn + 1
		realm.events.hordes.rng.seed = i
		_end(state)
		if Hordes.here(realm):
			break
	var riders := Hordes.armies(realm)
	check(riders.size() in [2, 3], "Two or three armies")
	check(realm.events.pending.has(RealmEvents.HORDE), "The player is told")
	check_eq(riders[0].max_soldiers, 480, "A fifth stronger than the strongest nation's army")
	var aims := {}
	for army in riders:
		check_eq(army.town, -1, "Still outside the map")
		check(Hordes.edge_towns().has(army.target), "Rides for the edge")
		aims[army.target] = true
	check_eq(aims.size(), riders.size(), "Each its own town")
	check(not Hordes.edge_towns().has(Realm.HOME_CAPITAL), "Never our capital from outside")
	RealmEvents.enabled = false


func test_it_takes_a_town_rests_and_moves_on() -> void:
	var state := _state()
	var realm := state.realm
	var town := realm.towns[10]
	var owner := town.owner
	var army := _wave(state, 10, 3000)[0]
	_end(state)
	check_eq(town.owner, owner, "Announced on this turn: strikes at the end of the next one")
	state.realm.armies[0].order_turn = state.turn - 1
	_end(state)
	check_eq(town.owner, Realm.HORDE, "The town falls")
	check_eq(army.town, 10, "The army moves in")
	check_eq(realm.events.hordes.taken_from.get(10), owner, "Whose it was")
	check(not army.has_target(), "It rests")
	_end(state)
	check(not army.has_target(), "Two turns")
	_end(state)
	check(army.has_target() and RealmMap.are_neighbors(10, army.target), "Then a neighbor")


func test_a_capital_taken_does_not_end_a_nation() -> void:
	var state := _state()
	var realm := state.realm
	var nation := _nation(state, 2)
	var army := _wave(state, nation.capital(), 5000)[0]
	army.order_turn = state.turn - 1
	realm.events.hordes.run_turn(realm, state)
	check_eq(realm.towns[nation.capital()].owner, Realm.HORDE, "The capital falls")
	check(not nation.destroyed, "It lives on in its other towns")
	for town in realm.towns:
		if town.owner == nation.id:
			town.owner = Realm.HORDE
	Hordes.sweep(realm)
	check(nation.destroyed, "But not without any")
	check(not RealmWar.live_nations(realm).any(func(n: Realm.Nation) -> bool: return n.id == Realm.HORDE), "The horde is no nation of the map")


func test_it_attacks_our_town() -> void:
	var state := _state()
	var realm := state.realm
	var army := _wave(state, 0, 3000)[0]
	army.order_turn = state.turn - 1
	_end(state)
	check_eq(realm.pending_attacks.size(), 1, "Fought at the start of the turn")
	var simulator := state.start_enemy_attack()
	check(simulator != null, "The battle")
	while not simulator.finished:
		simulator.step()
	var result := state.finish_enemy_attack(simulator.record)
	check(not result.won, "3000 against the militia")
	check_eq(realm.towns[0].owner, Realm.HORDE, "Lost")
	check_eq(army.town, 0, "They move in")
	check_eq(army.rest_until, state.turn + 1, "And rest")


func test_a_beaten_army_leaves_spoils() -> void:
	var state := _state()
	var army := _wave(state, 0, 20)[0]
	army.order_turn = state.turn - 1
	_end(state)
	var simulator := state.start_enemy_attack()
	while not simulator.finished:
		simulator.step()
	var before: int = state.stockpile.get_amount(&"horses")
	var result := state.finish_enemy_attack(simulator.record)
	check(result.won, "Twenty men")
	check(not Hordes.here(state.realm), "The rest ride home")
	check_eq(state.stockpile.get_amount(&"horses") - before, Hordes.SPOILS[&"horses"], "Spoils")


func test_nations_answer_the_call() -> void:
	var state := _state()
	var realm := state.realm
	var hordes := realm.events.hordes
	_wave(state, 10)
	var id := _nation(state, 1).id
	var alone := Hordes.rally_chance(realm, id)
	var advisor := _advisor(state, &"diplomacy", 9)
	check(Hordes.rally_chance(realm, id, advisor) > alone, "An envoy helps")
	realm.diplomacy.add_memory(Realm.PLAYER, id, 40.0)
	check(Hordes.rally_chance(realm, id) > alone, "So does a good relation")
	for nation in RealmWar.live_nations(realm):
		realm.diplomacy.add_memory(Realm.PLAYER, nation.id, 300.0)
	var result := hordes.answer(realm, state, Hordes.RALLY, advisor)
	check(result.good, "Someone comes")
	check(not advisor.is_ready(), "The envoy is away")
	check(hordes.rallied.size() >= 5, "Friends come")
	var friend := hordes.rallied[0]
	check(realm.diplomacy.at_war(Realm.PLAYER, friend), "The war goes on underneath")
	check(not realm.events.may_attack(realm, Realm.PLAYER, friend), "But not now")
	check(realm.events.may_attack(realm, friend, Realm.HORDE), "Against the horde")
	check_eq(hordes.answer(realm, state, Hordes.RALLY), {}, "Once a wave")
	for army in Hordes.armies(realm):
		realm.remove_army(army)
	hordes.run_turn(realm, state)
	check(realm.events.may_attack(realm, Realm.PLAYER, friend), "The horde gone, the truce ends")


func test_a_bribe_keeps_them_off_our_land() -> void:
	var good := 0
	var bad := 0
	for i in 12:
		var state := _state()
		var realm := state.realm
		var hordes := realm.events.hordes
		_wave(state, 0)
		hordes.rng.seed = i
		state.stockpile.add({&"ore": 500, &"hardwood": 500, &"horses": 500})
		var food: int = state.stockpile.get_amount(&"food")
		var before_horses: int = state.stockpile.get_amount(&"horses")
		var cost: int = Hordes.bribe_cost()[&"food"]
		var before := realm.diplomacy.relation(Realm.PLAYER, _nation(state, 1).id)
		var paid := hordes.answer(realm, state, Hordes.BRIBE)
		if paid.good:
			good += 1
			check_eq(food - state.stockpile.get_amount(&"food"), cost, "All of it")
			check(Hordes.armies(realm).all(func(army: NationArmy) -> bool:
				return not army.has_target() or realm.towns[army.target].owner != Realm.PLAYER), "They turn aside")
			check_eq(realm.diplomacy.relation(Realm.PLAYER, _nation(state, 1).id), before + Hordes.BRIBE_RELATION, "The others despise us")
		else:
			bad += 1
			check_eq(food - state.stockpile.get_amount(&"food"), ceili(cost * 0.5), "Half is gone")
			check_eq(hordes.quiet_until, 0, "For nothing")
			check_eq(before_horses - state.stockpile.get_amount(&"horses"), ceili(Hordes.BRIBE_RARE * 0.5), "Of the rare goods too")
	check(good > bad and bad > 0, "Mostly works")


func test_discord_cuts_them_down_or_angers_them() -> void:
	var good := 0
	for i in 16:
		var state := _state()
		var hordes := state.realm.events.hordes
		_wave(state, 10, 400, 2)
		hordes.rng.seed = i
		var result := hordes.answer(state.realm, state, Hordes.DISCORD)
		if result.good:
			good += 1
			check(Hordes.armies(state.realm).all(func(army: NationArmy) -> bool: return army.soldiers == 300), "A quarter lost")
		else:
			check(hordes.grudge, "Our land first")
	check(good > 0 and good < 10, "A gamble")


func test_a_freed_town_is_given_back_or_kept() -> void:
	for give: bool in [true, false]:
		var state := _state()
		var realm := state.realm
		var hordes := realm.events.hordes
		var nation := _nation(state, 1)
		var town := realm.towns[5]
		_wave(state, 10)
		town.owner = Realm.HORDE
		hordes.taken_from[5] = nation.id
		realm.capture(state, town)
		hordes.note_freed(realm, 5)
		check_eq(realm.events.pending, [RealmEvents.FREED] as Array[StringName], "It asks")
		var before := realm.diplomacy.relation(Realm.PLAYER, nation.id)
		check(hordes.answer_freed(realm, state, give).good, "Answered")
		check_eq(town.owner, nation.id if give else Realm.PLAYER, "Theirs or ours")
		check_eq(realm.diplomacy.relation(Realm.PLAYER, nation.id), before + (Hordes.RETURN_RELATION if give else 0), "Gratitude")
		check(realm.events.pending.is_empty() and hordes.freed.is_empty(), "Done")


func test_the_seal_needs_ten_turns_in_a_row() -> void:
	var state := _state()
	var realm := state.realm
	var seal := realm.events.seal
	seal.appear(realm, 7)
	check_eq(RealmSeal.HOLD, 10, "A long hold")
	for i in RealmSeal.HOLD - 1:
		seal.end_turn(realm)
	check(not seal.won, "Not yet")
	realm.towns[7].owner = Realm.PLAYER
	seal.end_turn(realm)
	check_eq(seal.held, 0, "A new holder starts anew")
	for i in RealmSeal.HOLD:
		seal.end_turn(realm)
	check(seal.mastered_by(Realm.PLAYER), "Ours")
	check(seal.unrest() < 1.0 and seal.submission_bonus() > 0.0, "The realm bows")
	realm.towns[7].owner = Realm.HORDE
	realm.outsider(Realm.HORDE)
	seal.sync(realm)
	check(not seal.won and is_equal_approx(seal.unrest(), 1.0), "Lost with the town")
	for i in RealmSeal.HOLD:
		seal.end_turn(realm)
	check(seal.mastered_by(Realm.HORDE), "The horde can have it")


func test_a_nation_with_the_seal_shakes_our_vassals() -> void:
	var state := _state()
	var realm := state.realm
	realm.submit(state, _nation(state, 1))
	var vassal := _nation(state, 1)
	vassal.loyalty = 60
	realm.events.seal.appear(realm, 5)
	check_eq(realm.events.seal.holder, Realm.PLAYER, "A vassal's town counts as ours")
	realm.events.seal.appear(realm, 20)
	for i in RealmSeal.HOLD:
		realm.events.seal.end_turn(realm)
	check_eq(vassal.loyalty, 40, "They waver")
	check(is_equal_approx(realm.events.seal.unrest(), 1.0 + RealmSeal.THEIR_UNREST), "So do the towns")
	for i in 20:
		realm.events.seal.end_turn(realm)
	check_eq(vassal.loyalty, 50, "Half of it comes back")
	check(is_equal_approx(realm.events.seal.unrest(), 1.0), "And the towns calm down")


func test_saving() -> void:
	var state := _state()
	var realm := state.realm
	var hordes := realm.events.hordes
	_wave(state, 10, 0, 2)
	hordes.taken_from[12] = _nation(state, 2).id
	hordes.rallied.append(_nation(state, 1).id)
	hordes.quiet_until = 40
	realm.events.seal.appear(realm, 20)
	realm.events.seal.held = 3
	realm.towns[12].owner = Realm.HORDE
	var data: Dictionary = JSON.parse_string(JSON.stringify(state.to_save()))
	var other := _new_state()
	other.load_save(data)
	var loaded := other.realm.events.hordes
	check_eq(Hordes.armies(other.realm).size(), 2, "The armies")
	check_eq(Hordes.armies(other.realm)[0].town, -1, "Outside")
	check_eq(other.realm.nations[Realm.HORDE].name, "Man tộc", "Their name")
	check_eq(loaded.taken_from.get(12), _nation(state, 2).id, "Whose town")
	check_eq(loaded.rallied, hordes.rallied, "Who stands with us")
	check_eq(loaded.quiet_until, 40, "The bribe")
	check_eq(other.realm.events.seal.town, 20, "The seal")
	check_eq(other.realm.events.seal.held, 3, "Its count")
