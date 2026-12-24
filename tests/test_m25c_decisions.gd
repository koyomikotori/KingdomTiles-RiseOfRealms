extends "res://tests/test_suite.gd"
## M25c (GDD §51c): mid-battle decisions in big battles.


func _unit(id: StringName, row: UnitData.Row, attack := 5, defense := 5, morale := 50) -> UnitData:
	var unit := UnitData.new()
	unit.unit_id = id
	unit.display_name = String(id)
	unit.row = row
	unit.attack_kind = UnitData.AttackKind.MELEE
	unit.melee_attack = attack
	unit.melee_defense = defense
	unit.morale = morale
	unit.reload_time = 5.0
	return unit


## Ours (attacker) are weak, so they lose ground; the enemy is strong.
func _battle(our_attack := 3, their_attack := 9) -> BattleSimulator:
	var ours := BattleSide.new("ta")
	ours.add_unit(_unit(&"front", UnitData.Row.FRONT, our_attack), 100)
	ours.add_unit(_unit(&"middle", UnitData.Row.MIDDLE, our_attack), 100)
	var foes := BattleSide.new("địch")
	foes.add_unit(_unit(&"foe", UnitData.Row.FRONT, their_attack), 100)
	foes.add_unit(_unit(&"foe2", UnitData.Row.MIDDLE, their_attack), 100)
	var simulator := BattleSimulator.new(ours, foes, 7)
	simulator.player_side = BattleRecord.ATTACKER
	simulator.decision_side = BattleRecord.ATTACKER
	simulator.appear_chance = 1.0
	simulator.success_chances = [1.0, 1.0]
	return simulator


func _run_to_decision(simulator: BattleSimulator) -> void:
	var guard := 0
	while not simulator.finished and simulator.pending_decision == &"" and guard < 5000:
		simulator.step()
		guard += 1


func test_small_battles_never_stop() -> void:
	var simulator := _battle()
	simulator.decision_side = BattleRecord.NO_SIDE
	_run_to_decision(simulator)
	check(simulator.finished, "No decision side: runs to the end")


func test_a_shaken_front_asks_while_the_battle_goes_on() -> void:
	var simulator := _battle()
	_run_to_decision(simulator)
	check_eq(simulator.pending_decision, BattleDecision.FRONT_SHAKEN, "The front wavers first")
	var time := simulator.time
	var playback := BattlePlayback.new(simulator)
	check(is_equal_approx(playback.pace(), BattlePlayback.DECISION_PACE), "Slowly")
	playback.advance(1.0)
	check(simulator.time > time and simulator.time < time + 1.0, "It goes on")
	check_eq(simulator.pending_decision, BattleDecision.FRONT_SHAKEN, "Still waiting for the answer")
	simulator.decide(0)
	check_eq(simulator.pending_decision, &"", "Answered")
	check(is_equal_approx(playback.pace(), 1.0), "Full speed again")
	var front: BattleSide.Unit = simulator.record.sides[0].units[0]
	check(front.hold_until > simulator.time, "Tử thủ holds the front's morale")
	var decided := simulator.record.events.filter(func(e: Dictionary) -> bool: return e.type == &"decision")
	check_eq(decided.size(), 1, "One decision event")
	check(not decided[0].auto, "Chosen by the player")


func test_at_most_two_and_each_once() -> void:
	var simulator := _battle()
	var seen: Array[StringName] = []
	while not simulator.finished:
		_run_to_decision(simulator)
		if simulator.pending_decision != &"":
			seen.append(simulator.pending_decision)
			simulator.decide(1)
	check(seen.size() <= BattleDecision.MAX_PER_BATTLE, "Two at most")
	var unique := {}
	for situation in seen:
		unique[situation] = true
	check_eq(unique.size(), seen.size(), "Each situation once")


