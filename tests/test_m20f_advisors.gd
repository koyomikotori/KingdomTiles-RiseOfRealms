extends "res://tests/test_suite.gd"
## M20f (GDD §46.4): advisor passives, the advisor tree and stratagems by trigger.

var terrains := TerrainLibrary.load_all()


func _state() -> KingdomState:
	var gen := PieceGenerator.new(PieceShapeLibrary.load_all(), terrains, 1)
	var state := KingdomState.new(BoardData.create_starting_board(12), PieceHand.new(gen), terrains,
			BuildingData.load_all(), UnitData.load_all(), 3)
	state.start()
	return state


func _advisor(stars := 3, admin := 3, diplomacy := 3, strategy := 3) -> Advisor:
	var advisors := Advisors.new()
	advisors.rng.seed = 5
	var advisor := advisors.generate(stars)
	advisor.admin = admin
	advisor.diplomacy = diplomacy
	advisor.strategy = strategy
	advisor.passive = AdvisorPassive.SCHOLAR
	return advisor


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


func _army(name := "test") -> BattleSide:
	var side := BattleSide.new(name)
	side.add_unit(_unit(&"front", UnitData.Row.FRONT), 100)
	side.add_unit(_unit(&"back", UnitData.Row.BACK), 60)
	return side


func _stratagem(id: StringName, trigger: StratagemData.Trigger, target := StratagemData.Target.OWN_ALL,
		situation: StringName = &"") -> StratagemData:
	var stratagem := StratagemData.new()
	stratagem.stratagem_id = id
	stratagem.display_name = String(id)
	stratagem.trigger = trigger
	stratagem.target = target
	stratagem.situation = situation
	stratagem.morale_base = 1.0
	return stratagem


func _used(simulator: BattleSimulator, id: StringName) -> int:
	var count := 0
	for event in simulator.record.events:
		if event.type == &"stratagem" and event.stratagem == id:
			count += 1
	return count


func _run_until(simulator: BattleSimulator, seconds: float) -> void:
	while not simulator.finished and simulator.time < seconds - 0.0001:
		simulator.step()


# --- Data and recruiting -----------------------------------------------------------------------

func test_twelve_stratagems_each_with_a_trigger() -> void:
	var all := StratagemData.load_all()
	check_eq(all.size(), 12, "12 stratagems")
	var by_trigger := {}
	for id in all:
		var stratagem: StratagemData = all[id]
		by_trigger[stratagem.trigger] = by_trigger.get(stratagem.trigger, 0) + 1
		if stratagem.trigger == StratagemData.Trigger.SITUATION:
			check(StratagemData.SITUATION_NAMES.has(stratagem.situation), "%s has a known situation" % id)
		check(not stratagem.trigger_text().is_empty(), "%s trigger described" % id)
	check_eq(by_trigger.get(StratagemData.Trigger.OPENING, 0), 3, "3 opening")
	check_eq(by_trigger.get(StratagemData.Trigger.PERIODIC, 0), 4, "4 periodic")
	check_eq(by_trigger.get(StratagemData.Trigger.SITUATION, 0), 5, "5 situational")


func test_new_advisors_get_a_passive_one_stratagem_and_narrower_totals() -> void:
	var advisors := Advisors.new()
	advisors.rng.seed = 11
	var ranks := Generals.new().ranks
	for i in 60:
		var stars := 1 + i % 6
		var advisor := advisors.generate(stars)
		check(advisor.passive in AdvisorPassive.IDS, "a passive")
		check_eq(advisor.stratagems.size(), 1, "one stratagem")
		check_eq(advisor.stratagems[0], advisor.innate, "the innate one")
		if advisor.passive == AdvisorPassive.FIRE_MASTER:
			check_eq(advisor.innate, &"fire_attack", "Hỏa công sư knows Hỏa công")
		var total := advisor.admin + advisor.diplomacy + advisor.strategy
		check(total >= roundi(ranks[stars].total_min * Advisors.STAT_TOTAL_FACTOR) - 1
				and total <= roundi(ranks[stars].total_max * Advisors.STAT_TOTAL_FACTOR), "%d★ total %d" % [stars, total])
	for id in AdvisorPassive.IDS:
		check(AdvisorPassive.passive_name(id) != "", "%s named" % id)
		for rank in range(1, 4):
			check(not AdvisorPassive.describe(id, rank).is_empty(), "%s rank %d described" % [id, rank])


func test_post_effects_are_halved() -> void:
	check_eq(Advisors.ADMIN_YIELD, 0.0075, "admin yield halved")
	check_eq(Advisors.MILITARY_MORALE, 0.125, "morale halved")
	check_eq(Diplomacy.ENVOY_CHANCE, 0.01125, "envoy chance halved")


# --- The tree ---------------------------------------------------------------------------------

