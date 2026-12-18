extends "res://tests/test_suite.gd"
## M20e (GDD §46.3): a passive per general, the skill tree, stars only raising caps.


func _unit(id: StringName, row: UnitData.Row, morale := 50) -> UnitData:
	var unit := UnitData.new()
	unit.unit_id = id
	unit.display_name = String(id)
	unit.row = row
	unit.attack_kind = UnitData.AttackKind.MELEE
	unit.melee_attack = 5
	unit.melee_defense = 5
	unit.morale = morale
	unit.reload_time = 5.0
	return unit


func _army() -> BattleSide:
	var side := BattleSide.new("test")
	side.add_unit(_unit(&"front", UnitData.Row.FRONT), 100)
	side.add_unit(_unit(&"back", UnitData.Row.BACK), 50)
	return side


func _general(passive: StringName, points := 0) -> General:
	var generals := Generals.new()
	generals.rng.seed = 7
	var general := generals.generate(3)
	general.passive = passive
	general.points = points
	return general


## `general` leads a fresh army as one of the kingdom's own (no auto build).
func _led(general: General, defending := false) -> BattleSide:
	var generals := Generals.new()
	generals.generals.append(general)
	var side := _army()
	generals.lead_officer(side, general, defending)
	return side


func _guard(side: BattleSide) -> BattleSide.Unit:
	for unit in side.units:
		if unit.is_general_guard:
			return unit
	return null


func test_every_general_gets_a_passive_and_every_passive_is_described() -> void:
	var generals := Generals.new()
	generals.rng.seed = 3
	for i in 30:
		check(generals.generate(1 + i % 6).passive in GeneralPassive.IDS, "a passive")
	check_eq(GeneralPassive.IDS.size(), 18, "18 passives")
	for id in GeneralPassive.IDS:
		check(GeneralPassive.passive_name(id) != "", "%s named" % id)
		check(GeneralPassive.VALUES.has(id), "%s has values" % id)
		for rank in range(1, 4):
			check(not GeneralPassive.describe(id, rank).is_empty(), "%s rank %d described" % [id, rank])


func test_stars_only_raise_caps() -> void:
	var generals := Generals.new()
	generals.rng.seed = 11
	for stars in range(1, 7):
		var rank := generals.ranks[stars]
		check_eq(rank.total_min, 5 + stars, "%d★ lowest total" % stars)
		check_eq(rank.total_max, 6 + stars, "%d★ highest total" % stars)
	check_eq(generals.ranks[1].guards, 6, "1★ guards")
	check_eq(generals.ranks[6].guards, 10, "6★ guards")