func test_skipping_lets_the_machine_answer() -> void:
	var simulator := _battle()
	_run_to_decision(simulator)
	var playback := BattlePlayback.new(simulator)
	playback.skip()
	check(simulator.finished, "Skip runs to the end")
	var decided := simulator.record.events.filter(func(e: Dictionary) -> bool: return e.type == &"decision")
	check(not decided.is_empty(), "The pending one was answered")
	for event in decided:
		check(event.auto and event.choice == BattleDecision.SAFE, "The machine takes the safe answer")


func test_machine_answers_are_weaker() -> void:
	var player := _battle(3, 3)
	var machine := _battle(3, 3)
	machine.auto_decide = true
	for simulator: BattleSimulator in [player, machine]:
		simulator._apply_decision(0, BattleDecision.ENEMY_BREAKING, 0,
				1.0 if simulator == player else BattleDecision.AUTO_POWER, simulator == machine)
	var a: BattleSide.Unit = player.record.sides[0].units[0]
	var b: BattleSide.Unit = machine.record.sides[0].units[0]
	check(a.attack_mult > b.attack_mult, "Truy kích by the player is stronger")


func test_focused_arrows_hit_the_riders() -> void:
	var simulator := _battle()
	var archer := _unit(&"archer", UnitData.Row.BACK)
	archer.attack_kind = UnitData.AttackKind.BOW
	archer.range_attack = 5
	simulator.record.sides[0].add_unit(archer, 100)
	simulator.record.sides[0].add_unit(archer, 100)
	var rider: BattleSide.Unit = simulator.record.sides[1].units[1]
	rider.flank_at = 0.0
	var before := rider.soldiers
	simulator._apply_decision(0, BattleDecision.FLANKED, 1, 1.0, false)
	check(is_equal_approx(rider.soldiers, before * (1.0 - 2 * BattleDecision.FOCUS_SHARE_PER_UNIT)),
			"Two archers: 12% of the riders fall")


func test_timed_range_bonus_ends() -> void:
	var simulator := _battle()
	var unit: BattleSide.Unit = simulator.record.sides[0].units[0]
	var before := unit.range_mult
	simulator._timed_bonus(unit, &"range", 0.3, 1.0)
	check(is_equal_approx(unit.range_mult, before + 0.3), "Added")
	for i in 15:
		simulator.step()
	check(is_equal_approx(unit.range_mult, before), "Taken back")


func test_a_situation_may_not_show_up() -> void:
	var simulator := _battle()
	simulator.appear_chance = 0.0
	_run_to_decision(simulator)
	check(simulator.finished, "Never shown: the battle runs to the end")


func test_a_failed_order_shakes_the_ranks() -> void:
	var simulator := _battle()
	simulator.success_chances = [0.0, 0.0]
	_run_to_decision(simulator)
	var front: BattleSide.Unit = simulator.record.sides[0].units[0]
	var morale := front.morale
	simulator.decide(0)
	check(front.hold_until < simulator.time, "Tử thủ did not take")
	check(is_equal_approx(front.morale, maxf(BattleSimulator.MIN_START_MORALE, morale - BattleDecision.FAIL_MORALE)), "−1 morale")
	var event: Dictionary = simulator.record.events.back()
	check(not event.success, "Recorded as failed")


func test_the_risky_answer_is_stronger() -> void:
	check(BattleDecision.SUCCESS[1] < BattleDecision.SUCCESS[0], "Riskier")
	check(BattleDecision.power_of(1) > BattleDecision.power_of(0), "Stronger")
	var simulator := _battle(3, 3)
	simulator.decision_side = BattleRecord.ATTACKER
	simulator.pending_decision = BattleDecision.ENEMY_BREAKING
	var foe: BattleSide.Unit = simulator.record.sides[1].units[0]
	var morale := foe.morale
	simulator.decide(1)
	check(is_equal_approx(foe.morale, morale - BattleDecision.PRESS_MORALE * BattleDecision.RISKY_POWER), "Ép hàng ×4/3")
