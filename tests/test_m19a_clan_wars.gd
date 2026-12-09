extends "res://tests/test_suite.gd"
## M19a (GDD §42): wars between the AI clans, absorption into clans holding several squares, the
## kingdom's aid, profiting from their wars and the Tham vọng relation factor.

## Fixed map: iron_hills (3, 1) aggressive 155, bamboo_village (2, 1) peaceful 85, silk_road (3, 2)
## is iron_hills' friend; south_farmers (0, 1) borders the kingdom's home (0, 0), west_fortress (1, 1).
const STRONG := &"iron_hills"
const WEAK := &"bamboo_village"

var terrains := TerrainLibrary.load_all()


func _state(squads: int = 0) -> KingdomState:
	var gen := PieceGenerator.new(PieceShapeLibrary.load_all(), terrains, 1)
	var state := KingdomState.new(BoardData.create_starting_board(12), PieceHand.new(gen), terrains,
			BuildingData.load_all(), UnitData.load_all(), 3)
	state.start()
	state.turn = 12
	for i in squads:
		state.army.add_squad(&"swordsman", state.units[&"swordsman"].squad_size)
	return state


func _rng(seed_value: int = 1) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


func _strengths(state: KingdomState, strong: int, weak: int) -> void:
	state.wars.fronts[STRONG].strength = strong
	state.wars.fronts[WEAK].strength = weak


# --- Several squares per clan -----------------------------------------------------------------

func test_absorbing_moves_squares_and_makes_the_winner_stronger() -> void:
	var state := _state()
	var diplomacy := state.diplomacy
	var before_max := state.wars.max_strength_at(STRONG, state.turn + 1)
	state.wars.fronts[STRONG].strength = 100
	check_eq(state.clan_wars.absorb(state, STRONG, WEAK, state.turn), 1, "One square taken")
	check(diplomacy.clans[WEAK].is_gone(), "The loser is gone")
	check_eq(diplomacy.clans[WEAK].absorbed_by, STRONG, "Absorbed by the winner")
	check_eq(diplomacy.clans[STRONG].squares(), [Vector2i(3, 1), Vector2i(2, 1)] as Array[Vector2i], "Two squares")
	check_eq(diplomacy.clan_at(Vector2i(2, 1)), STRONG, "The square is the winner's now")
	check_eq(diplomacy.holder_of(WEAK), STRONG, "The loser's square is held by the winner")
	check_eq(state.wars.fronts[STRONG].strength, 110, "Current strength +10%")
	check_eq(state.wars.fronts[STRONG].max_strength, roundi(before_max * 1.1), "Maximum ×1.1")
	check_eq(diplomacy.distance(STRONG), 3, "Distance from the nearest square (2, 1)")
	check(not diplomacy.in_reach(WEAK) and not diplomacy.borders(WEAK), "Nobody deals with a gone clan")
	check_eq(ClanWars.absorbed_by(diplomacy, STRONG), [WEAK] as Array[StringName], "Listed as absorbed")


func test_absorption_ends_every_treaty_with_the_kingdom() -> void:
	var state := _state()
	var clan := state.diplomacy.clans[WEAK]
	clan.alliance_turns = 10
	clan.pact_turns = 5
	state.wars.fronts[WEAK].at_war = true
	state.clan_officers.ensure(WEAK, state.wars, state.difficulty)
	state.clan_wars.absorb(state, STRONG, WEAK, state.turn)
	check(not clan.is_allied() and not clan.has_pact(), "Treaties gone")
	check(not state.wars.at_war_with(WEAK), "No more war with it")
	check(not state.clan_officers.staffs.has(WEAK), "Its officers are gone")
	check_eq(state.wars.check_declare(WEAK), Wars.DeclareResult.ANNEXED, "Cannot declare war on it")


func test_chains_of_absorption_follow_the_squares() -> void:
	var state := _state()
	state.clan_wars.absorb(state, STRONG, WEAK, state.turn)
	state.clan_wars.absorb(state, &"salt_coast", STRONG, state.turn)
	check_eq(state.diplomacy.clans[&"salt_coast"].squares().size(), 3, "All three squares")
	check_eq(state.diplomacy.holder_of(WEAK), &"salt_coast", "The first square changed hands twice")
	check(state.diplomacy.clans[STRONG].extra_squares.is_empty(), "The middle clan holds nothing")


