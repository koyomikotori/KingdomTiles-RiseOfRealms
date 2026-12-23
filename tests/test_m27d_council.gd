extends "res://tests/test_suite.gd"
## M27d (GDD §53d): vassals early — protection and demands to bow, the reach of our own rule, years of
## service, loyalty of crowned kings, plots, and the council's petitions.

var terrains := TerrainLibrary.load_all()


func _state(seed_value: int = 3) -> KingdomState:
	var gen := PieceGenerator.new(PieceShapeLibrary.load_all(), terrains, 1)
	var state := KingdomState.new(BoardData.create_starting_board(12), PieceHand.new(gen), terrains,
			BuildingData.load_all(), UnitData.load_all(), seed_value)
	state.start()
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
	return state


func _crowned(state: KingdomState, region: int = 1) -> Realm.Nation:
	var realm := state.realm
	var nation := realm.nation_in(region)
	realm.capture(state, realm.towns[nation.capital()])
	realm.destroy_nation(state, nation.id)
	var king := state.generals.generate(4)
	king.loyalty = 83
	state.generals.generals.append(king)
	check_eq(realm.crown(state, nation.id, king), Realm.Result.OK, "Crowned")
	return nation


func _submitted(state: KingdomState, region: int) -> Realm.Nation:
	var nation := state.realm.nation_in(region)
	state.realm.submit(state, nation)
	return nation


func _envoy(state: KingdomState) -> Advisor:
	var advisor := state.advisors.generate(4)
	advisor.diplomacy = 8
	state.advisors.advisors.append(advisor)
	return advisor


func test_a_pressed_neighbor_asks_for_protection() -> void:
	var state := _state()
	var realm := state.realm
	realm.diplomacy.bloc.clear()
	var weak := realm.nation_in(1)
	var strong := realm.nation_in(2)
	for town in realm.towns:
		town.garrison = 400 if town.owner == strong.id else 50
	check(realm.protection_from(state, weak, state.turn + 1) == strong, "Its much stronger neighbor")
	realm.diplomacy.set_pact(realm, state, Realm.PLAYER, strong.id, RealmDiplomacy.Pact.NAP, 15)
	check(realm.protection_from(state, weak, state.turn + 1) == null, "Not against a treaty of ours")
	realm.diplomacy.set_pact(realm, state, Realm.PLAYER, strong.id, RealmDiplomacy.Pact.NEUTRAL)
	for i in 200:
		realm._submission_turn(state)
		if realm.pending_submission == weak.id:
			break
	check_eq(realm.pending_protection, strong.id, "Says who presses it")
	check_eq(realm.accept_submission(state), Realm.Result.OK, "Taken in")
	check(weak.submitted, "Our vassal, all five towns its own")
	check(realm.diplomacy.at_war(Realm.PLAYER, strong.id), "Its war is ours")


func test_demanding_submission() -> void:
	var state := _state()
	var realm := state.realm
	var dip := realm.diplomacy
	var near := realm.nation_in(1)
	var envoy := _envoy(state)
	check_eq(dip.check_demand(realm, state, realm.nation_in(8).id, envoy), RealmDiplomacy.Result.NOT_NEIGHBOR, "Not the far corner")
	var before := dip.demand_chance(realm, state, near.id, envoy)
	for i in 20:
		state.army.add_squad(&"swordsman", 100)
	check(dip.demand_chance(realm, state, near.id, envoy) > before, "More soldiers, more weight")
	var alone := dip.demand_chance(realm, state, near.id, envoy)
	_submitted(state, 5)
	check(dip.demand_chance(realm, state, near.id, envoy) < alone, "The others grow wary")
	for town in realm.towns:
		if town.owner == near.id:
			town.garrison = 5
	var bowed := false
	for i in 60:
		envoy.away = false
		near.demand_after = 0
		if dip.demand(realm, state, near.id, envoy).accepted:
			bowed = true
			break
		check_eq(near.demand_after, state.turn + RealmDiplomacy.DEMAND_WAIT, "Refused: wait")
	check(bowed and near.submitted, "In the end it bows")