func test_roots_raise_the_stats_and_gate_the_branches() -> void:
	var general := _general(GeneralPassive.RENOWNED, 30)
	general.might = 4
	general.command = 4
	check_eq(GeneralTree.rank(general, GeneralTree.SKILL), 1, "the skill starts at rank 1")
	check_eq(GeneralTree.rank(general, GeneralTree.PASSIVE), 1, "the passive starts at rank 1")
	check_eq(GeneralTree.check_raise(general, GeneralTree.SKILL), GeneralTree.Result.LOW_STAT, "needs Võ lực 5")
	check_eq(GeneralTree.raise(general, GeneralTree.MIGHT), GeneralTree.Result.OK, "a point in the root")
	check_eq(general.might, 5, "the stat itself")
	check_eq(GeneralTree.raise(general, GeneralTree.SKILL), GeneralTree.Result.OK, "skill rank 2")
	check_eq(GeneralTree.check_raise(general, GeneralTree.VALOR), GeneralTree.Result.LOW_STAT, "Dũng tướng needs Võ lực 7")
	general.might = 7
	check_eq(GeneralTree.check_raise(general, GeneralTree.GUARD_ELITE), GeneralTree.Result.OK, "the other might node")
	check_eq(GeneralTree.raise(general, GeneralTree.VALOR), GeneralTree.Result.OK, "one branch: under the skill")
	check_eq(GeneralTree.check_raise(general, GeneralTree.STEADY), GeneralTree.Result.LOCKED, "Trấn quân needs Kỷ luật")
	check_eq(GeneralTree.check_raise(general, GeneralTree.PASSIVE), GeneralTree.Result.LOCKED, "the passive needs both sides")
	general.command = 7
	GeneralTree.raise(general, GeneralTree.DISCIPLINE)
	check_eq(GeneralTree.raise(general, GeneralTree.PASSIVE), GeneralTree.Result.OK, "both sides: passive rank 2")
	check_eq(GeneralTree.check_raise(general, GeneralTree.UNRIVALED), GeneralTree.Result.LOCKED, "Vô song needs the skill at rank 3")
	GeneralTree.raise(general, GeneralTree.SKILL)
	check_eq(GeneralTree.check_raise(general, GeneralTree.UNRIVALED), GeneralTree.Result.LOW_STAT, "and Võ lực 9")
	general.might = 9
	check_eq(GeneralTree.raise(general, GeneralTree.UNRIVALED), GeneralTree.Result.OK, "Vô song")
	general.command = 9
	GeneralTree.raise(general, GeneralTree.DISCIPLINE)
	GeneralTree.raise(general, GeneralTree.STEADY)
	check_eq(GeneralTree.raise(general, GeneralTree.LEGION), GeneralTree.Result.ULTIMATE_TAKEN, "only one ultimate")
	general.might = general.stat_cap(Generals.STAT_MAX)
	check_eq(GeneralTree.raise(general, GeneralTree.MIGHT), GeneralTree.Result.MAXED, "the root stops at the cap")
	general.points = 0
	check_eq(GeneralTree.check_raise(general, GeneralTree.SWIFT), GeneralTree.Result.LOCKED, "Thần tốc needs Điều binh")
	check_eq(GeneralTree.check_raise(general, GeneralTree.MANEUVER), GeneralTree.Result.NO_POINTS, "no points left")
	check(not GeneralTree.requirement_lines(general, GeneralTree.VETERAN).is_empty(), "requirements listed")

func test_tay_tuy_costs_a_scroll_and_refunds_the_tree() -> void:
	var terrains := TerrainLibrary.load_all()
	var gen := PieceGenerator.new(PieceShapeLibrary.load_all(), terrains, 1)
	var state := KingdomState.new(BoardData.create_starting_board(12), PieceHand.new(gen), terrains,
			BuildingData.load_all(), UnitData.load_all(), 3)
	state.start()
	var general := _general(GeneralPassive.RENOWNED, 3)
	general.might = 5
	state.generals.add(general)
	check_eq(state.check_tree_reset(general), KingdomState.ResetResult.EMPTY, "nothing to reset")
	check_eq(state.raise_tree(general, GeneralTree.MIGHT), GeneralTree.Result.OK, "a stat")
	check_eq(state.raise_tree(general, GeneralTree.SKILL), GeneralTree.Result.OK, "a node")
	check_eq(state.reset_tree(general), KingdomState.ResetResult.NO_SCROLLS, "needs a Bí kíp")
	state.scrolls = 1
	check_eq(state.reset_tree(general), KingdomState.ResetResult.OK, "reset")
	check_eq(general.points, 2, "the node's point back")
	check_eq(general.might, 6, "the stat stays")
	check_eq(state.scrolls, 0, "scroll spent")
	check(general.tree.is_empty(), "tree empty")


func test_tree_nodes_change_the_battle_side() -> void:
	var general := _general(GeneralPassive.RENOWNED, 20)
	general.might = 9
	general.command = 9
	var plain := _led(general)
	for node in [GeneralTree.SKILL, GeneralTree.GUARD_ELITE, GeneralTree.GUARD_ELITE, GeneralTree.DISCIPLINE,
			GeneralTree.DISCIPLINE, GeneralTree.MANEUVER, GeneralTree.VALOR, GeneralTree.STEADY, GeneralTree.SWIFT,
			GeneralTree.SKILL, GeneralTree.UNRIVALED]:
		check_eq(GeneralTree.raise(general, node), GeneralTree.Result.OK, "raised %s" % node)
	var side := _led(general)
	check_eq(_guard(side).start_soldiers, _guard(plain).start_soldiers + 4, "Cận vệ tinh nhuệ: +4 guards")
	check(is_equal_approx(side.units[0].morale, plain.units[0].morale + 1.0), "Kỷ luật: +1 morale")
	check(is_equal_approx(_guard(side).attack_mult, _guard(plain).attack_mult + GeneralTree.VALOR_ATTACK), "Dũng tướng")
	check_eq(side.swap_cooldown_cut, 3.0, "Điều binh")
	check_eq(side.fall_loss_mult, GeneralTree.STEADY_LOSS, "Trấn quân")
	check_eq(side.flank_time_cut, GeneralTree.SWIFT_CUT, "Thần tốc")
	check_eq(side.skill_uses, 2, "Vô song: two uses")
	check_eq(side.skill_power, GeneralSkill.power(side.skill, 3), "the skill at rank 3")

