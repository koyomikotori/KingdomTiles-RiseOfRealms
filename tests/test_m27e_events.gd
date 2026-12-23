extends "res://tests/test_suite.gd"
## M27e (GDD §53e): events of the realm — when they come, disasters over a region, a contested throne,
## the tournament, the messenger's scene and saving.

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
	advisor.set({&"admin": "admin", &"military": "strategy"}[stat], points)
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


func test_events_come_eight_to_twelve_turns_apart() -> void:
	RealmEvents.enabled = true
	for seed_value in 6:
		var state := _state(seed_value)
		var events := state.realm.events
		check(events.next_turn - state.turn >= RealmEvents.FIRST_AFTER, "A quiet start")
		var turns: Array[int] = []
		var kinds: Array[StringName] = []
		for i in 60:
			events.end_turn(state.realm, state)
			state.turn += 1
			for kind in events.pending:
				if not kind in [RealmEvents.CROWNED, RealmEvents.SEAL_WON]:
					turns.append(state.turn)
					kinds.append(kind)
		check(turns.size() >= 4, "They keep coming (%d)" % turns.size())
		for i in range(1, turns.size()):
			check(turns[i] - turns[i - 1] >= RealmEvents.EVERY.x and turns[i] - turns[i - 1] <= RealmEvents.EVERY.y,
					"%d turns apart" % (turns[i] - turns[i - 1]))
			check(kinds[i] != kinds[i - 1], "Not the same twice in a row")
	RealmEvents.enabled = false


func test_disasters_follow_the_season() -> void:
	check(RealmEvents.DROUGHT in RealmEvents.disaster_kinds(Seasons.Season.AUTUMN), "Drought in autumn")
	check(not RealmEvents.DROUGHT in RealmEvents.disaster_kinds(Seasons.Season.SPRING), "None in spring")
	check(RealmEvents.FLOOD in RealmEvents.disaster_kinds(Seasons.Season.SPRING), "Floods in spring")
	check_eq(RealmEvents.disaster_kinds(Seasons.Season.WINTER), [RealmEvents.PLAGUE] as Array[StringName], "Only the plague in winter")


func test_drought_stops_yield_and_recovery() -> void:
	var state := _state()
	var realm := state.realm
	var capital := realm.nation_in(1).capital()
	realm.capture(state, realm.towns[capital])
	check(not realm.town_yield(realm.towns[capital]).is_empty(), "It yields")
	var share := realm.replenish_share(capital, 0.1)
	check(share > 0.0, "Our armies recover there")
	realm.events.strike_region(realm, RealmEvents.DROUGHT, 1)
	for amount: int in realm.town_yield(realm.towns[capital]).values():
		check_eq(amount, 0, "Nothing grows")
	check_eq(realm.replenish_share(capital, 0.1), 0.0, "Nobody recovers")
	check(realm.town_yield(realm.towns[Realm.HOME_CAPITAL]) is Dictionary, "Elsewhere life goes on")


func test_flood_cuts_the_roads() -> void:
	var state := _state()
	var realm := state.realm
	var from := -1
	var to := -1
	for road in RealmMap.roads():
		if RealmMap.region_of(road.x) == 1 and RealmMap.region_of(road.y) == 1:
			from = road.x
			to = road.y
	var army := _army(state, from, realm.nation_in(1).id, 200)
	army.target = to
	realm.events.strike_region(realm, RealmEvents.FLOOD, 1)
	check(realm.events.road_cut(from, to), "Under water")
	check(realm.events.open_neighbors(from).is_empty(), "No way out")
	check(not army.has_target(), "The attack is off")
	check_eq(realm.events.yield_share(from), 0.5, "Half the yield")
	realm.events.disasters.clear()
	check(not realm.events.open_neighbors(from).is_empty(), "Open again")


func test_the_plague_takes_soldiers() -> void:
	var state := _state()
	var realm := state.realm
	var town := realm.towns[realm.nation_in(1).capital()]
	town.garrison = 100
	var army := _army(state, town.id, town.owner, 200)
	var elsewhere := realm.towns[realm.nation_in(2).capital()].garrison
	realm.events.strike_region(realm, RealmEvents.PLAGUE, 1)
	realm.events.strike(realm, state)
	check_eq(town.garrison, 94, "Six in a hundred")
	check_eq(army.soldiers, 188, "The army too")
	check_eq(realm.towns[realm.nation_in(2).capital()].garrison, elsewhere, "Not elsewhere")
	realm.events.disasters.clear()
	realm.events.strike_region(realm, RealmEvents.PLAGUE, RealmMap.HOME_REGION)
	var before := state.army.squads[0].soldiers
	realm.events.strike(realm, state)
	check(state.army.squads[0].soldiers < before, "Our soldiers at home fall ill")