func test_annexing_a_big_clan_brings_every_square() -> void:
	var state := _state()
	var size_before := state.board.height
	state.clan_wars.absorb(state, STRONG, WEAK, state.turn)
	state.annex_clan(STRONG)
	var territory := state.diplomacy.territory()
	check(Vector2i(3, 1) in territory and Vector2i(2, 1) in territory, "Both squares are ours")
	check_eq(state.wars.count_annexed(), 2, "Two squares annexed")
	check_eq(state.diplomacy.count_united(), 2, "Castle levels count squares")
	check_eq(state.board.height, size_before + Wars.ANNEX_EXPANSION, "Two squares grow the board once (up)")
	check(not state.diplomacy.clans[WEAK].annexed, "The absorbed clan itself is not annexed")


func test_annexing_four_squares_at_once_grows_the_board_twice() -> void:
	var state := _state(4)
	state.annex_clan(&"north_wolves")
	check_eq(state.board.height, 12, "One square: no growth yet")
	for loser: StringName in [WEAK, &"salt_coast", &"silk_road"]:
		state.clan_wars.absorb(state, STRONG, loser, state.turn)
	var owned := state.board.count_owned_cells()
	var castle := state.board.get_cell(Vector2i(5, 5)).building_id
	state.wars.fronts[STRONG].at_war = true
	state.wars.fronts[STRONG].strength = 1
	var simulator := state.create_attack(STRONG, 1, 0)
	check(simulator != null, "Attack ready")
	while not simulator.finished:
		simulator.step()
	simulator.record.winner = BattleRecord.ATTACKER
	var result := state.finish_attack(STRONG, simulator.record)
	check(result.annexed, "Annexed")
	check_eq(result.expansions, [Vector2i.UP, Vector2i.RIGHT], "Squares 2 and 4: two expansions")
	check_eq(state.wars.count_annexed(), 5, "1 + 4 squares")
	check_eq(state.board.height, 12 + Wars.ANNEX_EXPANSION, "Grew up")
	check_eq(state.board.width, 12 + Wars.ANNEX_EXPANSION, "Grew right")
	check_eq(state.board.count_owned_cells(), owned, "Owned land kept")
	check_eq(state.board.get_cell(Vector2i(5, 5 + Wars.ANNEX_EXPANSION)).building_id, castle, "Castle moved down with the new rows")
	check_eq(state.wars.annexations_to_expand(), 1, "One more square to the next growth")


func test_allied_big_clan_counts_its_squares_and_victory_counts_squares() -> void:
	var state := _state()
	state.clan_wars.absorb(state, STRONG, WEAK, state.turn)
	state.diplomacy.clans[STRONG].alliance_turns = 10
	check_eq(state.diplomacy.count_united(), 2, "An ally with two squares counts two")
	for clan_id in state.diplomacy.clans:
		if not state.diplomacy.clans[clan_id].is_gone():
			state.diplomacy.clans[clan_id].alliance_turns = 10
	check(state.victory.is_achieved(state), "Every surviving clan allied wins")


# --- Clan wars ------------------------------------------------------------------------------

func test_who_may_attack_whom() -> void:
	var state := _state()
	var wars := state.clan_wars
	_strengths(state, 300, 100)
	check(wars.can_attack(state, STRONG, WEAK), "A stronger neighbor may attack")
	check(not wars.can_attack(state, WEAK, STRONG), "Not a stronger one")
	state.wars.fronts[&"silk_road"].strength = 10
	check(not wars.can_attack(state, STRONG, &"silk_road"), "Friends never fight")
	state.wars.fronts[&"tiger_clan"].strength = 10
	check(not wars.can_attack(state, STRONG, &"tiger_clan"), "Only bordering clans")
	_strengths(state, 119, 100)
	check(not wars.can_attack(state, STRONG, WEAK), "Needs 1.2 times the strength")
	_strengths(state, 300, 100)
	wars.start_war(STRONG, &"salt_coast")
	check(not wars.can_attack(state, STRONG, WEAK), "One war at a time")
	wars.wars.clear()
	wars.truces[ClanWars.key(STRONG, WEAK)] = 3
	check(not wars.can_attack(state, STRONG, WEAK), "Not during a truce")