func test_roots_raise_stats_and_nodes_need_the_stat() -> void:
	var rng := RandomNumberGenerator.new()
	var advisor := _advisor(3, 4, 3, 4)
	advisor.points = 10
	check_eq(AdvisorTree.check_raise(advisor, AdvisorTree.RECLAIM), AdvisorTree.Result.LOW_STAT, "Nội chính 4 < 5")
	check_eq(AdvisorTree.raise(advisor, AdvisorTree.ADMIN, rng), AdvisorTree.Result.OK, "root raised")
	check_eq(advisor.admin, 5, "stat +1")
	check_eq(AdvisorTree.raise(advisor, AdvisorTree.RECLAIM, rng), AdvisorTree.Result.OK, "now open")
	check_eq(AdvisorTree.check_raise(advisor, AdvisorTree.FOREMAN), AdvisorTree.Result.LOW_STAT, "tier 2 needs 7")
	check_eq(AdvisorTree.check_raise(advisor, AdvisorTree.CHANCELLOR), AdvisorTree.Result.LOCKED, "needs Đốc công")
	check_eq(advisor.points, 8, "two points spent")


func test_learning_adds_a_new_stratagem_and_tay_tuy_forgets_it() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2
	var advisor := _advisor(4, 3, 3, 5)
	advisor.points = 5
	var innate := advisor.innate
	for i in 3:
		check_eq(AdvisorTree.raise(advisor, AdvisorTree.LEARN, rng), AdvisorTree.Result.OK, "learned %d" % i)
	check_eq(advisor.stratagems.size(), 4, "innate + 3")
	var unique := {}
	for id in advisor.stratagems:
		unique[id] = true
	check_eq(unique.size(), 4, "no stratagem twice")
	check_eq(AdvisorTree.check_raise(advisor, AdvisorTree.LEARN), AdvisorTree.Result.MAXED, "3 ranks")
	check_eq(AdvisorTree.reset(advisor), 3, "3 points back")
	check_eq(advisor.stratagems, [innate] as Array[StringName], "only the innate one")
	check_eq(advisor.strategy, 5, "stats stay")


func test_passive_ranks_need_two_branches_and_one_ultimate() -> void:
	var rng := RandomNumberGenerator.new()
	var advisor := _advisor(6, 9, 9, 9)
	advisor.points = 20
	AdvisorTree.raise(advisor, AdvisorTree.RECLAIM, rng)
	check_eq(AdvisorTree.check_raise(advisor, AdvisorTree.PASSIVE), AdvisorTree.Result.LOCKED, "one branch is not enough")
	AdvisorTree.raise(advisor, AdvisorTree.ORATOR, rng)
	check_eq(AdvisorTree.raise(advisor, AdvisorTree.PASSIVE, rng), AdvisorTree.Result.OK, "two branches")
	check_eq(advisor.passive_rank(), 2, "rank 2")
	AdvisorTree.raise(advisor, AdvisorTree.FOREMAN, rng)
	AdvisorTree.raise(advisor, AdvisorTree.PRESTIGE, rng)
	check_eq(AdvisorTree.raise(advisor, AdvisorTree.CHANCELLOR, rng), AdvisorTree.Result.OK, "first ultimate")
	check_eq(AdvisorTree.check_raise(advisor, AdvisorTree.PERSUADER), AdvisorTree.Result.ULTIMATE_TAKEN, "only one")
	var before := advisor.stat_for(&"admin")
	advisor.tree.erase(AdvisorTree.CHANCELLOR)
	check(before > advisor.stat_for(&"admin"), "Tể tướng scales the post stat")


func test_advisor_tree_round_trips_and_old_saves_migrate() -> void:
	var rng := RandomNumberGenerator.new()
	var advisor := _advisor(4, 3, 3, 6)
	advisor.points = 2
	AdvisorTree.raise(advisor, AdvisorTree.LEARN, rng)
	var copy := Advisor.from_save(advisor.to_save())
	check_eq(copy.passive, advisor.passive, "passive saved")
	check_eq(copy.innate, advisor.innate, "innate saved")
	check_eq(copy.stratagems, advisor.stratagems, "stratagems saved")
	check_eq(AdvisorTree.rank(copy, AdvisorTree.LEARN), 1, "tree saved")
	var old := advisor.to_save()
	old.erase("passive")
	old.erase("innate")
	old.erase("tree")
	old["stratagems"] = ["war_drums", "fire_attack"]
	var migrated := Advisor.from_save(old)
	check(migrated.passive in AdvisorPassive.IDS, "old save gets a passive")
	check_eq(migrated.stratagems, [&"war_drums", &"fire_attack"] as Array[StringName], "old stratagems kept")
	check_eq(migrated.innate, &"war_drums", "the first is innate")
	check(migrated.tree.is_empty(), "empty tree")


