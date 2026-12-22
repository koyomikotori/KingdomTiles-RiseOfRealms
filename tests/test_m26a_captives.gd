extends "res://tests/test_suite.gd"
## M26a (GDD §52a): capturing enemy generals and the prison.

var terrains := TerrainLibrary.load_all()


func _state() -> KingdomState:
	var gen := PieceGenerator.new(PieceShapeLibrary.load_all(), terrains, 1)
	var state := KingdomState.new(BoardData.create_starting_board(12), PieceHand.new(gen), terrains,
			BuildingData.load_all(), UnitData.load_all(), 3)
	state.start()
	return state


func _record(general_name: String, fallen: bool, winner: int) -> BattleRecord:
	var ours := BattleSide.new("ta")
	var theirs := BattleSide.new("địch")
	theirs.general_name = general_name
	theirs.general_fallen = fallen
	var record := BattleRecord.new(ours, theirs)
	record.winner = winner
	return record


func _first_clan(state: KingdomState) -> StringName:
	for clan_id: StringName in state.diplomacy.clans:
		return clan_id
	return &""


func _capture_clan_general(state: KingdomState) -> Prison.Captive:
	var clan_id := _first_clan(state)
	state.clan_officers.ensure(clan_id, state.wars, state.difficulty)
	var general := state.clan_officers.staff(clan_id).general
	state.prison.capture(general, Prison.CLAN, clan_id, state.turn)
	state.clan_officers.staff(clan_id).general = null
	state.clan_officers.staff(clan_id).vacancy = ClanOfficers.VACANCY_TURNS
	return state.prison.captives.back()


func test_fates_add_up() -> void:
	var prison := Prison.new()
	prison.rng.seed = 3
	var counts := {&"captured": 0, &"dead": 0, &"escaped": 0}
	for i in 2000:
		counts[prison.roll_fate()] += 1
	check(absf(counts[&"captured"] / 2000.0 - Prison.CAPTURE_CHANCE) < 0.04, "About 25% captured")
	check(absf(counts[&"dead"] / 2000.0 - Prison.DEATH_CHANCE) < 0.04, "About 25% dead")


func test_a_won_battle_may_capture_the_clan_general() -> void:
	var state := _state()
	var clan_id := _first_clan(state)
	var captured := false
	for i in 40:
		state.clan_officers.ensure(clan_id, state.wars, state.difficulty)
		var staff := state.clan_officers.staff(clan_id)
		staff.vacancy = 0
		if staff.general == null:
			staff.general = state.generals.generate(2)
		var record := _record(staff.general.name, true, BattleRecord.ATTACKER)
		var result := state.clan_officers.after_battle(record, BattleRecord.DEFENDER, clan_id, state.prison, state.turn)
		if result.general.fate == &"captured":
			captured = true
			check(staff.general == null and staff.vacancy == ClanOfficers.VACANCY_TURNS, "The clan lost its general")
			break
	check(captured, "Captured within 40 tries")
	check_eq(state.prison.captives.size(), 1, "In the prison")


func test_a_lost_battle_never_captures() -> void:
	var state := _state()
	var clan_id := _first_clan(state)
	for i in 30:
		var staff := state.clan_officers.staff(clan_id)
		staff.general = state.generals.generate(2)
		var record := _record(staff.general.name, true, BattleRecord.DEFENDER)
		state.clan_officers.after_battle(record, BattleRecord.DEFENDER, clan_id, state.prison, state.turn)
	check(state.prison.captives.is_empty(), "Nobody captured when we lose")


func test_the_prison_holds_three() -> void:
	var state := _state()
	for i in Prison.CAPACITY:
		check(state.prison.capture(state.generals.generate(1), Prison.REBELS, &"", 1), "Room")
	check(not state.prison.capture(state.generals.generate(1), Prison.REBELS, &"", 1), "Full")
	check(state.prison.is_full(), "is_full")


func test_recruit_chance() -> void:
	var captive := Prison.Captive.new()
	captive.general = General.new()
	captive.general.stars = 2
	captive.turn = 10
	check(is_equal_approx(Prison.recruit_chance(captive, 10, 0), 0.20), "30% − 2 × 5%")
	check(is_equal_approx(Prison.recruit_chance(captive, 15, 2), 0.20 + 0.10 + 0.06), "+2%/turn, +3%/rank")
	captive.general.stars = 6
	check(is_equal_approx(Prison.recruit_chance(captive, 10, 0), Prison.RECRUIT_MIN), "At least 5%")
	check(is_equal_approx(Prison.recruit_chance(captive, 100, 5), Prison.RECRUIT_MAX), "At most 80%")