func test_opening_the_stores() -> void:
	var state := _state()
	var realm := state.realm
	var events := realm.events
	events.strike_region(realm, RealmEvents.PLAGUE, RealmMap.HOME_REGION)
	var ids := events.disaster_options(realm, state).map(func(option: Dictionary) -> StringName: return option.id)
	check_eq(ids, [RealmEvents.STORES, RealmEvents.ENDURE], "Our own land: open the stores or not")
	var food := state.stockpile.get_amount(&"food")
	var result := events.answer_disaster(realm, state, RealmEvents.STORES)
	check(result.good, "Always works")
	check_eq(food - state.stockpile.get_amount(&"food"), RealmEvents.STORES_FOOD * 5, "Paid per town")
	check_eq(events.disasters[0].turns_left, 2, "Over two turns sooner")
	check(events.pending.is_empty(), "Answered")
	check(events.answer_disaster(realm, state, RealmEvents.STORES).is_empty(), "Only once")


func test_land_left_alone_revolts_more() -> void:
	var state := _state()
	var realm := state.realm
	var town := realm.towns[realm.nation_in(1).capital()]
	realm.capture(state, town)
	town.captured_turn = state.turn - 5
	var before := realm.revolt_chance(town, state.turn)
	realm.events.strike_region(realm, RealmEvents.PLAGUE, 1)
	check(not realm.events.answer_disaster(realm, state, RealmEvents.ENDURE).good, "The people suffer")
	check(before > 0.0 and is_equal_approx(realm.revolt_chance(town, state.turn), before * RealmEvents.ENDURE_UNREST), "Unrest")


func test_relief_for_another_nation() -> void:
	var good := 0
	for seed_value in 30:
		var state := _state(seed_value)
		var realm := state.realm
		var nation := realm.nation_in(1)
		realm.events.strike_region(realm, RealmEvents.DROUGHT, 1)
		var before := realm.diplomacy.relation(Realm.PLAYER, nation.id)
		var advisor := _advisor(state, &"admin", 15)
		var result := realm.events.answer_disaster(realm, state, RealmEvents.AID, advisor)
		check(not advisor.is_ready(), "The advisor goes along")
		if result.good:
			good += 1
			check(realm.diplomacy.relation(Realm.PLAYER, nation.id) > before, "They thank us")
		realm.events.end_turn(realm, state)
		realm.events.end_turn(realm, state)
		check(advisor.is_ready(), "Back after two turns")
	check_eq(good, 30, "Fifteen points of Nội chính leave nothing to chance")


func test_answers_need_goods() -> void:
	var state := _state()
	state.stockpile.spend(state.stockpile.get_all())
	var events := state.realm.events
	events.strike_region(state.realm, RealmEvents.DROUGHT, 1)
	check(events.answer_disaster(state.realm, state, RealmEvents.AID).is_empty(), "Nothing to send")
	check_eq(events.pending.size(), 1, "Still asked")
	check(not events.answer_disaster(state.realm, state, RealmEvents.IGNORE).is_empty(), "Looking away is free")


func test_a_contested_throne() -> void:
	var state := _state()
	var realm := state.realm
	var events := realm.events
	var nation := realm.nation_in(1)
	var town := realm.towns[nation.capital()]
	town.garrison = 100
	events.king_dies(realm, state, nation)
	check_eq(town.garrison, 75, "A quarter of the garrison is gone")
	check(events.in_crisis(nation.id), "No army leaves")
	check(not events.crisis.prince.look.is_female() and not events.crisis.uncle.look.is_female(), "Two men")
	var advisor := _advisor(state, &"military", 40)
	check(is_equal_approx(RealmEvents.back_chance(RealmEvents.PRINCE, true, advisor), RealmEvents.CHANCE_MOST), "Never sure")
	check(is_equal_approx(RealmEvents.back_chance(RealmEvents.UNCLE, false), 0.4), "The uncle is the weaker one")
	check(not events.answer_succession(realm, state, RealmEvents.UNCLE, true, advisor).is_empty(), "Backed")
	events.crisis.chance = 1.0
	var before := realm.diplomacy.relation(Realm.PLAYER, nation.id)
	for i in RealmEvents.CRISIS_TURNS:
		events.end_turn(realm, state)
	check(events.crisis == null, "Settled")
	check(events.pending.has(RealmEvents.CROWNED) and events.crowned.right, "We are told")
	check(realm.diplomacy.relation(Realm.PLAYER, nation.id) > before, "A grateful king")
	check(not realm.diplomacy.at_war(Realm.PLAYER, nation.id), "And peace")
	check(events.crowned.goods.get(&"ore", 0) > 0, "The uncle pays back")