func test_enemy_advisors_build_their_tree_once() -> void:
	var advisors := Advisors.new()
	advisors.rng.seed = 4
	var enemy := advisors.generate(5)
	var side := _army()
	advisors.assist_officer(side, enemy, enemy.strategy, 0.0)
	check(enemy.auto_built, "built")
	var spent := AdvisorTree.spent(enemy) + enemy.admin + enemy.diplomacy + enemy.strategy
	advisors.assist_officer(_army(), enemy, enemy.strategy, 0.0)
	check_eq(AdvisorTree.spent(enemy) + enemy.admin + enemy.diplomacy + enemy.strategy, spent, "not again")
	var own := advisors.generate(5)
	advisors.advisors.append(own)
	advisors.assist_officer(_army(), own, own.strategy, 0.0)
	check(not own.auto_built, "the kingdom's own advisors are never auto-built")


# --- Battle ------------------------------------------------------------------------------------

func test_opening_stratagems_are_always_used_on_the_first_tick() -> void:
	var ours := _army()
	ours.stratagems.append(_stratagem(&"open", StratagemData.Trigger.OPENING))
	var simulator := BattleSimulator.new(ours, _army("foe"), 1)
	simulator.step()
	check_eq(_used(simulator, &"open"), 1, "used at once")
	_run_until(simulator, 20.0)
	check_eq(_used(simulator, &"open"), 1, "only once")


func test_periodic_stratagems_are_tried_every_five_seconds_within_their_uses() -> void:
	var ours := _army()
	ours.stratagems.append(_stratagem(&"tick", StratagemData.Trigger.PERIODIC))
	ours.periodic_chance = 1.0
	ours.periodic_uses = 2
	var simulator := BattleSimulator.new(ours, _army("foe"), 1)
	_run_until(simulator, 4.9)
	check_eq(_used(simulator, &"tick"), 0, "not before 5 s")
	_run_until(simulator, 5.2)
	check_eq(_used(simulator, &"tick"), 1, "at 5 s")
	_run_until(simulator, 30.0)
	check_eq(_used(simulator, &"tick"), 2, "two uses (Thâm mưu)")
	var never := _army()
	never.stratagems.append(_stratagem(&"tick", StratagemData.Trigger.PERIODIC))
	never.periodic_chance = 0.0
	var quiet := BattleSimulator.new(never, _army("foe"), 1)
	_run_until(quiet, 30.0)
	check_eq(_used(quiet, &"tick"), 0, "chance 0 never")


func test_situational_stratagems_wait_for_their_situation() -> void:
	var ours := _army()
	ours.stratagems.append(_stratagem(&"ambush", StratagemData.Trigger.SITUATION, StratagemData.Target.ENEMY_ALL,
			StratagemData.ENEMY_MOVES))
	var foes := _army("foe")
	var simulator := BattleSimulator.new(ours, foes, 1)
	_run_until(simulator, 3.0)
	check_eq(_used(simulator, &"ambush"), 0, "nothing happened yet")
	simulator._moved[BattleRecord.DEFENDER] = true
	simulator.step()
	check_eq(_used(simulator, &"ambush"), 1, "used when the enemy moved")
	simulator._moved[BattleRecord.DEFENDER] = true
	simulator.step()
	check_eq(_used(simulator, &"ambush"), 1, "once a battle")


func test_khổ_nhục_kế_turns_the_fall_into_morale() -> void:
	var ours := _army()
	ours.stratagems.append(StratagemData.load_all()[&"sacrifice"])
	var simulator := BattleSimulator.new(ours, _army("foe"), 1)
	simulator.step()
	var before := ours.units[0].morale
	ours.general_fallen = true
	simulator.step()
	check_eq(_used(simulator, &"sacrifice"), 1, "used when the general fell")
	check(ours.units[0].morale > before, "morale up")


func test_tap_kich_hits_the_rear_row_only() -> void:
	var ours := _army()
	ours.stratagems.append(StratagemData.load_all()[&"raid_rear"])
	ours.periodic_chance = 1.0
	var foes := _army("foe")
	var simulator := BattleSimulator.new(ours, foes, 1)
	_run_until(simulator, 5.05)
	check_eq(_used(simulator, &"raid_rear"), 1, "used")
	check(foes.units[1].soldiers < 60.0, "rear row lost soldiers")