func test_one_try_a_turn_and_joining() -> void:
	var state := _state()
	var captive := _capture_clan_general(state)
	captive.turn = -100
	captive.general.stars = 1
	check_eq(state.prison.check_recruit(state, captive), Prison.Result.CANNOT_AFFORD, "Costs resources")
	state.stockpile.add({&"food": 1000, &"wood": 1000, &"stone": 1000})
	var joined := false
	for i in 30:
		if state.prison.check_recruit(state, captive) == Prison.Result.TRIED:
			state.turn += 1
		if state.prison.try_recruit(state, captive):
			joined = true
			break
		check_eq(state.prison.check_recruit(state, captive), Prison.Result.TRIED, "One try a turn")
	check(joined, "Joins at 80%")
	check(state.generals.generals.has(captive.general), "A general of ours")
	check_eq(captive.general.loyalty, Prison.JOIN_LOYALTY, "Starts unhappy")


func test_release_ransom_and_execute() -> void:
	var state := _state()
	var captive := _capture_clan_general(state)
	var clan_id := captive.from
	var before := state.diplomacy.clans[clan_id].relation
	check(state.prison.release(state, captive), "Released")
	check_eq(state.diplomacy.clans[clan_id].relation, before + Prison.RELEASE_RELATION, "+10")
	check(state.clan_officers.staff(clan_id).general == captive.general, "Back home as their general")

	captive = _capture_clan_general(state)
	captive.general.stars = 4
	var food := state.stockpile.get_amount(&"food")
	check(state.prison.take_ransom(state, captive), "Ransomed")
	check_eq(state.stockpile.get_amount(&"food"), food + 80, "20 × stars food")

	captive = _capture_clan_general(state)
	before = state.diplomacy.clans[clan_id].relation
	check(state.prison.execute(state, captive), "Executed")
	check_eq(state.diplomacy.clans[clan_id].relation, before + Prison.EXECUTE_RELATION, "−20")
	check_eq(state.morale_effects.total(MoraleEffects.ENEMY, clan_id), -Prison.EXECUTE_MORALE, "Their army is shaken")


func test_bandits_cannot_bargain() -> void:
	var state := _state()
	state.prison.capture(state.generals.generate(2), Prison.BANDITS, &"", 1)
	var captive: Prison.Captive = state.prison.captives[0]
	check_eq(state.prison.check_bargain(state, captive), Prison.Result.CANNOT, "No ransom for bandits")
	check(not state.prison.release(state, captive), "No release either")


func test_saved_and_loaded() -> void:
	var state := _state()
	var captive := _capture_clan_general(state)
	captive.tried_turn = 7
	var copy := Prison.new()
	copy.load_save(JSON.parse_string(JSON.stringify(state.prison.to_save())))
	check_eq(copy.captives.size(), 1, "One captive")
	check_eq(copy.captives[0].general.name, captive.general.name, "Same general")
	check_eq(copy.captives[0].from, captive.from, "Same clan")
	check_eq(copy.captives[0].tried_turn, 7, "Tried turn kept")


func test_a_nation_general_is_replaced_when_captured() -> void:
	var state := _state()
	var army := NationArmy.new()
	army.nation = &"some_nation"
	var captured := false
	for i in 60:
		army.general = state.generals.generate(3)
		var name := army.general.name
		var record := _record(name, true, BattleRecord.ATTACKER)
		var result := state.realm._enemy_general_after(state, army, record, BattleRecord.DEFENDER)
		if result.fate == &"captured":
			captured = true
			check(army.general != null and army.general.name != name, "A new general leads the army")
			check_eq(army.general.stars, 3, "Same stars")
			break
		state.prison.captives.clear()
	check(captured, "Captured within 60 tries")
	check_eq(state.prison.captives[0].kind, Prison.NATION, "Kept as a nation's general")


func test_the_general_cap_follows_the_castle() -> void:
	var state := _state()
	check_eq(state.generals.max_generals, 2, "Castle 1: 2 generals")
	state.castle_level = 4
	check_eq(state.generals.max_generals, 5, "Castle 4: 5")
	state.castle_level = 6
	check_eq(state.generals.max_generals, Generals.MAX_GENERALS, "Castle 6: 7")


func test_recruiting_costs_half_the_ransom() -> void:
	var state := _state()
	var captive := _capture_clan_general(state)
	captive.general.stars = 5
	var cost := Prison.recruit_cost(captive)
	check_eq(cost[&"food"], 50, "Half of 20 × 5")
	check_eq(cost[&"ore"], 10, "Half of 10 × 2 rare")
	state.stockpile.add({&"food": 50, &"wood": 50, &"stone": 50, &"ore": 10, &"hardwood": 10, &"horses": 10})
	state.prison.try_recruit(state, captive)
	check_eq(state.stockpile.get_amount(&"food"), 0, "Paid, win or lose")