func test_unrivaled_uses_the_skill_twice_with_a_gap() -> void:
	var general := _general(GeneralPassive.RENOWNED)
	general.tree = {GeneralTree.GUARD_ELITE: 2, GeneralTree.DISCIPLINE: 2, GeneralTree.MANEUVER: 2,
			GeneralTree.VALOR: 1, GeneralTree.STEADY: 1, GeneralTree.UNRIVALED: 1}
	var ours := _led(general)
	var simulator := BattleSimulator.new(ours, _army(), 1)
	simulator.player_side = BattleRecord.ATTACKER
	simulator.step()
	check(simulator.use_skill(BattleRecord.ATTACKER), "first use")
	check(not ours.skill_used, "one use left")
	check(not simulator.use_skill(BattleRecord.ATTACKER), "not right away")
	while simulator.time < BattleSimulator.SKILL_GAP + 0.5:
		simulator.step()
	if not simulator.finished:
		check(simulator.use_skill(BattleRecord.ATTACKER), "second use after the gap")
		check(ours.skill_used, "used up")


func test_legion_and_veteran() -> void:
	var general := _general(GeneralPassive.MOUNTAIN_BORN)
	var plain := _led(general)
	general.tree = {GeneralTree.LEGION: 1}
	var legion := _led(general)
	check(is_equal_approx(legion.units[0].defense_mult, plain.units[0].defense_mult + GeneralTree.LEGION_BONUS), "Thống lĩnh: defense")
	check(is_equal_approx(legion.units[0].attack_mult, plain.units[0].attack_mult + GeneralTree.LEGION_BONUS), "Thống lĩnh: attack")
	general.tree = {GeneralTree.VETERAN: 1}
	var veteran := _led(general)
	check(is_equal_approx(veteran.units[0].defense_mult - plain.units[0].defense_mult, 0.1), "Bách chiến doubles Sinh ra trên núi")


func test_passives_reach_the_battle() -> void:
	check(is_equal_approx(_led(_general(GeneralPassive.FARMER_GENERAL)).units[0].morale
			- _led(_general(GeneralPassive.RENOWNED)).units[0].morale, 1.0), "Tướng đồn điền: +1 morale")
	check(_led(_general(GeneralPassive.CASTLE_KEEPER), true).units[0].defense_mult
			> _led(_general(GeneralPassive.CASTLE_KEEPER), false).units[0].defense_mult, "Giữ thành when defending")
	var base_guard := _guard(_led(_general(GeneralPassive.RENOWNED)))
	check_eq(_guard(_led(_general(GeneralPassive.PROTECTOR))).start_soldiers, base_guard.start_soldiers + 2, "Hộ chủ")
	check(_guard(_led(_general(GeneralPassive.UNSTOPPABLE))).charge_mult > base_guard.charge_mult, "Không thể cản phá")
	check(_guard(_led(_general(GeneralPassive.UNYIELDING))).unbreakable, "Bất khuất")
	check_eq(_led(_general(GeneralPassive.AWE)).enemy_morale_drop, 1.0, "Uy chấn")
	check_eq(_led(_general(GeneralPassive.BREAKER)).flank_charge_bonus, 0.25, "Phá trận")
	check_eq(_led(_general(GeneralPassive.SECOND_WIND)).rest_mult, 1.5, "Hồi khí")
	var swift := _led(_general(GeneralPassive.SWIFT_FEET))
	check_eq(swift.swap_cooldown_cut, 3.0, "Thần hành cooldown")
	check_eq(swift.swap_time, 1.5, "Thần hành swap time")
	check_eq(_led(_general(GeneralPassive.INSPIRING)).skill_morale, 0.5, "Khích tướng")
	var duelist := _general(GeneralPassive.DUELIST)
	var other := _general(GeneralPassive.RENOWNED)
	check(Generals.duel_side(duelist, "a", Color.WHITE).units[0].attack_mult
			> Generals.duel_side(other, "b", Color.WHITE).units[0].attack_mult, "Chiến thần tay đôi in duels")