func test_the_reach_of_our_own_rule() -> void:
	var state := _state()
	var realm := state.realm
	var taken: Array[Realm.Town] = []
	for town in realm.towns:
		if town.nation != Realm.PLAYER and taken.size() < Realm.DIRECT_LIMIT + 2:
			realm.capture(state, town)
			taken.append(town)
	check_eq(realm.over_reach(), 2, "Two too many")
	check_eq(realm.town_yield(taken[0])[&"food"], roundi(Realm.TOWN_YIELD[&"food"] * 0.9), "Every one pays 10% less")
	var turn := state.turn + 5
	check(absf(realm.revolt_chance(taken[0], turn) - (Realm.REVOLT_CHANCE + 2 * Realm.DIRECT_REVOLT)) < 0.00001, "And is more restless")
	var nation: Realm.Nation = realm.nations[taken[0].nation]
	nation.destroyed = true
	var king := state.generals.generate(4)
	state.generals.generals.append(king)
	realm.crown(state, nation.id, king)
	check_eq(realm.over_reach(), 0, "A vassal's land does not count")
	check_eq(realm.town_yield(taken[9])[&"food"], Realm.TOWN_YIELD[&"food"], "Full again")


func test_years_of_service_pay() -> void:
	var state := _state()
	var realm := state.realm
	var nation := _crowned(state)
	var first := realm.tribute_from(nation)[&"food"]
	var perk: Array = Realm.PERKS[nation.id]
	var before := state.modifier(perk[0])
	for i in Realm.SERVICE_RANKS[0]:
		realm._submission_turn(state)
	check_eq(nation.rank(), 1, "First rank")
	check_eq(realm.tribute_from(nation)[&"food"], roundi(first * 1.25), "+25% tribute")
	check(absf(state.modifier(perk[0]) - before - perk[1][0]) < 0.00001, "Its gift reaches the kingdom")
	nation.service = Realm.SERVICE_RANKS[2]
	check_eq(realm.tribute_from(nation)[&"food"], first * 2, "Doubled at the top")
	nation.relief_turns = 3
	nation.relief = 1.0
	check(realm.tribute_from(nation).is_empty(), "Nothing while let off")


func test_a_crowned_king_may_break_away_with_the_land() -> void:
	var state := _state()
	var realm := state.realm
	var nation := _crowned(state)
	check_eq(nation.loyalty, 83, "As loyal as the general was")
	check_eq(_submitted(state, 3).loyalty, Realm.LOYALTY_START, "One that bowed starts at 50")
	var land := realm.region_towns(nation.region)
	nation.loyalty = 0
	var report := realm._submission_turn(state)
	check_eq(report.broke_away, [nation.name], "Gone")
	check(not nation.destroyed and nation.vassal == null, "The old nation stands again")
	check(land.all(func(town: Realm.Town) -> bool: return town.owner == nation.id and town.garrison > 0), "With its towns")
	check(realm.diplomacy.at_war(Realm.PLAYER, nation.id), "At war with us")
	check(RealmWar.live_nations(realm).has(nation), "To be conquered again")


func test_two_shaky_vassals_plot_together() -> void:
	var state := _state()
	var realm := state.realm
	var a := _crowned(state)
	var b := _submitted(state, 3)
	b.loyalty = 20
	a.loyalty = 60
	for i in 60:
		realm._submission_turn(state)
	check(b.vassal != null, "One alone does not rise")
	a.loyalty = 20
	a.watched = 1000
	for i in 60:
		realm._submission_turn(state)
	check(a.vassal != null and b.vassal != null, "Nor with a watched one")
	a.watched = 0
	for i in 100:
		a.loyalty = 20 if a.vassal != null else a.loyalty
		b.loyalty = 20 if b.vassal != null else b.loyalty
		realm._submission_turn(state)
		if a.vassal == null:
			break
	check(a.vassal == null and b.vassal == null, "They rise together")


