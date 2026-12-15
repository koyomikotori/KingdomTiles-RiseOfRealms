extends "res://tests/test_suite.gd"
## M19b (GDD §43): reaching a far clan through an ally's land, joining an ally's clan war, and far
## clans that turn on the kingdom's allies.

## Fixed map: the kingdom (0, 0); south_farmers (0, 1) borders it; west_fortress (1, 1) borders
## south_farmers but not the kingdom.
const ALLY := &"south_farmers"
const FAR := &"west_fortress"
const NO_TRIBUTE: Dictionary[StringName, int] = {}

var terrains := TerrainLibrary.load_all()


func _state(squads: int = 0, allied: bool = true) -> KingdomState:
	var gen := PieceGenerator.new(PieceShapeLibrary.load_all(), terrains, 1)
	var state := KingdomState.new(BoardData.create_starting_board(12), PieceHand.new(gen), terrains,
			BuildingData.load_all(), UnitData.load_all(), 3)
	state.start()
	state.turn = 12
	if allied:
		state.diplomacy.clans[ALLY].alliance_turns = 20
		state.diplomacy.change_relation(ALLY, 30, Diplomacy.MEMORY_EVENT)
	for i in squads:
		state.army.add_squad(&"swordsman", state.units[&"swordsman"].squad_size)
	return state


func _rng(seed_value: int = 1) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


## Asks with a chance forced to certain (a high relation) or to nothing.
func _open_passage(state: KingdomState) -> void:
	for i in 60:
		state.wars.fronts[FAR].passage_cooldown = 0
		if state.wars.ask_passage(_rng(i), state.stockpile, ALLY, FAR, NO_TRIBUTE) == Wars.PassageResult.OK:
			return


## A won attack on `clan` after which it has almost nobody left.
func _win_attack(state: KingdomState, clan: StringName) -> Dictionary:
	state.wars.fronts[clan].strength = 8
	var simulator := state.start_attack(clan)
	check(simulator != null, "The attack can start")
	while not simulator.finished:
		simulator.step()
	simulator.record.winner = BattleRecord.ATTACKER
	state.wars.fronts[clan].strength = mini(state.wars.fronts[clan].strength, 5)
	return state.finish_attack(clan, simulator.record)


# --- Passage ----------------------------------------------------------------------------------

func test_a_far_clan_needs_an_allys_land() -> void:
	var alone := _state(0, false)
	check_eq(alone.wars.check_declare(FAR), Wars.DeclareResult.NOT_NEIGHBOR, "No ally next to it: out of reach")
	var state := _state()
	check_eq(state.wars.check_declare(FAR), Wars.DeclareResult.NEEDS_PASSAGE, "Through the ally")
	check_eq(state.wars.passage_options(FAR), [ALLY] as Array[StringName], "The bordering ally")
	check_eq(state.wars.declare_war(FAR), Wars.DeclareResult.NEEDS_PASSAGE, "Never without asking")
	check(not state.wars.at_war_with(FAR), "No war yet")
	check(state.wars.passage_options(&"steppe_tribes").is_empty(), "Not against the ally's friend")


func test_passage_chance_grows_with_tribute_relation_and_envoy() -> void:
	var state := _state()
	var plain := state.wars.passage_chance(ALLY, NO_TRIBUTE)
	var tribute: Dictionary[StringName, int] = {&"wood": 20}
	check(state.wars.passage_chance(ALLY, tribute) > plain, "Tribute helps")
	state.diplomacy.envoy = 5
	check(state.wars.passage_chance(ALLY, NO_TRIBUTE) > plain, "The envoy helps")
	state.diplomacy.envoy = 0
	state.diplomacy.change_relation(ALLY, -20, Diplomacy.MEMORY_EVENT)
	check(state.wars.passage_chance(ALLY, NO_TRIBUTE) < plain, "A colder ally hesitates")