func test_backing_a_claimant_is_a_truce() -> void:
	var state := _state()
	var realm := state.realm
	var events := realm.events
	var nation := realm.nation_in(1)
	var mine := realm.towns[RealmMap.town_id(1, 1)]
	realm.capture(state, mine)
	var theirs := -1
	for id in RealmMap.neighbors(mine.id):
		if realm.towns[id].owner == nation.id:
			theirs = id
	var general := state.generals.generate(4)
	state.generals.generals.append(general)
	var force := Realm.Force.new()
	force.general = general
	force.town = mine.id
	realm.forces.append(force)
	check_eq(realm.check_siege(force, theirs), Realm.Result.OK, "At war")
	realm._set_order(force, Realm.SIEGE, theirs, state.turn)
	events.king_dies(realm, state, nation)
	check_eq(realm.check_siege(force, theirs), Realm.Result.OK, "Still open to an attack")
	check(force.has_order(), "The siege goes on while we have not chosen")
	events.answer_succession(realm, state, RealmEvents.PRINCE)
	check(not force.has_order(), "Backing one side calls it off")
	check_eq(realm.check_siege(force, theirs), Realm.Result.TRUCE, "No attack on whom we help")
	check(not events.may_attack(realm, nation.id, Realm.PLAYER), "Nor on us")
	check(events.may_attack(realm, realm.nation_in(2).id, nation.id) == realm.diplomacy.at_war(realm.nation_in(2).id, nation.id), "Others go on")
	events.crisis.chance = 0.0
	for i in RealmEvents.CRISIS_TURNS:
		events.end_turn(realm, state)
	check_eq(realm.check_siege(force, theirs), Realm.Result.OK, "The wrong king: the war resumes")


func test_staying_out_leaves_the_war_alone() -> void:
	var state := _state()
	var realm := state.realm
	var nation := realm.nation_in(1)
	realm.events.king_dies(realm, state, nation)
	realm.events.answer_succession(realm, state, &"")
	check(realm.events.may_attack(realm, Realm.PLAYER, nation.id), "Free to attack")
	check(not realm.can_submit(state, nation, 999), "Nobody there to bow")


func test_a_nation_lost_during_its_crisis() -> void:
	var state := _state()
	var realm := state.realm
	var nation := realm.nation_in(1)
	realm.events.king_dies(realm, state, nation)
	realm.events.answer_succession(realm, state, RealmEvents.UNCLE, true)
	realm.destroy_nation(state, nation.id)
	var news := realm.events.end_turn(realm, state)
	check(realm.events.crisis == null, "Over")
	check(news.any(func(line: String) -> bool: return line.contains("đã mất")), "We are told")


func test_backing_the_loser_of_a_vassal_throne() -> void:
	var state := _state()
	var realm := state.realm
	var events := realm.events
	var nation := realm.nation_in(1)
	realm.submit(state, nation)
	var loyalty := nation.loyalty
	events.king_dies(realm, state, nation)
	check(nation.vassal == events.crisis.prince, "The heir holds the seal")
	var uncle := events.crisis.uncle
	events.answer_succession(realm, state, RealmEvents.PRINCE)
	events.crisis.chance = 0.0
	for i in RealmEvents.CRISIS_TURNS:
		events.end_turn(realm, state)
	check(nation.vassal == uncle, "The uncle rules")
	check_eq(nation.loyalty, maxi(0, loyalty - RealmEvents.CROWN_LOYALTY), "And remembers")