func test_the_council_meets_every_eight_turns() -> void:
	var state := _state()
	var realm := state.realm
	var council := realm.council
	council.end_turn(realm, state)
	check_eq(council.next_turn, 0, "No vassal, no council")
	_crowned(state)
	council.end_turn(realm, state)
	check_eq(council.next_turn, state.turn + 1 + VassalCouncil.FIRST_COUNCIL, "Soon after the first vassal")
	state.turn = council.next_turn - 1
	council.end_turn(realm, state)
	check_eq(council.petitions.size(), 1, "One petition")
	check_eq(council.next_turn, state.turn + 1 + VassalCouncil.COUNCIL_EVERY, "The next in eight turns")
	_submitted(state, 3)
	_submitted(state, 4)
	state.turn = council.next_turn - 1
	council.end_turn(realm, state)
	check_eq(council.petitions.size(), 2, "Two from three vassals")
	check(council.petitions[0].nation != council.petitions[1].nation, "By two kings")


func test_every_petition_can_be_answered_every_way() -> void:
	for kind in VassalCouncil.KINDS:
		var index := 0
		while true:
			var state := _state()
			var realm := state.realm
			var council := realm.council
			state.stockpile.add({&"food": 2000, &"wood": 2000, &"stone": 2000, &"ore": 2000})
			var a := _submitted(state, 1)
			var b := _submitted(state, 3)
			a.temper = VassalCouncil.Temper.LOYAL
			b.temper = VassalCouncil.Temper.WARLIKE
			b.loyalty = 30
			council.petitions.append(council.make(realm, state, a, kind))
			check(council.holds(realm, council.petitions[0]), "%s holds" % kind)
			check(VassalCouncil.speech(realm, council.petitions[0]) != "", "%s is spoken" % kind)
			var options := council.options(realm, state, council.petitions[0])
			var before := {a.id: a.loyalty, b.id: b.loyalty}
			var picked := council.answer(realm, state, index)
			if picked.is_empty():
				check(options[index].blocked != "", "%s %d refused for a reason" % [kind, index])
			else:
				check(council.petitions.is_empty(), "%s answered" % kind)
				for id: StringName in picked.loyalty:
					check_eq(realm.nations[id].loyalty, clampi(before[id] + picked.loyalty[id], 0, 100), "%s %d: loyalty" % [kind, index])
			index += 1
			if index >= options.size():
				break


func test_a_campaign_and_relief_run_out() -> void:
	var state := _state()
	var realm := state.realm
	var council := realm.council
	var a := _submitted(state, 1)
	council.petitions.append(council.make(realm, state, a, VassalCouncil.CAMPAIGN))
	var enemy: StringName = council.petitions[0].other
	council.answer(realm, state, 0)
	check_eq(council.attack_ratio(enemy), VassalCouncil.CAMPAIGN_RATIO, "Bolder against the enemy")
	check(realm.diplomacy.at_war(Realm.PLAYER, enemy), "And we are at war")
	council.petitions.append(council.make(realm, state, a, VassalCouncil.RELIEF))
	council.answer(realm, state, 0)
	check(realm.tribute().is_empty(), "No tribute")
	for i in VassalCouncil.CAMPAIGN_TURNS:
		realm._submission_turn(state)
	check_eq(council.attack_ratio(enemy), RealmWar.NATION_RATIO, "Over")
	check(not realm.tribute().is_empty(), "Paying again")


func test_it_is_all_saved() -> void:
	var state := _state()
	var realm := state.realm
	var a := _crowned(state)
	a.loyalty = 41
	a.service = 16
	a.relief_turns = 4
	a.relief = 0.5
	a.temper = 2
	realm.council.next_turn = 77
	realm.council.petitions.append(realm.council.make(realm, state, a, VassalCouncil.GIFT))
	var data: Dictionary = JSON.parse_string(JSON.stringify(realm.to_save(state)))
	var again := Realm.new()
	again.load_save(data, state)
	var loaded: Realm.Nation = again.nations[a.id]
	check_eq([loaded.loyalty, loaded.service, loaded.relief_turns, loaded.relief, loaded.temper], [41, 16, 4, 0.5, 2], "The vassal")
	check_eq(again.council.next_turn, 77, "The next council")
	check_eq(again.council.petitions[0].officer.name, realm.council.petitions[0].officer.name, "The gift's officer")
	data.nations[String(a.id)].erase("loyalty")
	again.load_save(data, state)
	check_eq(again.nations[a.id].loyalty, 83, "An old save's king: the general's")