func test_weaker_neighbors_tempt_more() -> void:
	var state := _state()
	_strengths(state, 120, 100)
	var close := state.clan_wars.declare_chance(state, STRONG, WEAK)
	check(is_equal_approx(close, 0.04), "Aggressive: 4%")
	_strengths(state, 300, 100)
	check(state.clan_wars.declare_chance(state, STRONG, WEAK) > close, "Weaker target: likelier")
	_strengths(state, 3000, 10)
	check(is_equal_approx(state.clan_wars.declare_chance(state, STRONG, WEAK), 0.04 * ClanWars.MAX_WEAKNESS_FACTOR),
			"Capped")


func test_a_war_wears_both_down_until_one_is_absorbed() -> void:
	var state := _state()
	state.clan_wars.rng.seed = 5
	_strengths(state, 400, 100)
	state.wars.fronts[WEAK].max_strength = 100
	state.clan_wars.start_war(STRONG, WEAK)
	var report := state.clan_wars.end_turn(state, 1)
	check(state.wars.fronts[WEAK].strength < 100, "The defender lost soldiers")
	check(state.wars.fronts[STRONG].strength < 400, "The attacker too")
	check(report.absorbed.is_empty(), "Not over yet")
	state.wars.fronts[WEAK].strength = 10
	report = state.clan_wars.end_turn(state, 1)
	check_eq(report.absorbed.size(), 1, "Absorbed below 15%")
	check_eq(report.absorbed[0].winner, STRONG, "By the attacker")
	check(state.clan_wars.wars.is_empty(), "The war is over")


func test_long_wars_end_in_a_truce() -> void:
	var state := _state()
	state.clan_wars.start_war(STRONG, WEAK).turns = ClanWars.TRUCE_AFTER
	var truce := false
	for i in 200:
		_strengths(state, 300, 250)
		state.wars.fronts[WEAK].max_strength = 250
		state.wars.fronts[STRONG].max_strength = 300
		var report := state.clan_wars.end_turn(state, 1)
		if not report.truces.is_empty():
			truce = true
			break
	check(truce, "A truce came")
	check_eq(state.clan_wars.truces.get(ClanWars.key(STRONG, WEAK), 0), ClanWars.TRUCE_TURNS, "Truce for 10 turns")
	check(not state.clan_wars.at_war(STRONG, WEAK), "No more war")


func test_no_more_than_three_wars_and_none_early() -> void:
	var state := _state()
	for clan_id in state.wars.fronts:
		state.wars.fronts[clan_id].strength = 50
	# Every aggressive clan towers over its neighbors.
	for clan_id in state.diplomacy.clans:
		if state.diplomacy.clans[clan_id].data.personality == ClanData.Personality.AGGRESSIVE:
			state.wars.fronts[clan_id].strength = 400
	for i in 30:
		state.clan_wars.end_turn(state, 1)
	check(state.clan_wars.wars.is_empty(), "No clan war before turn %d" % ClanWars.FIRST_TURN)
	var declared := 0
	for i in 300:
		declared += state.clan_wars.end_turn(state, 20).declared.size()
		check(state.clan_wars.wars.size() <= ClanWars.MAX_WARS, "At most three wars")
	check(declared > 0, "Wars broke out")


func test_regrowth_is_halved_during_a_clan_war() -> void:
	var state := _state()
	var front := state.wars.fronts[WEAK]
	front.strength = 0
	state.wars.end_turn(_rng(), state.turn)
	var normal := front.strength
	front.strength = 0
	state.clan_wars.start_war(STRONG, WEAK)
	state.wars.end_turn(_rng(), state.turn)
	check(front.strength < normal and front.strength > 0, "Half the regrowth (%d < %d)" % [front.strength, normal])