func test_a_tournament_won_by_hand() -> void:
	var state := _state()
	RealmEvents.enabled = true
	var events := state.realm.events
	events.begin(state.realm, state, RealmEvents.TOURNAMENT)
	RealmEvents.enabled = false
	var tournament := events.tournament
	check_eq(tournament.fighters.size(), 8, "Eight fighters")
	var general := state.generals.generate(4)
	general.loyalty = 50
	state.generals.generals.append(general)
	check(tournament.enter(state, general), "Sent")
	check(not state.general_free(general), "It takes the general's turn")
	var last_hp := 0
	for i in Tournament.ROUNDS:
		var spar := tournament.match_spar()
		check(spar.rival_max_hp > last_hp, "Harder each round")
		last_hp = spar.rival_max_hp
		check_eq(spar.tier, Tournament.TIERS[i], "Better timing needed")
		check_eq(spar.rival.title, tournament.fighters[tournament.rival_index()].name, "Against the one in the bracket")
		check(not tournament.finish_match(state, true).is_empty(), "Won")
	check(tournament.over and tournament.is_champion(), "Champion")
	check_eq(tournament.prize.item.rarity, Item.Rarity.LEGENDARY, "A legendary item")
	check(general.loyalty > 50, "Proud")
	check_eq(tournament.rounds.map(func(left: Array) -> int: return left.size()), [8, 4, 2, 1], "The whole bracket")
	check(Spar.RIVALS[0].title != tournament.fighters[1].name, "The usual rivals keep their titles")
	events.dismiss()
	check(events.tournament == null and events.pending.is_empty(), "Done")


func test_out_of_the_tournament() -> void:
	var state := _state()
	var tournament := Tournament.new()
	tournament.gather(state.realm, state.realm.events.rng)
	var general := state.generals.generate(4)
	state.generals.generals.append(general)
	tournament.enter(state, general)
	tournament.match_spar()
	var reward := tournament.finish_match(state, false)
	check(reward.xp > 0, "Still learns")
	check(tournament.over and not tournament.is_champion(), "Out")
	check(tournament.finish_match(state, true).is_empty(), "No second try")


func test_everything_is_saved() -> void:
	var state := _state()
	var events := state.realm.events
	var nation := state.realm.nation_in(2)
	var advisor := _advisor(state, &"admin", 5)
	var general := state.generals.generate(4)
	state.generals.generals.append(general)
	events.strike_region(state.realm, RealmEvents.FLOOD, 1)
	events.answer_disaster(state.realm, state, RealmEvents.AID, advisor)
	events.king_dies(state.realm, state, nation)
	events.answer_succession(state.realm, state, RealmEvents.UNCLE)
	events.tournament = Tournament.new()
	events.tournament.gather(state.realm, events.rng)
	events.tournament.enter(state, general)
	events.tournament.match_spar()
	events.tournament.finish_match(state, true)
	events.pending.append(RealmEvents.TOURNAMENT)
	var data: Dictionary = JSON.parse_string(JSON.stringify(state.to_save()))
	var loaded := _new_state(9)
	loaded.load_save(data)
	var again := loaded.realm.events
	check_eq(again.disasters.size(), 1, "The flood")
	check_eq(again.disasters[0].turns_left, events.disasters[0].turns_left, "Its turns")
	check(again.in_crisis(nation.id) and again.crisis.backed == RealmEvents.UNCLE, "The throne")
	check_eq(again.crisis.uncle.name, events.crisis.uncle.name, "The uncle")
	check_eq(again.helpers.size(), 1, "The advisor away")
	check(not again.helpers[0].advisor.is_ready(), "Still away")
	check_eq(again.pending, [RealmEvents.TOURNAMENT] as Array[StringName], "The window waiting")
	check_eq(again.tournament.round_index(), 1, "The semi-final")
	check_eq(again.tournament.general.name, general.name, "Our general")
	check_eq(again.next_turn, events.next_turn, "The next one")


func test_a_home_drought_costs_food() -> void:
	var state := _state()
	state.realm.events.strike_region(state.realm, RealmEvents.DROUGHT, RealmMap.HOME_REGION)
	var made: int = Economy.buildings_yield(state.board, state.buildings).get(&"food", 0)
	check_eq(state.disaster_loss().get(&"food", 0), roundi(made * 0.5), "Half of what the farms make")


func test_the_messenger_scene() -> void:
	var state := _state()
	var events := state.realm.events
	events.strike_region(state.realm, RealmEvents.DROUGHT, 1)
	var scene := HallScene.of_message(state, events.report(state.realm))
	var screen := Control.new()
	screen.size = Vector2(1280, 720)
	(Engine.get_main_loop() as SceneTree).root.add_child(screen)
	Cutscene.play(screen, scene, func() -> void: pass)
	check(scene.length >= 2.5 and scene.length <= 8.0, "Short")
	for actor in scene.actors:
		check(actor.settled_at() <= scene.length, "Everyone stands still at the end")
	check_eq(scene.bubbles.size(), 1, "He says it")
	screen.queue_free()