func test_refused_passage_costs_nothing_but_time() -> void:
	var state := _state()
	state.stockpile.add({&"wood": 50})
	state.diplomacy.change_relation(ALLY, -200, Diplomacy.MEMORY_EVENT)
	var tribute: Dictionary[StringName, int] = {&"wood": 1}
	var relation := state.diplomacy.clans[ALLY].relation
	check_eq(state.wars.ask_passage(_rng(), state.stockpile, ALLY, FAR, tribute), Wars.PassageResult.DECLINED, "Refused")
	check_eq(state.stockpile.get_amount(&"wood"), 50, "Tribute kept")
	check_eq(state.diplomacy.clans[ALLY].relation, relation, "Relation unchanged")
	check(not state.wars.at_war_with(FAR), "No war")
	check_eq(state.wars.check_passage(state.stockpile, ALLY, FAR, tribute), Wars.PassageResult.COOLDOWN, "Must wait")
	for i in Wars.PASSAGE_RETRY_TURNS:
		state.wars.end_turn(_rng(), 12)
	check_eq(state.wars.check_passage(state.stockpile, ALLY, FAR, tribute), Wars.PassageResult.OK, "May ask again")
	var dear: Dictionary[StringName, int] = {&"wood": 51}
	check_eq(state.wars.check_passage(state.stockpile, ALLY, FAR, dear), Wars.PassageResult.CANNOT_AFFORD, "Too much")


func test_passage_opens_the_war_and_lasts_with_the_alliance() -> void:
	var state := _state(4)
	state.stockpile.add({&"wood": 200})
	var tribute: Dictionary[StringName, int] = {&"wood": 190}
	var relation := state.diplomacy.clans[ALLY].relation
	var result := Wars.PassageResult.DECLINED
	for i in 20:
		state.wars.fronts[FAR].passage_cooldown = 0
		result = state.wars.ask_passage(_rng(i), state.stockpile, ALLY, FAR, tribute)
		if result == Wars.PassageResult.OK:
			break
	check_eq(result, Wars.PassageResult.OK, "Accepted")
	check_eq(state.stockpile.get_amount(&"wood"), 10, "Tribute paid once")
	check(state.wars.at_war_with(FAR), "War declared")
	check_eq(state.wars.passage_ally(FAR), ALLY, "Through the ally")
	check_eq(state.diplomacy.clans[ALLY].relation, relation, "The ally agreed: no penalty")
	check_eq(state.wars.check_attack(FAR, true), Wars.AttackResult.OK, "The army can attack")
	state.wars.fronts[FAR].turns_since_invasion = 50
	for i in 60:
		check(state.wars.pick_invader(_rng(i)) != FAR, "A far clan never invades")
	state.alliances.cancel_alliance(ALLY)
	check_eq(state.wars.check_attack(FAR, true), Wars.AttackResult.NO_PATH, "No alliance, no way")
	state.wars.end_turn(_rng(), 12)
	check_eq(state.wars.lost_paths, [FAR] as Array[StringName], "Reported once")
	check(state.wars.at_war_with(FAR), "The war goes on")
	state.wars.end_turn(_rng(), 13)
	check(state.wars.lost_paths.is_empty(), "Not reported again")
	state.diplomacy.clans[ALLY].alliance_turns = 20
	check_eq(state.wars.check_attack(FAR, true), Wars.AttackResult.NO_PATH, "A new alliance must be asked again")
	_open_passage(state)
	check_eq(state.wars.check_attack(FAR, true), Wars.AttackResult.OK, "Asked again during the war")


func test_passage_war_annexes_for_the_kingdom() -> void:
	var state := _state(6)
	_open_passage(state)
	var result := _win_attack(state, FAR)
	check(result.annexed, "Annexed")
	check(not result.has("absorbed_by"), "Not the ally's")
	check(state.diplomacy.clans[FAR].annexed, "The kingdom's land")
	check_eq(state.wars.fronts[FAR].passage_ally, &"", "The passage is over")


func test_far_clans_do_not_declare_war_on_the_kingdom() -> void:
	var state := _state()
	state.diplomacy.change_relation(FAR, -200, Diplomacy.MEMORY_EVENT)
	state.clan_wars.start_war(FAR, ALLY)
	check_eq(state.wars.check_declare(FAR), Wars.DeclareResult.OK, "We may join")
	check(not state.wars.clan_declares_war(FAR), "It cannot come for us")
	for i in 60:
		check(state.wars.end_turn(_rng(i), 12).is_empty() or not state.wars.at_war_with(FAR), "Never on its own")


# --- Joining an ally's war --------------------------------------------------------------------