# --- The kingdom and their wars ------------------------------------------------------------

func test_ambition_lowers_the_relation() -> void:
	var state := _state()
	var clan := state.diplomacy.clans[STRONG]
	var before := clan.relation
	state.clan_wars.absorb(state, STRONG, WEAK, state.turn)
	check_eq(clan.lasting_factors()[&"ambition"], -Diplomacy.AMBITION_PER_SQUARE, "−6 for one more square")
	check_eq(clan.relation, before - Diplomacy.AMBITION_PER_SQUARE, "Relation lower")
	for i in 6:
		clan.extra_squares.append(Vector2i(5, 5))
	check_eq(clan.lasting_factors()[&"ambition"], -Diplomacy.MAX_AMBITION, "Capped at −24")
	var ids: Array = []
	for factor in state.diplomacy.relation_factors(STRONG):
		ids.append(factor.id)
	check(&"ambition" in ids, "Shown among the relation factors")


func test_clans_at_war_pay_more_for_war_goods() -> void:
	var state := _state()
	var food := state.diplomacy.price_factor(WEAK, &"food", &"wood")
	var stone := state.diplomacy.price_factor(WEAK, &"stone", &"wood")
	state.clan_wars.start_war(STRONG, WEAK)
	check(is_equal_approx(state.diplomacy.price_factor(WEAK, &"food", &"wood"), food * Diplomacy.WAR_DEMAND_BONUS),
			"Food 25% dearer")
	check(is_equal_approx(state.diplomacy.price_factor(WEAK, &"stone", &"wood"), stone), "Stone unchanged")


func test_attacking_a_clan_at_war_pleases_its_enemy() -> void:
	var state := _state()
	state.clan_wars.start_war(&"south_farmers", &"west_fortress")
	var before := state.diplomacy.clans[&"west_fortress"].relation
	var bystander_before := state.diplomacy.clans[&"north_wolves"].relation
	check_eq(state.wars.declare_war(&"south_farmers"), Wars.DeclareResult.OK, "War declared")
	check_eq(state.diplomacy.clans[&"west_fortress"].relation, before + ClanWars.COMMON_ENEMY_RELATION,
			"Common enemy +10")
	check(state.diplomacy.clans[&"north_wolves"].relation < bystander_before, "Others still frown")


func test_aid_event_and_battle() -> void:
	var state := _state(6)
	state.diplomacy.change_relation(WEAK, 80, Diplomacy.MEMORY_EVENT)
	_strengths(state, 600, 200)
	var event := state.events.events[&"clan_war_aid"]
	check(state.events.pick_clan(state, event, _rng()) == &"", "Nobody to help without a war")
	state.clan_wars.start_war(STRONG, WEAK)
	check_eq(state.events.pick_clan(state, event, _rng()), WEAK, "The defender asks for help")
	check(not state.events.fill(state, event.text, WEAK).contains("{"), "{enemy} and {clan} filled")
	state.events.pending = [{"event_id": &"clan_war_aid", "clan_id": WEAK}] as Array[Dictionary]
	var result := state.events.resolve(state, _rng(), 0)
	check_eq(result.get("battle"), EventBattles.CLAN_AID, "A battle follows")
	var battle := state.events.pending_battle
	var simulator := EventBattles.start(state, battle, _rng())
	check(simulator != null, "It can be fought")
	var enemy_soldiers: int = simulator.record.sides[BattleRecord.DEFENDER].start_total()
	# 30% of the attacker, plus its general's bodyguard.
	var share := roundi(600 * ClanWars.AID_ENEMY_SHARE)
	check(enemy_soldiers >= share and enemy_soldiers <= share + 30, "30%% of the attacker (%d)" % enemy_soldiers)
	while not simulator.finished:
		simulator.step()
	simulator.record.winner = BattleRecord.ATTACKER
	var relation_before := state.diplomacy.clans[WEAK].relation
	var lost := BattleOutcome.soldiers_lost(simulator.record, BattleRecord.DEFENDER)
	var finished := EventBattles.finish(state, battle, simulator.record)
	check(finished.won, "Won")
	check_eq(state.diplomacy.clans[WEAK].relation, mini(100, relation_before + ClanWars.AID_WON_RELATION), "+15")
	var expected := 600 - lost
	expected -= roundi(expected * ClanWars.AID_WIN_DAMAGE)
	check_eq(state.wars.fronts[STRONG].strength, expected, "The attacker lost the battle's dead and 25% more")