func test_awe_shakes_the_enemy_on_the_first_tick() -> void:
	var ours := _led(_general(GeneralPassive.AWE))
	var foes := _army()
	foes.units[1].data.steadfast = true
	var simulator := BattleSimulator.new(ours, foes, 1)
	simulator.step()
	check_eq(foes.units[0].morale, 49.0, "−1 morale")
	check_eq(foes.units[1].morale, 50.0, "Tĩnh tâm keeps it")


func test_unyielding_guard_never_breaks() -> void:
	var ours := _led(_general(GeneralPassive.UNYIELDING))
	var simulator := BattleSimulator.new(ours, _army(), 1)
	simulator.step()
	var guard := _guard(ours)
	guard.morale = -5.0
	simulator.step()
	check(not guard.broken, "still standing")


func test_lucky_and_renowned() -> void:
	var lucky := _general(GeneralPassive.LUCKY)
	var plain := _general(GeneralPassive.RENOWNED)
	check(Generals.death_chance(lucky) < Generals.death_chance(plain), "Phúc tướng dies less")
	check_eq(Generals.wound_turns(lucky), Generals.WOUND_TURNS - 1, "Phúc tướng heals sooner")
	var renowned := _general(GeneralPassive.RENOWNED)
	var other := _general(GeneralPassive.LUCKY)
	renowned.gain_xp(50)
	other.gain_xp(50)
	check_eq(renowned.xp, 60, "Danh tướng: +20% XP")
	check_eq(other.xp, 50, "others: as is")


func test_enemy_generals_build_their_tree_once() -> void:
	var generals := Generals.new()
	for stars in range(1, 7):
		var enemy := generals.generate(stars)
		var before := enemy.might + enemy.command
		generals.lead_officer(_army(), enemy)
		check_eq(enemy.might + enemy.command - before + GeneralTree.spent(enemy), GeneralTree.enemy_points(stars),
				"%d★: stars + 1 points into stats and nodes" % stars)
		check_eq(enemy.points, 0, "their own points untouched")
		var stats := enemy.might + enemy.command
		generals.lead_officer(_army(), enemy)
		check_eq(enemy.might + enemy.command, stats, "%d★: built once" % stars)
	var big := generals.generate(6)
	generals.lead_officer(_army(), big)
	check(GeneralTree.spent(big) > 0, "a 6★ reaches some nodes")
	var tree := big.tree.duplicate()
	var might := big.might
	generals.lead_officer(_army(), big)
	check(big.tree == tree and big.might == might, "kept afterwards")
	var ours := generals.generate(4)
	generals.add(ours)
	generals.lead_officer(_army(), ours)
	check(ours.tree.is_empty(), "the kingdom's generals build their own")

func test_save_keeps_the_passive_and_tree_and_old_traits_become_passives() -> void:
	var general := _general(GeneralPassive.BREAKER)
	general.tree = {GeneralTree.PASSIVE: 1, GeneralTree.SKILL: 1}
	var loaded := General.from_save(JSON.parse_string(JSON.stringify(general.to_save())))
	check_eq(loaded.passive, GeneralPassive.BREAKER, "passive kept")
	check_eq(GeneralTree.rank(loaded, GeneralTree.PASSIVE), 2, "tree kept")
	var old := general.to_save()
	old.erase("passive")
	old.erase("tree")
	old["trait_id"] = "castle_keeper"
	check_eq(General.from_save(old).passive, GeneralPassive.CASTLE_KEEPER, "Giữ thành trait → passive")
	old["trait_id"] = ""
	check_eq(General.from_save(old).passive, GeneralPassive.from_name(general.name), "no trait: picked from the name")