func test_fire_master_and_linked_stratagems() -> void:
	var ours := _army()
	var fire: StratagemData = StratagemData.load_all()[&"fire_attack"]
	ours.stratagems.append(fire)
	ours.periodic_chance = 1.0
	ours.fire_power = 1.0
	var foes := _army("foe")
	var plain := _army("foe")
	var normal := _army()
	normal.stratagems.append(fire)
	normal.periodic_chance = 1.0
	var a := BattleSimulator.new(ours, foes, 3)
	var b := BattleSimulator.new(normal, plain, 3)
	_run_until(a, 5.05)
	_run_until(b, 5.05)
	check(foes.units[0].soldiers < plain.units[0].soldiers, "Hỏa công sư burns more")
	var linked := _army()
	linked.stratagems.append(_stratagem(&"one", StratagemData.Trigger.OPENING))
	linked.stratagems.append(_stratagem(&"two", StratagemData.Trigger.PERIODIC))
	linked.linked_chance = 1.0
	var c := BattleSimulator.new(linked, _army("foe"), 1)
	c.step()
	check_eq(_used(c, &"two"), 1, "Liên hoàn kế chains the next one")
	var chained := c.record.events.filter(func(e: Dictionary) -> bool: return e.get("chained", false))
	check_eq(chained.size(), 1, "marked as chained")


func test_battle_passives() -> void:
	var advisors := Advisors.new()
	var advisor := _advisor(3, 3, 3, 0)
	advisors.advisors.append(advisor)
	advisor.passive = AdvisorPassive.BENEVOLENT
	var plain := _army()
	var kind := _army()
	var morale := kind.units[0].morale
	advisors.assist_officer(kind, advisor, 0, 0.0)
	check_eq(kind.units[0].morale, morale + AdvisorPassive.value(AdvisorPassive.BENEVOLENT, 1), "Nhân đức")
	advisor.passive = AdvisorPassive.ASTRONOMER
	var away := _army()
	advisors.assist_officer(away, advisor, 0, 0.0, false)
	check_eq(away.units[0].defense_mult, plain.units[0].defense_mult, "Thiên văn only at home")
	var home := _army()
	advisors.assist_officer(home, advisor, 0, 0.0, true)
	check(home.units[0].defense_mult > plain.units[0].defense_mult, "Thiên văn when invaded")
	advisor.passive = AdvisorPassive.CALCULATOR
	var calc := _army()
	advisors.assist_officer(calc, advisor, 0, 0.0)
	check(calc.periodic_chance > Advisors.periodic_chance(0), "Thần toán")
	advisor.passive = AdvisorPassive.DIVINE_PLAN
	var divine := _army()
	advisors.assist_officer(divine, advisor, 0, 0.0)
	check_eq(divine.situation_uses, 2, "Thần cơ: twice")


# --- Kingdom effects ---------------------------------------------------------------------------

func test_kingdom_tree_effects() -> void:
	var state := _state()
	var advisor := _advisor(6, 9, 9, 3)
	state.advisors.add(advisor)
	state.advisors.assign(advisor, &"admin")
	var turns := state.castle_upgrade_turns()
	advisor.tree[AdvisorTree.FOREMAN] = 1
	check_eq(state.castle_upgrade_turns(), turns - 1, "Đốc công cuts a turn")
	var diplomat := _advisor(6, 3, 9, 3)
	diplomat.passive = AdvisorPassive.MERCHANT
	state.advisors.add(diplomat)
	state.advisors.assign(diplomat, &"diplomacy")
	diplomat.tree[AdvisorTree.PERSUADER] = 1
	diplomat.tree[AdvisorTree.PRESTIGE] = 1
	state.advisors.changed.emit()
	check_eq(state.diplomacy.persuasion, AdvisorTree.PERSUADER_RELATION, "Thuyết khách synced")
	check_eq(state.diplomacy.wariness_cut, AdvisorTree.PRESTIGE_WARINESS, "Uy danh synced")
	var clan_id: StringName = state.diplomacy.clans.keys()[0]
	check_eq(state.diplomacy.clans[clan_id].persuasion, AdvisorTree.PERSUADER_RELATION, "every clan feels it")
	check(state.black_market.discount > 0.0, "Phú thương discount")


func test_tay_tuy_for_advisors_costs_a_scroll() -> void:
	var state := _state()
	var rng := RandomNumberGenerator.new()
	var advisor := _advisor(4, 3, 3, 6)
	state.advisors.add(advisor)
	advisor.points = 1
	AdvisorTree.raise(advisor, AdvisorTree.LEARN, rng)
	check_eq(state.check_tree_reset(advisor), KingdomState.ResetResult.NO_SCROLLS, "needs a Bí kíp")
	state.scrolls = 1
	check_eq(state.reset_tree(advisor), KingdomState.ResetResult.OK, "reset")
	check_eq(advisor.points, 1, "point back")
	check_eq(advisor.stratagems.size(), 1, "learned one forgotten")
	check_eq(state.scrolls, 0, "scroll spent")
	advisor.points = 1
	check_eq(state.raise_tree(advisor, AdvisorTree.STRATEGY), 0, "raise through the state")
	check_eq(advisor.strategy, 7, "stat up")
