extends "res://tests/test_suite.gd"
## M26b (GDD §52b): named clan leaders, their lines and asking to serve.

var terrains := TerrainLibrary.load_all()


func _state() -> KingdomState:
	var gen := PieceGenerator.new(PieceShapeLibrary.load_all(), terrains, 1)
	var state := KingdomState.new(BoardData.create_starting_board(12), PieceHand.new(gen), terrains,
			BuildingData.load_all(), UnitData.load_all(), 3)
	state.start()
	return state


func _clan_of(state: KingdomState, personality: int) -> StringName:
	for clan_id: StringName in state.diplomacy.clans:
		if state.diplomacy.clans[clan_id].data.personality == personality:
			return clan_id
	return &""


func test_every_clan_has_a_named_leader() -> void:
	var state := _state()
	for clan_id: StringName in state.diplomacy.clans:
		var leader := state.clan_leaders.leader_of(state, clan_id)
		check(leader.name != "", "Named")
		check(leader.look.portrait != "", "A pool portrait")
	check(state.clan_leaders.leader_of(state, _clan_of(state, ClanData.Personality.AGGRESSIVE)) is General,
			"Aggressive clans: a general")
	check(state.clan_leaders.leader_of(state, _clan_of(state, ClanData.Personality.MERCHANT)) is Advisor,
			"Merchants: an advisor")


func test_every_topic_has_lines_for_every_personality() -> void:
	var lines := ClanLeaders.lines()
	for topic in ["we_declare", "they_declare", "peace_yes", "peace_no", "pact_yes", "pact_no", "alliance_yes",
			"alliance_no", "join", "leave"]:
		for key in ClanLeaders.PERSONALITY_KEYS:
			var options: Array = lines.get(topic, {}).get(key, [])
			check(options.size() >= 2, "%s / %s" % [topic, key])
			for text: String in options:
				check(not text.contains("bạn"), "No leader calls the ruler bạn: " + text)
	var state := _state()
	var clan_id := _clan_of(state, ClanData.Personality.PEACEFUL)
	var text := state.clan_leaders.line(state, clan_id, &"join")
	check(not text.contains("{"), "Placeholders filled")


func test_join_chance_follows_the_relation_at_war() -> void:
	check(is_equal_approx(ClanLeaders.join_chance(0), 0.30), "0 → 30%")
	check(is_equal_approx(ClanLeaders.join_chance(40), 0.50), "+40 → 50%")
	check(is_equal_approx(ClanLeaders.join_chance(-100), ClanLeaders.JOIN_MIN), "At least 5%")
	check(is_equal_approx(ClanLeaders.join_chance(100), ClanLeaders.JOIN_MAX), "At most 80%")
	var state := _state()
	var clan_id := _clan_of(state, ClanData.Personality.PEACEFUL)
	state.diplomacy.change_relation(clan_id, 30 - state.diplomacy.clans[clan_id].relation, Diplomacy.MEMORY_EVENT)
	var before := state.diplomacy.clans[clan_id].relation
	state.wars.fronts[clan_id].truce_turns = 0
	state.wars._declare(clan_id, &"", &"")
	check_eq(state.wars.fronts[clan_id].war_relation, before, "Kept from before the declaration")


func test_accepting_adds_the_officer() -> void:
	var state := _state()
	var clan_id := _clan_of(state, ClanData.Personality.AGGRESSIVE)
	var leader := state.clan_leaders.leader_of(state, clan_id)
	state.castle_level = 3
	check(state.clan_leaders.accept(state, clan_id), "Joined")
	var joined: General = state.generals.generals.back()
	check_eq(joined.name, leader.name, "Same name")
	check_eq(joined.stars, leader.stars, "Stars by the clan's strength")
	var merchant := _clan_of(state, ClanData.Personality.MERCHANT)
	var count := state.advisors.advisors.size()
	check(state.clan_leaders.accept(state, merchant), "Joined as advisor")
	check_eq(state.advisors.advisors.size(), count + 1, "One more advisor")


func test_saved_and_loaded() -> void:
	var state := _state()
	var clan_id := _clan_of(state, ClanData.Personality.ISOLATED)
	var leader := state.clan_leaders.leader_of(state, clan_id)
	var copy := ClanLeaders.new()
	copy.load_save(JSON.parse_string(JSON.stringify(state.clan_leaders.to_save())))
	check_eq(copy.leaders[clan_id].name, leader.name, "Same name")
	check_eq(copy.leaders[clan_id].look.portrait, leader.look.portrait, "Same portrait")
	check(copy.leaders[clan_id] is Advisor, "Same kind")