func test_joining_an_allys_war() -> void:
	var state := _state(6)
	state.clan_wars.start_war(FAR, ALLY)
	check(state.wars.passage_options(FAR).is_empty(), "An ally fighting it is joined, not asked")
	var relation := state.diplomacy.clans[ALLY].relation
	check_eq(state.wars.declare_war(FAR), Wars.DeclareResult.OK, "No border, no passage needed")
	check_eq(state.wars.joined_ally(FAR), ALLY, "At the ally's side")
	check_eq(state.diplomacy.clans[ALLY].relation, relation + ClanWars.COMMON_ENEMY_RELATION, "Ally +10")
	state.wars.fronts[ALLY].strength = 100
	check_eq(state.alliances.help_size(ALLY, FAR), 45, "45% of its soldiers against the common enemy")
	check_eq(state.alliances.help_size(ALLY), 30, "30% elsewhere")
	var side := state.create_kingdom_side(FAR, false)
	var lent := 0
	for unit in side.units:
		if unit.ally != null and unit.ally.clan_id == ALLY:
			lent += unit.start_soldiers
	check_eq(lent, 45, "They take part in the battle")


func test_the_beaten_enemy_goes_to_the_ally() -> void:
	var state := _state(6)
	state.clan_wars.start_war(FAR, ALLY)
	state.wars.declare_war(FAR)
	var rows := state.board.height
	var result := _win_attack(state, FAR)
	check(result.won and not result.annexed, "Won, not annexed")
	check_eq(result.get("absorbed_by", &""), ALLY, "The ally takes it")
	check_eq(state.diplomacy.clans[FAR].absorbed_by, ALLY, "Absorbed")
	check_eq(state.diplomacy.clans[ALLY].squares().size(), 2, "The ally's two squares")
	check(result.loot.size() > 0, "The kingdom keeps the loot")
	check_eq(state.board.height, rows, "Our land does not grow")
	check(not state.wars.at_war_with(FAR) and state.clan_wars.wars.is_empty(), "Every war with it is over")


func test_a_bordering_enemy_can_be_fought_alone_or_together() -> void:
	for join in [false, true]:
		var state := _state()
		state.clan_wars.start_war(&"north_wolves", ALLY)
		check_eq(state.wars.declare_war(&"north_wolves", join), Wars.DeclareResult.OK, "Declared")
		check_eq(state.wars.joined_ally(&"north_wolves"), ALLY if join else &"", "Joined only when chosen")


func test_the_allys_truce_ends_our_war_too() -> void:
	var state := _state()
	var war := state.clan_wars.start_war(FAR, ALLY)
	state.wars.declare_war(FAR)
	war.turns = ClanWars.TRUCE_AFTER
	var ended: Array = []
	for i in 300:
		state.wars.fronts[FAR].strength = state.wars.fronts[FAR].max_strength
		state.wars.fronts[ALLY].strength = state.wars.fronts[ALLY].max_strength
		ended = state.clan_wars.end_turn(state, 5).joint_ended
		if not ended.is_empty():
			break
	check_eq(ended, [FAR], "Reported")
	check(not state.wars.at_war_with(FAR), "Our war is over")
	check_eq(state.wars.fronts[FAR].truce_turns, Wars.TRUCE_TURNS, "Truce")
	check_eq(state.wars.fronts[FAR].joined_ally, &"", "Nothing left of it")


# --- Feuds ------------------------------------------------------------------------------------

func _hated(state: KingdomState, amount: int = -200) -> void:
	state.diplomacy.change_relation(FAR, amount, Diplomacy.MEMORY_EVENT)


func test_a_far_hater_turns_on_the_ally() -> void:
	var state := _state()
	check_eq(state.clan_wars.feud_drop(state, FAR, ALLY), 0, "A neutral-ish clan has no grudge" if
			state.diplomacy.get_tier(FAR) >= Diplomacy.Tier.NEUTRAL else "")
	_hated(state)
	check_eq(state.clan_wars.feud_drop(state, FAR, ALLY), ClanWars.FEUD_HOSTILE_DROP, "Hostile: fast")
	check_eq(state.clan_wars.feud_drop(state, &"steppe_tribes", ALLY), 0, "Never against a friend")
	state.diplomacy.change_relation(&"north_wolves", -200, Diplomacy.MEMORY_EVENT)
	check_eq(state.clan_wars.feud_drop(state, &"north_wolves", ALLY), 0, "A bordering clan comes for us instead")
	state.wars.fronts[FAR].strength = 70
	state.wars.fronts[ALLY].strength = 40
	var report := {}
	for i in 6:
		check(state.clan_wars.pending_call.is_empty(), "Not yet (turn %d)" % i)
		state.diplomacy.clans[FAR].memories[Diplomacy.MEMORY_EVENT] = -100
		report = state.clan_wars.end_turn(state, 12 + i)
		if i == 2:
			check_eq(state.clan_wars.visible_feuds().size(), 1, "Shown from −20")
	check_eq(report.feud_wars, [[FAR, ALLY]], "War on the ally after 6 turns")
	check_eq(state.clan_wars.pending_call, {"ally": ALLY, "enemy": FAR}, "It calls for us")
	check(state.clan_wars.call_holds(state), "The call stands")