func test_refusing_aid_costs_relation() -> void:
	var state := _state(6)
	state.diplomacy.change_relation(WEAK, 80, Diplomacy.MEMORY_EVENT)
	state.clan_wars.start_war(STRONG, WEAK)
	var before := state.diplomacy.clans[WEAK].relation
	state.events.pending = [{"event_id": &"clan_war_aid", "clan_id": WEAK}] as Array[Dictionary]
	state.events.resolve(state, _rng(), 1)
	check_eq(state.diplomacy.clans[WEAK].relation, before + ClanWars.AID_REFUSED_RELATION, "−5")


func test_aid_battle_is_off_once_the_war_ended() -> void:
	var state := _state(6)
	state.clan_wars.start_war(STRONG, WEAK)
	var battle := {"kind": EventBattles.CLAN_AID, "clan_id": WEAK, "event_id": &"clan_war_aid"}
	state.clan_wars.wars.clear()
	check(EventBattles.start(state, battle, _rng()) == null, "No battle without the war")


# --- News, save ------------------------------------------------------------------------------

func test_news_and_notices() -> void:
	var state := _state()
	state.diplomacy.clans[&"west_fortress"].alliance_turns = 10
	var report := {"clan_wars": {"declared": [[STRONG, WEAK]], "truces": [], "absorbed": [
			{"winner": &"south_farmers", "loser": &"west_fortress", "allied": true, "neighbor": true, "squares": 1}]}}
	var news := ImportantNews.build(state, report)
	var titles: Array = news.map(func(entry: Dictionary) -> String: return entry.title)
	check("Gia tộc bị thôn tính" in titles, "Important news names the absorbed ally")
	state.clan_wars.start_war(STRONG, WEAK)
	var sections := Notices.build(state, report)
	var found := false
	for section in sections:
		if section.id == &"clan_wars":
			found = section.items.size() == 3
	check(found, "Notice section with absorbed / news / ongoing items")


func test_save_round_trip_and_old_saves() -> void:
	var state := _state()
	state.clan_wars.absorb(state, STRONG, WEAK, state.turn)
	state.clan_wars.start_war(STRONG, &"salt_coast").turns = 4
	state.clan_wars.truces[ClanWars.key(&"south_farmers", &"west_fortress")] = 6
	var data: Dictionary = JSON.parse_string(JSON.stringify(state.to_save()))
	var loaded := _state()
	loaded.load_save(data)
	check_eq(loaded.diplomacy.clans[STRONG].squares().size(), 2, "Squares kept")
	check_eq(loaded.diplomacy.clans[WEAK].absorbed_by, STRONG, "Absorbed kept")
	check(loaded.clan_wars.at_war(STRONG, &"salt_coast"), "War kept")
	check_eq(loaded.clan_wars.war_of(STRONG).turns, 4, "War turns kept")
	check_eq(loaded.clan_wars.truces.get(ClanWars.key(&"west_fortress", &"south_farmers"), 0), 6, "Truce kept")
	check_eq(loaded.wars.fronts[STRONG].max_strength, state.wars.max_strength_at(STRONG, state.turn), "Bigger maximum")
	data.erase("clan_wars")
	for clan_name: String in data.diplomacy.clans:
		data.diplomacy.clans[clan_name].erase("extra_squares")
		data.diplomacy.clans[clan_name].erase("absorbed_by")
	var old := _state()
	old.load_save(data)
	check(old.clan_wars.wars.is_empty(), "Older saves: no wars")
	check_eq(old.diplomacy.clans[STRONG].squares().size(), 1, "Older saves: one square each")
	check(not old.diplomacy.clans[WEAK].is_gone(), "Older saves: nobody absorbed")