func test_feud_fades_without_a_reason() -> void:
	var state := _state()
	state.clan_wars.feuds[ClanWars.feud_key(FAR, ALLY)] = -8
	state.diplomacy.clans[ALLY].alliance_turns = 0
	state.clan_wars.end_turn(state, 1)
	check_eq(state.clan_wars.feud(FAR, ALLY), -3, "+5 a turn once the alliance is over")
	state.clan_wars.end_turn(state, 2)
	check(state.clan_wars.feuds.is_empty(), "Gone")


func _called(state: KingdomState) -> void:
	state.clan_wars.start_war(FAR, ALLY).feud = true
	state.clan_wars.pending_call = {"ally": ALLY, "enemy": FAR}


func test_answering_the_call() -> void:
	var state := _state()
	_called(state)
	state.clan_wars.answer_call(state, true)
	check(state.wars.at_war_with(FAR), "We join the war")
	check_eq(state.wars.joined_ally(FAR), ALLY, "At the ally's side")
	check(state.clan_wars.pending_call.is_empty(), "Answered")
	var refused := _state()
	_called(refused)
	var relation := refused.diplomacy.clans[ALLY].relation
	refused.clan_wars.answer_call(refused, false)
	check(not refused.diplomacy.clans[ALLY].is_allied(), "The alliance is over")
	check_eq(refused.diplomacy.clans[ALLY].relation, relation - Diplomacy.ALLIANCE_BASE_BONUS
			+ ClanWars.CALL_REFUSED_RELATION, "−20 more")
	check(not refused.wars.at_war_with(FAR), "No war for us")


func test_a_stale_call_is_dropped() -> void:
	var state := _state()
	_called(state)
	state.diplomacy.clans[ALLY].alliance_turns = 0
	check(not state.clan_wars.call_holds(state), "No longer an ally")
	state.clan_wars.answer_call(state, true)
	check(not state.wars.at_war_with(FAR), "Nothing happens")


func test_one_feud_war_at_a_time() -> void:
	var state := _state()
	state.clan_wars.start_war(&"iron_hills", &"bamboo_village").feud = true
	_hated(state)
	state.clan_wars.feuds[ClanWars.feud_key(FAR, ALLY)] = -90
	check(state.clan_wars.end_turn(state, 12).feud_wars.is_empty(), "One is enough")


func test_saved_and_loaded() -> void:
	var state := _state()
	_called(state)
	state.clan_wars.feuds[ClanWars.feud_key(FAR, ALLY)] = -35
	state.wars.declare_war(FAR)
	state.wars.fronts[&"iron_hills"].passage_ally = ALLY
	state.wars.fronts[&"iron_hills"].passage_cooldown = 2
	var parsed: Dictionary = JSON.parse_string(JSON.stringify(state.to_save()))
	var loaded := _state(0, false)
	loaded.load_save(parsed)
	check_eq(loaded.wars.joined_ally(FAR), ALLY, "Joined war")
	check_eq(loaded.wars.fronts[&"iron_hills"].passage_ally, ALLY, "Passage")
	check_eq(loaded.wars.fronts[&"iron_hills"].passage_cooldown, 2, "Cooldown")
	check_eq(loaded.clan_wars.feud(FAR, ALLY), -35, "Feud")
	check(loaded.clan_wars.wars[0].feud, "Feud war")
	check_eq(loaded.clan_wars.pending_call, {"ally": ALLY, "enemy": FAR}, "The call waits")
	# A save from before M19b.
	for entry: Dictionary in parsed.wars.values():
		for field in ["joined_ally", "passage_ally", "passage_cooldown"]:
			entry.erase(field)
	parsed.clan_wars = {"wars": [], "truces": {}}
	loaded.load_save(parsed)
	check_eq(loaded.wars.joined_ally(FAR), &"", "Older saves: none")
	check(loaded.clan_wars.feuds.is_empty() and loaded.clan_wars.pending_call.is_empty(), "No feuds")
